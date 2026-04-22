import 'package:flutter/material.dart';

import '../../models/appointment_model.dart';
import '../../routes/app_routes.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_navigation.dart';
import './widgets/report_appointments_table_widget.dart';
import './widgets/report_charts_widget.dart';
import './widgets/report_comparison_widget.dart';
import './widgets/report_export_widget.dart';
import './widgets/report_financial_summary_widget.dart';
import './widgets/report_productivity_widget.dart';

class DailyReportScreen extends StatefulWidget {
  const DailyReportScreen({super.key});

  @override
  State<DailyReportScreen> createState() => _DailyReportScreenState();
}

class _DailyReportScreenState extends State<DailyReportScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _entranceCtrl;
  late Animation<double> _fade;

  BarberSettings _settings = BarberSettings.defaults();
  DateTime _selectedDate = DateTime.now();
  List<AppointmentModel> _appointments = [];
  List<AppointmentModel> _yesterdayAppointments = [];
  bool _isLoading = true;

  // ── Métricas hoje ──────────────────────────────────────────
  double get _grossRevenue  => _appointments.fold(0, (s, a) => s + a.value);
  double get _barberProfit  => _appointments.fold(0, (s, a) => s + a.barberProfit);
  double get _deductions    => 0.0; // vales — placeholder
  double get _netBalance    => _barberProfit - _deductions;

  int get _totalServingMinutes => _appointments.fold(0, (s, a) => s + a.durationMinutes);
  int get _totalWorkingMinutes {
    if (_appointments.isEmpty) return 0;
    final sorted = [..._appointments]..sort((a, b) => a.startTime.compareTo(b.startTime));
    return sorted.last.endTime.difference(sorted.first.startTime).inMinutes;
  }

  int    get _idleMinutes    => (_totalWorkingMinutes - _totalServingMinutes).clamp(0, 9999);
  double get _productivity   => _totalWorkingMinutes == 0 ? 0 : (_totalServingMinutes / _totalWorkingMinutes) * 100;
  double get _avgDuration    => _appointments.isEmpty ? 0 : _totalServingMinutes / _appointments.length;
  double get _revenuePerHour => _totalServingMinutes == 0 ? 0 : (_grossRevenue / (_totalServingMinutes / 60));
  double get _profitPerHour  => _totalServingMinutes == 0 ? 0 : (_barberProfit / (_totalServingMinutes / 60));

  // ── Métricas ontem ─────────────────────────────────────────
  double get _yesterdayProfit => _yesterdayAppointments.fold(0, (s, a) => s + a.barberProfit);

  // ── Ciclo de vida ──────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _entranceCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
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
      final yesterday = _selectedDate.subtract(const Duration(days: 1));
      final results = await Future.wait([
        SupabaseService.instance.getSettings(),
        SupabaseService.instance.getAppointments(date: _selectedDate),
        SupabaseService.instance.getAppointments(date: yesterday),
      ]);

      if (mounted) {
        setState(() {
          _settings                = results[0] as BarberSettings;
          _appointments            = (results[1] as List<AppointmentModel>)..sort((a, b) => a.startTime.compareTo(b.startTime));
          _yesterdayAppointments   = results[2] as List<AppointmentModel>;
          _isLoading               = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatMinutes(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '${m}min';
    return '${h}h${m.toString().padLeft(2, '0')}min';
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
        currentIndex: 1,
        onTap: (i) {
          if (i == 0) Navigator.pushNamed(context, AppRoutes.homeScreen);
          if (i == 2) Navigator.pushNamed(context, AppRoutes.settingsScreen);
        },
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final d       = _selectedDate;
    final dateStr = '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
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
                  child: const Icon(Icons.bar_chart_rounded, color: AppTheme.background, size: 18),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Relatório Diário',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.onBackground)),
                    Text(dateStr, style: const TextStyle(fontSize: 11, color: AppTheme.onSurfaceMuted)),
                  ],
                ),
                const Spacer(),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _selectedDate,
                      firstDate: DateTime.now().subtract(const Duration(days: 365)),
                      lastDate: DateTime.now(),
                      builder: (_, child) => Theme(
                        data: Theme.of(context).copyWith(
                          colorScheme: const ColorScheme.dark(primary: AppTheme.primary),
                        ),
                        child: child!,
                      ),
                    );
                    if (picked != null) {
                      setState(() => _selectedDate = picked);
                      _loadAll();
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceVariant,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.outline),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.calendar_today_rounded, size: 14, color: AppTheme.primary),
                        SizedBox(width: 6),
                        Text('Data', style: TextStyle(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.w600)),
                      ],
                    ),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ReportFinancialSummaryWidget(
            grossRevenue:       _grossRevenue,
            barberProfit:       _barberProfit,
            deductions:         _deductions,
            netBalance:         _netBalance,
            commissionPercent:  _settings.commissionPercent,
          ),
          const SizedBox(height: 12),
          ReportComparisonWidget(
            todayProfit:      _barberProfit,
            yesterdayProfit:  _yesterdayProfit,
            todayCount:       _appointments.length,
            yesterdayCount:   _yesterdayAppointments.length,
          ),
          const SizedBox(height: 12),
          ReportProductivityWidget(
            totalWorkingMinutes: _totalWorkingMinutes,
            totalServingMinutes: _totalServingMinutes,
            idleMinutes:         _idleMinutes,
            productivity:        _productivity,
            avgDuration:         _avgDuration,
            revenuePerHour:      _revenuePerHour,
            profitPerHour:       _profitPerHour,
            formatMinutes:       _formatMinutes,
          ),
          const SizedBox(height: 12),
          ReportChartsWidget(appointments: _appointments),
          const SizedBox(height: 12),
          ReportAppointmentsTableWidget(appointments: _appointments),
          const SizedBox(height: 16),
          ReportExportWidget(
            appointments:        _appointments,
            grossRevenue:        _grossRevenue,
            barberProfit:        _barberProfit,
            deductions:          _deductions,
            netBalance:          _netBalance,
            productivity:        _productivity,
            avgDuration:         _avgDuration,
            totalWorkingMinutes: _totalWorkingMinutes,
            totalServingMinutes: _totalServingMinutes,
            idleMinutes:         _idleMinutes,
            revenuePerHour:      _revenuePerHour,
            profitPerHour:       _profitPerHour,
            barberName:          _settings.barberName,
            selectedDate:        _selectedDate,
            formatMinutes:       _formatMinutes,
          ),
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    ReportFinancialSummaryWidget(
                      grossRevenue:      _grossRevenue,
                      barberProfit:      _barberProfit,
                      deductions:        _deductions,
                      netBalance:        _netBalance,
                      commissionPercent: _settings.commissionPercent,
                    ),
                    const SizedBox(height: 12),
                    ReportComparisonWidget(
                      todayProfit:     _barberProfit,
                      yesterdayProfit: _yesterdayProfit,
                      todayCount:      _appointments.length,
                      yesterdayCount:  _yesterdayAppointments.length,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ReportProductivityWidget(
                  totalWorkingMinutes: _totalWorkingMinutes,
                  totalServingMinutes: _totalServingMinutes,
                  idleMinutes:         _idleMinutes,
                  productivity:        _productivity,
                  avgDuration:         _avgDuration,
                  revenuePerHour:      _revenuePerHour,
                  profitPerHour:       _profitPerHour,
                  formatMinutes:       _formatMinutes,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ReportChartsWidget(appointments: _appointments),
          const SizedBox(height: 16),
          ReportAppointmentsTableWidget(appointments: _appointments),
          const SizedBox(height: 16),
          ReportExportWidget(
            appointments:        _appointments,
            grossRevenue:        _grossRevenue,
            barberProfit:        _barberProfit,
            deductions:          _deductions,
            netBalance:          _netBalance,
            productivity:        _productivity,
            avgDuration:         _avgDuration,
            totalWorkingMinutes: _totalWorkingMinutes,
            totalServingMinutes: _totalServingMinutes,
            idleMinutes:         _idleMinutes,
            revenuePerHour:      _revenuePerHour,
            profitPerHour:       _profitPerHour,
            barberName:          _settings.barberName,
            selectedDate:        _selectedDate,
            formatMinutes:       _formatMinutes,
          ),
        ],
      ),
    );
  }
}
