import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/appointment_model.dart';

class SupabaseService {
  static SupabaseService? _instance;
  static SupabaseService get instance => _instance ??= SupabaseService._();

  SupabaseService._();

  // Credenciais fixas
  static const String _supabaseUrl = 'https://sxxssscassqlwxuelhic.supabase.co';
  static const String _supabaseAnonKey =
      'sb_publishable_jjgmunpFIZpdNbkxpolsiQ_Dn9CRwBL';

  // user_id fixo até autenticação ser implementada
  static const String _defaultUserId =
      '00000000-0000-0000-0000-000000000001';

  // Initialize Supabase - call this in main()
  static Future<void> initialize() async {
    try {
      await Supabase.initialize(
        url: _supabaseUrl,
        anonKey: _supabaseAnonKey,
      );
    } catch (e) {
      debugPrint('SupabaseService.initialize error: $e');
    }
  }

  // Get Supabase client
  SupabaseClient get client => Supabase.instance.client;

  // ============================================================
  // TEST CONNECTION
  // ============================================================
  Future<bool> testConnection() async {
    try {
      await client
          .from('appointments')
          .select('id')
          .limit(1)
          .timeout(const Duration(seconds: 5));
      return true;
    } catch (e) {
      debugPrint('testConnection error: $e');
      return false;
    }
  }

  // ============================================================
  // APPOINTMENTS
  // ============================================================

  Future<List<AppointmentModel>> getAppointments({DateTime? date}) async {
    try {
      var query = client
          .from('appointments')
          .select()
          .eq('user_id', _defaultUserId);

      if (date != null) {
        final startOfDay = DateTime(date.year, date.month, date.day);
        final endOfDay = startOfDay
            .add(const Duration(days: 1))
            .subtract(const Duration(milliseconds: 1));
        query = query
            .gte('start_time_ms', startOfDay.millisecondsSinceEpoch)
            .lte('start_time_ms', endOfDay.millisecondsSinceEpoch);
      }

      final rows = await query.order('start_time_ms');

      return rows.map<AppointmentModel>((row) {
        return AppointmentModel.fromMap(_rowToFlutterMap(row));
      }).toList();
    } catch (e) {
      debugPrint('getAppointments error: $e');
      return [];
    }
  }

  Future<bool> createAppointment(AppointmentModel appointment) async {
    try {
      await client.from('appointments').insert(_appointmentToRow(appointment));
      return true;
    } catch (e) {
      debugPrint('createAppointment error: $e');
      return false;
    }
  }

  Future<bool> updateAppointment(AppointmentModel appointment) async {
    try {
      await client
          .from('appointments')
          .update(_appointmentToRow(appointment))
          .eq('id', appointment.id);
      return true;
    } catch (e) {
      debugPrint('updateAppointment error: $e');
      return false;
    }
  }

  Future<bool> deleteAppointment(String id) async {
    try {
      await client.from('appointments').delete().eq('id', id);
      return true;
    } catch (e) {
      debugPrint('deleteAppointment error: $e');
      return false;
    }
  }

  // ============================================================
  // SERVICES
  // ============================================================

  Future<List<ServiceModel>> getServices() async {
    try {
      final rows = await client
          .from('services')
          .select()
          .eq('user_id', _defaultUserId)
          .order('created_at');

      return rows.map<ServiceModel>((row) {
        return ServiceModel.fromMap(_serviceRowToMap(row));
      }).toList();
    } catch (e) {
      debugPrint('getServices error: $e');
      return [];
    }
  }

  Future<bool> saveService(ServiceModel service) async {
    try {
      await client.from('services').upsert(_serviceToRow(service));
      return true;
    } catch (e) {
      debugPrint('saveService error: $e');
      return false;
    }
  }

  Future<bool> deleteService(String id) async {
    try {
      await client.from('services').delete().eq('id', id);
      return true;
    } catch (e) {
      debugPrint('deleteService error: $e');
      return false;
    }
  }

  // ============================================================
  // EXPENSES
  // ============================================================

  Future<List<ExpenseModel>> getExpenses() async {
    try {
      final rows = await client
          .from('expenses')
          .select()
          .eq('user_id', _defaultUserId)
          .order('due_day');

      return rows.map<ExpenseModel>((row) {
        return ExpenseModel.fromMap(_expenseRowToMap(row));
      }).toList();
    } catch (e) {
      debugPrint('getExpenses error: $e');
      return [];
    }
  }

  Future<bool> saveExpense(ExpenseModel expense) async {
    try {
      await client.from('expenses').upsert(_expenseToRow(expense));
      return true;
    } catch (e) {
      debugPrint('saveExpense error: $e');
      return false;
    }
  }

  Future<bool> deleteExpense(String id) async {
    try {
      await client.from('expenses').delete().eq('id', id);
      return true;
    } catch (e) {
      debugPrint('deleteExpense error: $e');
      return false;
    }
  }

  // ============================================================
  // SETTINGS
  // ============================================================

  Future<BarberSettings> getSettings() async {
    try {
      final rows = await client
          .from('settings')
          .select()
          .eq('user_id', _defaultUserId)
          .limit(1);

      if (rows.isEmpty) return BarberSettings.defaults();
      return BarberSettings.fromMap(_settingsRowToMap(rows.first));
    } catch (e) {
      debugPrint('getSettings error: $e');
      return BarberSettings.defaults();
    }
  }

  Future<bool> saveSettings(BarberSettings settings) async {
    try {
      await client.from('settings').upsert({
        'user_id': _defaultUserId,
        'barber_name': settings.barberName,
        'commission_percent': settings.commissionPercent,
        'working_hours_per_day': settings.workingHoursPerDay,
        'working_days_per_month': settings.workingDaysPerMonth,
      });
      return true;
    } catch (e) {
      debugPrint('saveSettings error: $e');
      return false;
    }
  }

  // ============================================================
  // HELPERS — conversão banco (snake_case) ↔ Flutter (camelCase)
  // ============================================================

  Map<String, dynamic> _rowToFlutterMap(Map<String, dynamic> row) {
    return {
      'id': row['id'],
      'startTimeMs': row['start_time_ms'],
      'endTimeMs': row['end_time_ms'],
      'service': row['service'],
      'value': row['value'],
      'commissionPercent': row['commission_percent'],
      'isEdited': row['is_edited'] ?? false,
    };
  }

  Map<String, dynamic> _appointmentToRow(AppointmentModel a) {
    return {
      'id': a.id,
      'user_id': _defaultUserId,
      'start_time_ms': a.startTime.millisecondsSinceEpoch,
      'end_time_ms': a.endTime.millisecondsSinceEpoch,
      'service': a.service.toMap(),
      'value': a.value,
      'commission_percent': a.commissionPercent,
      'is_edited': a.isEdited,
    };
  }

  Map<String, dynamic> _serviceRowToMap(Map<String, dynamic> row) {
    return {
      'id': row['id'],
      'name': row['name'],
      'price': row['price'],
      'avgDurationMinutes': row['avg_duration_minutes'],
      'type': row['type'],
    };
  }

  Map<String, dynamic> _serviceToRow(ServiceModel s) {
    return {
      'id': s.id,
      'user_id': _defaultUserId,
      'name': s.name,
      'price': s.price,
      'avg_duration_minutes': s.avgDurationMinutes,
      'type': s.toMap()['type'],
    };
  }

  Map<String, dynamic> _expenseRowToMap(Map<String, dynamic> row) {
    return {
      'id': row['id'],
      'name': row['name'],
      'value': row['value'],
      'dueDay': row['due_day'],
    };
  }

  Map<String, dynamic> _expenseToRow(ExpenseModel e) {
    return {
      'id': e.id,
      'user_id': _defaultUserId,
      'name': e.name,
      'value': e.value,
      'due_day': e.dueDay,
    };
  }

  Map<String, dynamic> _settingsRowToMap(Map<String, dynamic> row) {
    return {
      'barberName': row['barber_name'],
      'commissionPercent': row['commission_percent'],
      'workingHoursPerDay': row['working_hours_per_day'],
      'workingDaysPerMonth': row['working_days_per_month'],
    };
  }
}
