import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/report_models.dart';
import '../utils/date_utils.dart';

class ReportsService {
  final SupabaseClient _client = Supabase.instance.client;

  // Seçilen tarihte hangi öğrencinin hangi rotada bindiğini/binmediğini
  // gösterir. Bir durak için aynı gün birden fazla kayıt varsa (düzeltme),
  // en son zaman damgalı olan geçerli kabul edilir.
  Future<List<AttendanceReportRow>> logsForDate(DateTime date) async {
    final dateStr = formatDateYmd(date);
    final rows = await _client
        .from('attendance_logs')
        .select('route_stop_id, status, timestamp, route_stop:route_stops(student:students(full_name), route:routes(name))')
        .eq('date', dateStr)
        .order('timestamp');

    final latestByStop = <String, Map<String, dynamic>>{};
    for (final row in rows as List) {
      final map = row as Map<String, dynamic>;
      latestByStop[map['route_stop_id'] as String] = map;
    }

    final result = latestByStop.values.map((map) {
      final routeStop = map['route_stop'] as Map<String, dynamic>?;
      final student = routeStop?['student'] as Map<String, dynamic>?;
      final route = routeStop?['route'] as Map<String, dynamic>?;
      return AttendanceReportRow(
        routeName: route?['name'] as String? ?? 'Bilinmeyen rota',
        studentName: student?['full_name'] as String? ?? 'Bilinmeyen öğrenci',
        status: map['status'] as String,
        timestamp: DateTime.parse(map['timestamp'] as String),
      );
    }).toList();

    result.sort((a, b) => a.routeName.compareTo(b.routeName));
    return result;
  }

  // Son 30 gün içinde her öğrencinin kaç gün "bindi" olarak işaretlenmediğini
  // (binmedi/devamsız ya da hiç kayıt yoksa) hesaplar.
  Future<List<StudentAbsenceSummary>> last30DaysAbsenceSummary() async {
    final since = DateTime.now().subtract(const Duration(days: 29));
    final sinceStr = formatDateYmd(since);

    final studentsRows = await _client.from('students').select('id, full_name');
    final studentNames = <String, String>{
      for (final row in studentsRows as List)
        (row as Map<String, dynamic>)['id'] as String: row['full_name'] as String,
    };

    final logRows = await _client
        .from('attendance_logs')
        .select('date, status, route_stop:route_stops(student:students(id))')
        .gte('date', sinceStr)
        .order('timestamp');

    // (studentId, date) başına en son durumu tut.
    final latestByStudentDate = <String, String>{};
    for (final row in logRows as List) {
      final map = row as Map<String, dynamic>;
      final routeStop = map['route_stop'] as Map<String, dynamic>?;
      final student = routeStop?['student'] as Map<String, dynamic>?;
      final studentId = student?['id'] as String?;
      if (studentId == null) continue;
      latestByStudentDate['$studentId|${map['date']}'] = map['status'] as String;
    }

    final absentDaysByStudent = <String, int>{};
    for (final entry in latestByStudentDate.entries) {
      final studentId = entry.key.split('|').first;
      if (entry.value != 'picked_up') {
        absentDaysByStudent[studentId] = (absentDaysByStudent[studentId] ?? 0) + 1;
      }
    }

    final summary = studentNames.entries
        .map((e) => StudentAbsenceSummary(
              studentName: e.value,
              absentDays: absentDaysByStudent[e.key] ?? 0,
            ))
        .toList();
    summary.sort((a, b) => b.absentDays.compareTo(a.absentDays));
    return summary;
  }
}
