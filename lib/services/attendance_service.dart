import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/date_utils.dart';

class AttendanceService {
  final SupabaseClient _client = Supabase.instance.client;

  // Verilen route_stop id'leri için bugüne ait en güncel durumu döner.
  // Bir durak için birden fazla kayıt varsa (düzeltme/geri alma), en son
  // zaman damgalı olan geçerli kabul edilir.
  Future<Map<String, String>> latestStatusesForToday(List<String> routeStopIds) async {
    if (routeStopIds.isEmpty) return {};

    final dateStr = formatDateYmd(DateTime.now());

    final rows = await _client
        .from('attendance_logs')
        .select('route_stop_id, status, timestamp')
        .inFilter('route_stop_id', routeStopIds)
        .eq('date', dateStr)
        .order('timestamp');

    final latest = <String, String>{};
    for (final row in rows as List) {
      final map = row as Map<String, dynamic>;
      latest[map['route_stop_id'] as String] = map['status'] as String;
    }
    return latest;
  }

  Future<void> setStatus(String routeStopId, String status) async {
    await _client.from('attendance_logs').insert({
      'route_stop_id': routeStopId,
      'status': status,
    });
  }
}
