import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/appointment_model.dart';
import '../../routes/app_routes.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_navigation.dart';
import './widgets/appointment_list_widget.dart';
import './widgets/financial_hero_widget.dart';
import './widgets/kpi_strip_widget.dart';
import './widgets/manual_entry_sheet_widget.dart';
import './widgets/quick_register_widget.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late AnimationController _entranceCtrl;
  late Animation<double> _fadeIn;

  BarberSettings _settings = BarberSettings.defaults();
  List<AppointmentModel> _appointments = [];
  List<ServiceModel> _services = [];
  List<ExpenseModel> _expenses = [];
  AppointmentModel? _lastRegistered;
  bool _isLoading = true;

  // Fallback de serviços caso o banco esteja vazio
  final List<ServiceModel> _defaultServices = [
    ServiceModel(id: 's1', name: 'Corte',         price: 35, avgDurationMinutes: 20, type: ServiceType.corte),
    ServiceModel(id: 's2', name: 'Corte + Barba',  price: 55, avgDurationMinutes: 35, type: ServiceType.corteBarba),
    ServiceModel(id: 's3', name: 'Sobrancelha',    price: 15, avgDurationMinutes: 10, type: ServiceType.sobrancelha),
    ServiceModel(id: 's4', name: 'Alisamento',     price: 80, avgDurationMinutes: 50, type: ServiceType.alisamento),
  ];

  // Fallback de despesas caso o banco esteja vazio
  final List<ExpenseModel> _defaultExpenses = [
    ExpenseModel(id: 'e1', name: 'Aluguel da Cadeira', value: 800, dueDay: 5),
    ExpenseModel(id: 'e2', name: 'Produtos/Insumos',   value: 300, dueDay: 10),
    ExpenseModel(id: 'e3', name: 'Internet',            value: 80,  dueDay: 15),
  ];

  // ── Métricas derivadas ────────────────────────────────────
  double get _grossRevenue => _appointments.fold(0, (s, a) => s + a.value);
  double get _barberProfit => _appointments.fold(0, (s, a) => s + a.barberProfit);
  int    get _totalServingMinutes => _appointments.fold(0, (s, a) => s + a.durationMinutes);
  double get _avgDurationMinutes =>
      _appointments.isEmpty ? 0 : _totalServingMinutes / _appointments.length;

  int get _totalWorkingMinutes {
    if (_appointments.isEmpty) return 0;
    final sorted = [..._appointments]..sort((a, b) => a.startTime.compareTo(b.startTime));
    return sorted.last.endTime.difference(sorted.first.startTime).inMinutes;
  }

  double get _productivity => _totalWorkingMinutes == 0
      ? 0
      : (_totalServingMinutes / _totalWorkingMinutes) * 100;

  double get _revenuePerHour => _totalServingMinutes == 0
      ? 0
      : (_grossRevenue / (_totalServingMinutes / 60));

  double get _profitPerHour => _totalServingMinutes == 0
      ? 0
      : (_barberProfit / (_totalServingMinutes / 60));

  double get _totalMonthlyExpenses => _expenses.fold(0, (s, e) => s + e.value);
  double get _dailyMinGoal => _totalMonthlyExpenses / _settings.workingDaysPerMonth;

  double get _dailyIdealGoal {
    if (_services.isEmpty) return 0;
    final availableMinutes = _settings.workingHoursPerDay * 60;
    final avgTicket   = _services.fold(0.0, (s, sv) => s + sv.price) / _services.length;
    final avgDuration = _services.fold(0.0, (s, sv) => s + sv.avgDurationMinutes) / _services.length;
    return (availableMinutes / avgDuration) * avgTicket;
  }

  int get _cutsRemainingForMinGoal {
    final remaining = _dailyMinGoal - _barberProfit;
    if (remaining <= 0 || _services.isEmpty) return 0;
    final avgTicket  = _services.fold(0.0, (s, sv) => s + sv.price) / _services.length;
    final avgProfit  = avgTicket * (_settings.commissionPercent / 100);
    return (remaining / avgProfit).ceil();
  }

  // ── Ciclo de vida ──────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _entranceCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
    _fadeIn = CurvedAnimation(parent: _entranceCtrl, curve: Curves.easeOutCubic);
    _entranceCtrl.forward();
    _loadAll();
  }

  @override
  void dispose() {
    _entranceCtrl.dispose();
    super.dispose();
  }

  // ── Carregamento de dados ──────────────────────────────────
  Future<void> _loadAll() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        SupabaseService.instance.getSettings(),
        SupabaseService.instance.getAppointments(date: DateTime.now()),
        SupabaseService.instance.getServices(),
        SupabaseService.instance.getExpenses(),
      ]);

      final settings     = results[0] as BarberSettings;
      final appointments = results[1] as List<AppointmentModel>;
      var   services     = results[2] as List<ServiceModel>;
      var   expenses     = results[3] as List<ExpenseModel>;

      if (services.isEmpty) services = _defaultServices;
      if (expenses.isEmpty) expenses = _defaultExpenses;

      if (mounted) {
        setState(() {
          _settings     = settings;
          _appointments = appointments..sort((a, b) => a.startTime.compareTo(b.startTime));
          _services     = services;
          _expenses     = expenses;
          _isLoading    = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _services  = _defaultServices;
          _expenses  = _defaultExpenses;
          _isLoading = false;
        });
      }
    }
  }

  // ── Ações ──────────────────────────────────────────────────
  void _registerQuick(ServiceModel service) {
    HapticFeedback.mediumImpact();
    final now   = DateTime.now();
    final start = now.subtract(Duration(minutes: service.avgDurationMinutes));
    final appointment = AppointmentModel(
      id:                'a_${now.millisecondsSinceEpoch}',
      startTime:         start,
      endTime:           now,
      service:           service,
      value:             service.price,
      commissionPercent: _settings.commissionPercent,
    );

    // Persiste no banco sem bloquear a UI
    SupabaseService.instance.createAppointment(appointment);

    setState(() {
      _appointments.add(appointment);
      _appointments.sort((a, b) => a.startTime.compareTo(b.startTime));
      _lastRegistered = appointment;
    });
    _showConfirmationSnack(appointment);
  }

  void _showConfirmationSnack(AppointmentModel a) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.surfaceVariant,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 90),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 4),
        content: Row(
          children: [
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(color: AppTheme.successMuted, borderRadius: BorderRadius.circular(8)),
              child: const Icon(Icons.check_rounded, color: AppTheme.success, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Atendimento registrado',
                      style: TextStyle(color: AppTheme.onBackground, fontWeight: FontWeight.w700, fontSize: 13)),
                  Text('${a.service.name} · R\$${a.value.toStringAsFixed(0)} · ${a.durationMinutes} min',
                      style: const TextStyle(color: AppTheme.onSurfaceMuted, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: 'Desfazer',
          textColor: AppTheme.primary,
          onPressed: _undoLastRegistered,
        ),
      ),
    );
  }

  void _undoLastRegistered() {
    if (_lastRegistered == null) return;
    final id = _lastRegistered!.id;
    SupabaseService.instance.deleteAppointment(id);
    setState(() {
      _appointments.removeWhere((a) => a.id == id);
      _lastRegistered = null;
    });
  }

  void _deleteAppointment(AppointmentModel a) {
    SupabaseService.instance.deleteAppointment(a.id);
    setState(() => _appointments.removeWhere((x) => x.id == a.id));
    HapticFeedback.lightImpact();
  }

  void _editAppointment(AppointmentModel a) {
    _showManualEntrySheet(existing: a);
  }

  void _showManualEntrySheet({AppointmentModel? existing}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ManualEntrySheetWidget(
        services: _services,
        existing: existing,
        commissionPercent: _settings.commissionPercent,
        onSave: (appointment) {
          if (existing != null) {
            SupabaseService.instance.updateAppointment(appointment);
            setState(() {
              final idx = _appointments.indexWhere((a) => a.id == existing.id);
              if (idx >= 0) _appointments[idx] = appointment;
              _appointments.sort((a, b) => a.startTime.compareTo(b.startTime));
            });
          } else {
            SupabaseService.instance.createAppointment(appointment);
            setState(() {
              _appointments.add(appointment);
              _appointments.sort((a, b) => a.startTime.compareTo(b.startTime));
            });
          }
        },
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.of(context).size.width >= 600;
    return Scaffold(
      backgroundColor: AppTheme.background,
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
            : FadeTransition(
                opacity: _fadeIn,
                child: isTablet ? _buildTabletLayout() : _buildPhoneLayout(),
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showManualEntrySheet(),
        icon: const Icon(Icons.add_rounded, size: 20),
        label: const Text('Manual', style: TextStyle(fontWeight: FontWeight.w700)),
        backgroundColor: AppTheme.primary,
        foregroundColor: AppTheme.background,
      ),
      bottomNavigationBar: AppNavigation(
        currentIndex: 0,
        onTap: (i) {
          if (i == 1) Navigator.pushNamed(context, AppRoutes.dailyReportScreen);
          if (i == 2) Navigator.pushNamed(context, AppRoutes.settingsScreen);
        },
      ),
    );
  }

  Widget _buildPhoneLayout() {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        _buildGradientAppBar(),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: Column(
              children: [
                const SizedBox(height: 12),
                FinancialHeroWidget(
                  grossRevenue: _grossRevenue,
                  barberProfit: _barberProfit,
                  minGoal:      _dailyMinGoal,
                  idealGoal:    _dailyIdealGoal,
                  cutsRemaining: _cutsRemainingForMinGoal,
                ),
                const SizedBox(height: 12),
                KpiStripWidget(
                  productivity:         _productivity,
                  avgDurationMinutes:   _avgDurationMinutes,
                  totalServingMinutes:  _totalServingMinutes,
                  totalWorkingMinutes:  _totalWorkingMinutes,
                  revenuePerHour:       _revenuePerHour,
                  profitPerHour:        _profitPerHour,
                  appointmentCount:     _appointments.length,
                ),
                const SizedBox(height: 16),
                QuickRegisterWidget(services: _services, onRegister: _registerQuick),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
          sliver: AppointmentListWidget(
            appointments: _appointments,
            onDelete: _deleteAppointment,
            onEdit: _editAppointment,
          ),
        ),
      ],
    );
  }

  Widget _buildTabletLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppNavigation(
          currentIndex: 0,
          onTap: (i) {
            if (i == 1) Navigator.pushNamed(context, AppRoutes.dailyReportScreen);
            if (i == 2) Navigator.pushNamed(context, AppRoutes.settingsScreen);
          },
        ),
        Expanded(
          flex: 4,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                FinancialHeroWidget(
                  grossRevenue:  _grossRevenue,
                  barberProfit:  _barberProfit,
                  minGoal:       _dailyMinGoal,
                  idealGoal:     _dailyIdealGoal,
                  cutsRemaining: _cutsRemainingForMinGoal,
                ),
                const SizedBox(height: 12),
                KpiStripWidget(
                  productivity:        _productivity,
                  avgDurationMinutes:  _avgDurationMinutes,
                  totalServingMinutes: _totalServingMinutes,
                  totalWorkingMinutes: _totalWorkingMinutes,
                  revenuePerHour:      _revenuePerHour,
                  profitPerHour:       _profitPerHour,
                  appointmentCount:    _appointments.length,
                ),
                const SizedBox(height: 16),
                QuickRegisterWidget(services: _services, onRegister: _registerQuick),
              ],
            ),
          ),
        ),
        const VerticalDivider(width: 1, color: AppTheme.outlineVariant),
        Expanded(
          flex: 5,
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.all(20),
                sliver: AppointmentListWidget(
                  appointments: _appointments,
                  onDelete: _deleteAppointment,
                  onEdit: _editAppointment,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGradientAppBar() {
    final now  = DateTime.now();
    final hour = now.hour;
    String greeting;
    if (hour < 12)      greeting = 'Bom dia';
    else if (hour < 18) greeting = 'Boa tarde';
    else                greeting = 'Boa noite';
    final today =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';

    return SliverAppBar(
      pinned: false,
      floating: true,
      snap: true,
      backgroundColor: Colors.transparent,
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1A1208), AppTheme.background],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
      ),
      title: Row(
        children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [AppTheme.primary, AppTheme.primaryDark]),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.help_outline, color: AppTheme.background, size: 18),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$greeting, ${_settings.barberName.split(' ').first}',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.onBackground),
              ),
              Text(today, style: const TextStyle(fontSize: 11, color: AppTheme.onSurfaceMuted, fontWeight: FontWeight.w500)),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.bar_chart_rounded, color: AppTheme.primary),
          onPressed: () => Navigator.pushNamed(context, AppRoutes.dailyReportScreen),
          tooltip: 'Relatório',
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}
