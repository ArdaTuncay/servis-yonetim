import '../models/route_stop.dart';

// Sıradaki durakları içeren bir Google Maps çoklu-durak yol tarifi linki
// üretir. API key gerekmez (https://developers.google.com/maps/documentation/urls/get-started).
String? buildGoogleMapsDirectionsUrl(List<RouteStop> stops) {
  final points = <String>[];
  for (final stop in stops) {
    final student = stop.student;
    if (student == null) continue;
    if (student.lat != null && student.lng != null) {
      points.add('${student.lat},${student.lng}');
    } else if (student.addressText != null && student.addressText!.trim().isNotEmpty) {
      points.add(student.addressText!.trim());
    }
  }

  if (points.isEmpty) return null;

  final destination = points.last;
  final waypoints = points.sublist(0, points.length - 1);

  final uri = Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'destination': destination,
    'travelmode': 'driving',
    if (waypoints.isNotEmpty) 'waypoints': waypoints.join('|'),
  });

  return uri.toString();
}
