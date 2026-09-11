import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/route_stop.dart';

class OsrmException implements Exception {
  final String message;
  OsrmException(this.message);

  @override
  String toString() => message;
}

// OSRM demo sunucusu (https://router.project-osrm.org) ücretsizdir ve API key
// gerektirmez, ama genel kullanıma açık olduğu için ağır/yoğun ticari kullanım
// için resmi olarak önerilmez. Gerçek kullanıcı sayısı artarsa kendi OSRM
// sunucumuzu barındırmayı düşün.
class OsrmService {
  static Future<List<RouteStop>> optimizeOrder(List<RouteStop> stops) async {
    if (stops.length < 2) {
      throw OsrmException('Optimize etmek için en az 2 durak gerekli.');
    }

    final missing = stops.where((s) => s.student?.lat == null || s.student?.lng == null).toList();
    if (missing.isNotEmpty) {
      final names = missing.map((s) => s.student?.fullName ?? 'Bilinmeyen öğrenci').join(', ');
      throw OsrmException('Şu öğrencilerin konumu (lat/lng) eksik, optimize edilemedi: $names');
    }

    final coords = stops.map((s) => '${s.student!.lng},${s.student!.lat}').join(';');
    // roundtrip=false tek başına OSRM'in trip servisinde "NotImplemented"
    // hatası veriyor (OSRM açık bir gezi için source/destination'ın sabit
    // uçlar olmasını istiyor) — ilk durağı başlangıç, son durağı bitiş
    // olarak sabitliyoruz ki servis dairesel olmayan sırayı hesaplayabilsin.
    final uri = Uri.parse(
      'https://router.project-osrm.org/trip/v1/driving/$coords'
      '?roundtrip=false&source=first&destination=last',
    );
    // ignore: avoid_print
    print('[OSRM] İstek: $uri');

    http.Response response;
    try {
      response = await http.get(uri);
    } catch (e) {
      throw OsrmException('OSRM sunucusuna ulaşılamadı: $e');
    }

    // ignore: avoid_print
    print('[OSRM] Yanıt (HTTP ${response.statusCode}): ${response.body}');

    Map<String, dynamic>? body;
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      body = null;
    }

    if (response.statusCode != 200 || body == null || body['code'] != 'Ok') {
      final code = body?['code'] ?? 'HTTP ${response.statusCode}';
      final message = body?['message'] ?? 'Bilinmeyen hata';
      throw OsrmException('OSRM optimize edemedi ($code): $message');
    }

    final waypoints = body['waypoints'] as List?;
    if (waypoints == null || waypoints.length != stops.length) {
      throw OsrmException('OSRM yanıtı beklenmeyen formatta.');
    }

    final indexed = List.generate(
      stops.length,
      (i) => MapEntry(waypoints[i]['waypoint_index'] as int, stops[i]),
    );
    indexed.sort((a, b) => a.key.compareTo(b.key));
    return indexed.map((e) => e.value).toList();
  }
}
