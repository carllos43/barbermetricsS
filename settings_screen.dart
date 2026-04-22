import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';

import '../../models/appointment_model.dart';
import '../../routes/app_routes.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_navigation.dart';
import './widgets/settings_barber_section_widget.dart';
import './widgets/settings_commission_section_widget.dart';
import './widgets/settings_connection_section_widget.dart';
import './widgets/settings_expenses_section_widget.dart';
import './widgets/settings_services_section_widget.dart';
import './widgets/settings_working_hours_section_widget.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _entranceCtrl;
  late Animation<double> _fade;

  BarberSettings _settings = BarberSettings.defaults();
  List<ServiceModel> _services = [];
  List<ExpenseModel> _expenses = [];
  bool _isLoading = true;
  bool _isSaving  = false;

  // Fallbacks locais
  final List<ServiceModel> _defaultServices = [
    ServiceModel(id: 's1', name: 'Corte',         price: 35, avgDurationMinutes: 20, type: ServiceType.corte),
    ServiceModel(id: 's2', name: 'Corte + Barba',  price: 55, avgDurationMinutes: 35, type: ServiceType.corteBarba),
    ServiceModel(id: 's3', name: 'Sobrancelha',    price: 15, avgDurationMinutes: 10, type: ServiceType.sobrancelha),
    ServiceModel(id: 's4', name: 'Alisamento',     price: 80, avgDurationMinutes: 50, type: ServiceType.alisamento),
    ServiceModel(id: 's5', name: 'Hidratação',     price: 45, avgDurationMinutes: 30, type: ServiceType.custom),
  ];

  final List<ExpenseModel> _defaultExpenses = [
    ExpenseModel(id: 'e1', name: 'Aluguel da Cadeira', value: 800, dueDay: 5),
    ExpenseModel(id: 'e2', name: 'Produtos e Insumos', value: 300, dueDay: 10),
    ExpenseModel(id: 'e3', name: 'Internet',            value: 80,  dueDay: 15),
    ExpenseModel(id: 'e4', name: 'Plano de Saúde',      value: 220, dueDay: 20),
  ];

  // ── Cálculos derivados ─────────────────────────────────────
  double get _totalExpenses    => _expenses.fold(0, (s, e) => s + e.value);
  double get _dailyMinGoal     => _totalExpenses / _settings.workingDaysPerMonth;
  double get _avgServicePrice  => _services.isEmpty
      ? 0
      : _services.fold(0.0, (s, sv) => s + sv.price) / _services.length;

  // ── Ciclo de vida ──────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _entranceCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
    _fade = CurvedAnimation(parent: _entranceCtrl, curve: Curves.easeOutCubic);
    _entranceCtrl.forward();
    _loadAll();
  }

  @override
  void dispose() {
    _entranceCtrl.dispose();
    super.dispose();
  }

  // ── Carregamento ───────────────────────────────────────────
  Future<void> _loadAll() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        SupabaseService.instance.getSettings(),
        SupabaseService.instance.getServices(),
        SupabaseService.instance.getExpenses(),
      ]);

      var services = results[1] as List<ServiceModel>;
      var expenses = results[2] as List<ExpenseModel>;
      if (services.isEmpty) services = _defaultServices;
      if (expenses.isEmpty) expenses = _defaultExpenses;

      if (mounted) {
        setState(() {
          _settings  = results[0] as BarberSettings;
          _services  = services;
          _expenses  = expenses;
          _isLoading = false;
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

  // ── Callbacks de settings ──────────────────────────────────
  void _onSettingsChanged(BarberSettings s) => setState(() => _settings = s);

  // ── Callbacks de services ──────────────────────────────────
  void _onServiceAdded(ServiceModel s) {
    SupabaseService.instance.saveService(s);
    setState(() => _services.add(s));
  }

  void _onServiceUpdated(ServiceModel s) {
    SupabaseService.instance.saveService(s);
    setState(() {
      final idx = _services.indexWhere((x) => x.id == s.id);
      if (idx >= 0) _services[idx] = s;
    });
  }

  void _onServiceDeleted(String id) {
    SupabaseService.instance.deleteService(id);
    setState(() => _services.removeWhere((s) => s.id == id));
  }

  // ── Callbacks de expenses ──────────────────────────────────
  void _onExpenseAdded(ExpenseModel e) {
    SupabaseService.instance.saveExpense(e);
    setState(() => _expenses.add(e));
  }

  void _onExpenseUpdated(ExpenseModel e) {
    SupabaseService.instance.saveExpense(e);
    setState(() {
      final idx = _expenses.indexWhere((x) => x.id == e.id);
      if (idx >= 0) _expenses[idx] = e;
    });
  }

  void _onExpenseDeleted(String id) {
    SupabaseService.instance.deleteExpense(id);
    setState(() => _expenses.removeWhere((e) => e.id == id));
  }

  // ── Salvar settings ────────────────────────────────────────
  Future<void> _saveAll() async {
    setState(() => _isSaving = true);
    final ok = await SupabaseService.instance.saveSettings(_settings);
    setState(() => _isSaving = false);

    Fluttertoast.showToast(
      msg: ok ? 'Configurações salvas com sucesso!' : 'Erro ao salvar. Tente novamente.',
      backgroundColor: AppTheme.surfaceVariant,
      textColor: ok ? AppTheme.onBackground : AppTheme.error,
      gravity: ToastGravity.TOP,
    );
  }

  // ── Build ──────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.of(context).size.width >= 600;
    return Scaffold(
      backgroundColor: AppTheme.background,
      extendBody: true,
      appBar: _buildAppBar(),
      body: SafeArea(
        bottom: false,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
            : FadeTransition(
                opacity: _fade,
                child: isTablet ? _buildTabletLayout() : _buildPhoneLayout(),
              ),
      ),
      bottomNavigationBar: AppNavigation(
        currentIndex: 2,
        onTap: (i) {
          if (i == 0) Navigator.pushNamed(context, AppRoutes.homeScreen);
          if (i == 1) Navigator.pushNamed(context, AppRoutes.dailyReportScreen);
        },
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return PreferredSize(
      preferredSize: const Size.fromHeight(60),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1A1208), AppTheme.background],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [AppTheme.primary, AppTheme.primaryDark]),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.tune_rounded, color: AppTheme.background, size: 18),
                ),
                const SizedBox(width: 10),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Configurações',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.onBackground)),
                    Text('Personalize seu perfil e serviços',
                        style: TextStyle(fontSize: 11, color: AppTheme.onSurfaceMuted)),
                  ],
                ),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: _isSaving ? null : _saveAll,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 14, height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.background))
                      : const Icon(Icons.save_rounded, size: 16),
                  label: const Text('Salvar'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhoneLayout() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      child: Column(
        children: [
          _GoalSummaryCard(
            dailyMinGoal:    _dailyMinGoal,
            totalExpenses:   _totalExpenses,
            avgServicePrice: _avgServicePrice,
            workingDays:     _settings.workingDaysPerMonth,
          ),
          const SizedBox(height: 12),
          SettingsBarberSectionWidget(settings: _settings, onChanged: _onSettingsChanged),
          const SizedBox(height: 12),
          SettingsCommissionSectionWidget(
            settings: _settings,
            avgServicePrice: _avgServicePrice,
            onChanged: _onSettingsChanged,
          ),
          const SizedBox(height: 12),
          SettingsWorkingHoursSectionWidget(settings: _settings, onChanged: _onSettingsChanged),
          const SizedBox(height: 12),
          SettingsServicesSectionWidget(
            services:  _services,
            onAdd:     _onServiceAdded,
            onUpdate:  _onServiceUpdated,
            onDelete:  _onServiceDeleted,
          ),
          const SizedBox(height: 12),
          SettingsExpensesSectionWidget(
            expenses:  _expenses,
            onAdd:     _onExpenseAdded,
            onUpdate:  _onExpenseUpdated,
            onDelete:  _onExpenseDeleted,
          ),
          const SizedBox(height: 12),
          // ── TAREFA 6: Seção de conexão ───────────────────
          const SettingsConnectionSectionWidget(),
        ],
      ),
    );
  }

  Widget _buildTabletLayout() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
      child: Column(
        children: [
          _GoalSummaryCard(
            dailyMinGoal:    _dailyMinGoal,
            totalExpenses:   _totalExpenses,
            avgServicePrice: _avgServicePrice,
            workingDays:     _settings.workingDaysPerMonth,
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    SettingsBarberSectionWidget(settings: _settings, onChanged: _onSettingsChanged),
                    const SizedBox(height: 12),
                    SettingsCommissionSectionWidget(
                      settings: _settings,
                      avgServicePrice: _avgServicePrice,
                      onChanged: _onSettingsChanged,
                    ),
                    const SizedBox(height: 12),
                    SettingsWorkingHoursSectionWidget(settings: _settings, onChanged: _onSettingsChanged),
                    const SizedBox(height: 12),
                    // Conexão no lado esquerdo no tablet
                    const SettingsConnectionSectionWidget(),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    SettingsServicesSectionWidget(
                      services:  _services,
                      onAdd:     _onServiceAdded,
                      onUpdate:  _onServiceUpdated,
                      onDelete:  _onServiceDeleted,
                    ),
                    const SizedBox(height: 12),
                    SettingsExpensesSectionWidget(
                      expenses:  _expenses,
                      onAdd:     _onExpenseAdded,
                      onUpdate:  _onExpenseUpdated,
                      onDelete:  _onExpenseDeleted,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── _GoalSummaryCard (mantida intacta do original) ─────────
class _GoalSummaryCard extends StatelessWidget {
  final double dailyMinGoal;
  final double totalExpenses;
  final double avgServicePrice;
  final int workingDays;

  const _GoalSummaryCard({
    required this.dailyMinGoal,
    required this.totalExpenses,
    required this.avgServicePrice,
    required this.workingDays,
  });

  @override
  Widget build(BuildContext context) {
    final cutsNeeded = avgServicePrice > 0
        ? (dailyMinGoal / (avgServicePrice * 0.6)).ceil()
        : 0;

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1A1208), AppTheme.surface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.primary.withAlpha(77)),
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'META MÍNIMA CALCULADA',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.primary, letterSpacing: 0.8),
                ),
                const SizedBox(height: 4),
                Text(
                  'R\$ ${dailyMinGoal.toStringAsFixed(2).replaceAll('.', ',')}',
                  style: const TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800, color: AppTheme.onBackground,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                Text('por dia · $workingDays dias/mês',
                    style: const TextStyle(fontSize: 11, color: AppTheme.onSurfaceMuted)),
              ],
            ),
          ),
          Container(width: 1, height: 48, color: AppTheme.outline, margin: const EdgeInsets.symmetric(horizontal: 16)),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text('CORTES MÍNIMOS',
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppTheme.onSurfaceMuted, letterSpacing: 0.5)),
              const SizedBox(height: 4),
              Text('$cutsNeeded',
                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: AppTheme.primary)),
              const Text('por dia', style: TextStyle(fontSize: 10, color: AppTheme.onSurfaceMuted)),
            ],
          ),
        ],
      ),
    );
  }
}
