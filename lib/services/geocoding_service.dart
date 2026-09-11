import 'dart:convert';
import 'package:http/http.dart' as http;

class GeocodeResult {
  final double lat;
  final double lng;

  GeocodeResult({required this.lat, required this.lng});
}

// OpenStreetMap Nominatim kullanım politikası: en fazla saniyede 1 istek ve
// tanımlayıcı bir User-Agent zorunlu. https://operations.osmfoundation.org/policies/nominatim/
class GeocodingService {
  static DateTime? _lastRequestAt;
  static const _minInterval = Duration(milliseconds: 1100);

  static Future<GeocodeResult?> search(String query) async {
    if (query.trim().isEmpty) return null;

    final lastRequestAt = _lastRequestAt;
    if (lastRequestAt != null) {
      final elapsed = DateTime.now().difference(lastRequestAt);
      if (elapsed < _minInterval) {
        await Future.delayed(_minInterval - elapsed);
      }
    }
    _lastRequestAt = DateTime.now();

    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': query,
      'format': 'json',
      'limit': '1',
    });

    final response = await http.get(
      uri,
      headers: {'User-Agent': 'ServisYonetimSistemi/1.0 (pilot/demo project)'},
    );

    if (response.statusCode != 200) return null;

    final results = jsonDecode(response.body) as List;
    if (results.isEmpty) return null;

    final first = results.first as Map<String, dynamic>;
    final lat = double.tryParse(first['lat'] as String);
    final lon = double.tryParse(first['lon'] as String);
    if (lat == null || lon == null) return null;

    return GeocodeResult(lat: lat, lng: lon);
  }
}
