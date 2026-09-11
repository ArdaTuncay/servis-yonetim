import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/route_model.dart';
import '../../models/route_stop.dart';
import '../../services/attendance_service.dart';
import '../../services/routes_service.dart';
import '../../utils/google_maps_link.dart';

class RouteRunScreen extends StatefulWidget {
  final RouteModel route;

  const RouteRunScreen({super.key, required this.route});

  @override
  State<RouteRunScreen> createState() => _RouteRunScreenState();
}

class _RouteRunScreenState extends State<RouteRunScreen> {
  final _routesService = RoutesService();
  final _attendanceService = AttendanceService();

  List<RouteStop> _stops = [];
  final Map<String, String> _statusByStopId = {};
  bool _loading = true;
  String? _error;
  bool _completedNotified = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final stops = await _routesService.listStops(widget.route.id);
      final statuses = await _attendanceService.latestStatusesForToday(
        stops.map((s) => s.id).toList(),
      );
      if (!mounted) return;
      setState(() {
        _stops = stops;
        _statusByStopId
          ..clear()
          ..addAll(statuses);
      });
      _checkCompletion();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Durak listesi yüklenemedi: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _isPickedUp => _stops.isNotEmpty && _stops.every((s) => _statusByStopId[s.id] == 'picked_up');

  void _checkCompletion() {
    if (_stops.isNotEmpty && _isPickedUp && !_completedNotified) {
      _completedNotified = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Rota tamamlandı! Tüm öğrenciler bindi olarak işaretlendi.'),
            backgroundColor: Colors.green,
          ),
        );
      });
    } else if (!_isPickedUp) {
      _completedNotified = false;
    }
  }

  Future<void> _togglePickedUp(RouteStop stop, bool value) async {
    final previous = _statusByStopId[stop.id];
    setState(() => _statusByStopId[stop.id] = value ? 'picked_up' : 'not_picked_up');
    try {
      await _attendanceService.setStatus(stop.id, value ? 'picked_up' : 'not_picked_up');
      _checkCompletion();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (previous != null) {
          _statusByStopId[stop.id] = previous;
        } else {
          _statusByStopId.remove(stop.id);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Kaydedilemedi: $e')));
    }
  }

  Future<void> _openInGoogleMaps() async {
    final url = buildGoogleMapsDirectionsUrl(_stops);
    if (url == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Durakların konum/adres bilgisi yok, harita linki oluşturulamadı.')),
      );
      return;
    }
    final uri = Uri.parse(url);
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Google Maps açılamadı.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.route.name)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, style: const TextStyle(color: Colors.red)))
              : Column(
                  children: [
                    if (_isPickedUp && _stops.isNotEmpty)
                      Container(
                        width: double.infinity,
                        color: Colors.green.shade100,
                        padding: const EdgeInsets.all(12),
                        child: const Text(
                          'Rota tamamlandı — tüm öğrenciler bindi.',
                          style: TextStyle(fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    Expanded(
                      child: _stops.isEmpty
                          ? const Center(child: Text('Bu rotada öğrenci yok.'))
                          : ListView.builder(
                              itemCount: _stops.length,
                              itemBuilder: (context, index) {
                                final stop = _stops[index];
                                final pickedUp = _statusByStopId[stop.id] == 'picked_up';
                                return CheckboxListTile(
                                  secondary: CircleAvatar(child: Text('${stop.sequenceNo}')),
                                  title: Text(stop.student?.fullName ?? 'Bilinmeyen öğrenci'),
                                  subtitle: Text(stop.student?.addressText ?? ''),
                                  value: pickedUp,
                                  onChanged: (value) => _togglePickedUp(stop, value ?? false),
                                );
                              },
                            ),
                    ),
                  ],
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _stops.isEmpty ? null : _openInGoogleMaps,
        icon: const Icon(Icons.map),
        label: const Text('Google Maps\'te Aç'),
      ),
    );
  }
}
