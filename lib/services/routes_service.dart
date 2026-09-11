import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/driver_option.dart';
import '../models/route_model.dart';
import '../models/route_stop.dart';

class RoutesService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<RouteModel>> list() async {
    final rows = await _client
        .from('routes')
        .select('*, driver:app_users(full_name)')
        .order('day_of_week');
    return (rows as List)
        .map((row) => RouteModel.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  Future<String> create({
    required String companyId,
    required String name,
    required int dayOfWeek,
  }) async {
    final row = await _client
        .from('routes')
        .insert({
          'company_id': companyId,
          'name': name,
          'day_of_week': dayOfWeek,
        })
        .select()
        .single();
    return row['id'] as String;
  }

  Future<void> delete(String routeId) async {
    await _client.from('routes').delete().eq('id', routeId);
  }

  Future<void> assignDriver(String routeId, String? driverId) async {
    await _client.from('routes').update({'driver_id': driverId}).eq('id', routeId);
  }

  Future<List<DriverOption>> listDrivers() async {
    final rows = await _client
        .from('app_users')
        .select('id, full_name')
        .eq('role', 'driver')
        .order('full_name');
    return (rows as List)
        .map((row) => DriverOption.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  Future<List<RouteStop>> listStops(String routeId) async {
    final rows = await _client
        .from('route_stops')
        .select('*, student:students(*)')
        .eq('route_id', routeId)
        .order('sequence_no');
    return (rows as List)
        .map((row) => RouteStop.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  Future<void> addStop({
    required String routeId,
    required String studentId,
    required int nextSequenceNo,
  }) async {
    await _client.from('route_stops').insert({
      'route_id': routeId,
      'student_id': studentId,
      'sequence_no': nextSequenceNo,
    });
  }

  Future<void> removeStop(String routeStopId) async {
    await _client.from('route_stops').delete().eq('id', routeStopId);
  }

  // route_stops.sequence_no üzerinde (route_id, sequence_no) unique kısıtı var.
  // Sırayı tek geçişte güncellemek geçici çakışmalara yol açabileceği için
  // önce hepsini benzersiz negatif değerlere, sonra hedef sıraya taşıyoruz.
  Future<void> reorderStops(List<RouteStop> newOrder) async {
    for (var i = 0; i < newOrder.length; i++) {
      await _client
          .from('route_stops')
          .update({'sequence_no': -(i + 1)})
          .eq('id', newOrder[i].id);
    }
    for (var i = 0; i < newOrder.length; i++) {
      await _client
          .from('route_stops')
          .update({'sequence_no': i + 1})
          .eq('id', newOrder[i].id);
    }
  }
}
