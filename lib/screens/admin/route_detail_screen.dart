import 'package:flutter/material.dart';

import '../../models/driver_option.dart';
import '../../models/route_model.dart';
import '../../models/route_stop.dart';
import '../../models/student.dart';
import '../../services/osrm_service.dart';
import '../../services/routes_service.dart';
import '../../services/students_service.dart';

class RouteDetailScreen extends StatefulWidget {
  final RouteModel route;

  const RouteDetailScreen({super.key, required this.route});

  @override
  State<RouteDetailScreen> createState() => _RouteDetailScreenState();
}

class _RouteDetailScreenState extends State<RouteDetailScreen> {
  final _routesService = RoutesService();
  final _studentsService = StudentsService();

  List<RouteStop> _stops = [];
  List<DriverOption> _drivers = [];
  String? _selectedDriverId;
  bool _loading = true;
  bool _optimizing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedDriverId = widget.route.driverId;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _routesService.listStops(widget.route.id),
        _routesService.listDrivers(),
      ]);
      if (!mounted) return;
      setState(() {
        _stops = results[0] as List<RouteStop>;
        _drivers = results[1] as List<DriverOption>;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Rota detayı yüklenemedi: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _assignDriver(String? driverId) async {
    final previous = _selectedDriverId;
    setState(() => _selectedDriverId = driverId);
    try {
      await _routesService.assignDriver(widget.route.id, driverId);
    } catch (e) {
      if (!mounted) return;
      setState(() => _selectedDriverId = previous);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Şoför atanamadı: $e')));
    }
  }

  Future<void> _onReorder(int oldIndex, int newIndex) async {
    setState(() {
      final item = _stops.removeAt(oldIndex);
      _stops.insert(newIndex, item);
    });
    try {
      await _routesService.reorderStops(_stops);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Sıra kaydedilemedi: $e')));
      _load();
    }
  }

  Future<void> _removeStop(RouteStop stop) async {
    try {
      await _routesService.removeStop(stop.id);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Çıkarılamadı: $e')));
    }
  }

  Future<void> _autoOptimize() async {
    setState(() => _optimizing = true);
    try {
      final optimizedOrder = await OsrmService.optimizeOrder(_stops);
      await _routesService.reorderStops(optimizedOrder);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rota otomatik olarak optimize edildi.')),
      );
    } on OsrmException catch (e) {
      // Mevcut manuel sıra korunur, sadece hata gösterilir.
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Optimize edilemedi: $e')));
    } finally {
      if (mounted) setState(() => _optimizing = false);
    }
  }

  Future<void> _openAddStudentSheet() async {
    List<Student> allStudents;
    try {
      allStudents = await _studentsService.list();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Öğrenciler yüklenemedi: $e')));
      return;
    }

    final addedIds = _stops.map((s) => s.studentId).toSet();
    final available = allStudents.where((s) => !addedIds.contains(s.id)).toList();

    if (!mounted) return;
    final selected = await showModalBottomSheet<Student>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          builder: (context, scrollController) {
            if (available.isEmpty) {
              return const Center(child: Text('Eklenecek başka öğrenci yok.'));
            }
            return ListView.builder(
              controller: scrollController,
              itemCount: available.length,
              itemBuilder: (context, index) {
                final student = available[index];
                return ListTile(
                  title: Text(student.fullName),
                  subtitle: Text(student.addressText ?? ''),
                  onTap: () => Navigator.of(context).pop(student),
                );
              },
            );
          },
        );
      },
    );

    if (selected == null) return;

    try {
      final nextSeq = _stops.isEmpty
          ? 1
          : _stops.map((s) => s.sequenceNo).reduce((a, b) => a > b ? a : b) + 1;
      await _routesService.addStop(
        routeId: widget.route.id,
        studentId: selected.id,
        nextSequenceNo: nextSeq,
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Eklenemedi: $e')));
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
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Gün: ${widget.route.dayLabel}',
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String?>(
                            initialValue: _selectedDriverId,
                            decoration: const InputDecoration(labelText: 'Şoför Ata'),
                            items: [
                              const DropdownMenuItem<String?>(value: null, child: Text('Atanmadı')),
                              ..._drivers.map(
                                (d) => DropdownMenuItem<String?>(value: d.id, child: Text(d.fullName)),
                              ),
                            ],
                            onChanged: _assignDriver,
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Duraklar (${_stops.length})',
                              style: Theme.of(context).textTheme.titleMedium),
                          OutlinedButton.icon(
                            onPressed: (_optimizing || _stops.length < 2) ? null : _autoOptimize,
                            icon: _optimizing
                                ? const SizedBox(
                                    height: 16,
                                    width: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.auto_fix_high),
                            label: const Text('Otomatik Optimize Et'),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text('Ya da sürükleyerek manuel sırala',
                            style: Theme.of(context).textTheme.bodySmall),
                      ),
                    ),
                    Expanded(
                      child: _stops.isEmpty
                          ? const Center(child: Text('Bu rotaya henüz öğrenci eklenmedi.'))
                          : ReorderableListView.builder(
                              itemCount: _stops.length,
                              onReorderItem: _onReorder,
                              itemBuilder: (context, index) {
                                final stop = _stops[index];
                                return ListTile(
                                  key: ValueKey(stop.id),
                                  leading: CircleAvatar(child: Text('${stop.sequenceNo}')),
                                  title: Text(stop.student?.fullName ?? 'Bilinmeyen öğrenci'),
                                  subtitle: Text(stop.student?.addressText ?? ''),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.close, color: Colors.red),
                                    onPressed: () => _removeStop(stop),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddStudentSheet,
        icon: const Icon(Icons.person_add),
        label: const Text('Öğrenci Ekle'),
      ),
    );
  }
}
