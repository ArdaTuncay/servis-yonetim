import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/route_model.dart';
import '../../state/auth_state.dart';
import 'route_run_screen.dart';

class DriverRoutesTab extends StatefulWidget {
  const DriverRoutesTab({super.key});

  @override
  State<DriverRoutesTab> createState() => _DriverRoutesTabState();
}

class _DriverRoutesTabState extends State<DriverRoutesTab> {
  final _client = Supabase.instance.client;
  List<RouteModel> _routes = [];
  bool _loading = true;
  String? _error;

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
      final driverId = context.read<AppAuthState>().profile!.id;
      // GEÇİCİ: gün filtresi henüz eklenmedi, şoföre atanmış tüm rotalar
      // gösteriliyor (Faz 3 test notu — gerçek gün filtresi sonra eklenecek).
      final rows = await _client
          .from('routes')
          .select('*, driver:app_users(full_name)')
          .eq('driver_id', driverId)
          .order('day_of_week');
      if (!mounted) return;
      setState(() {
        _routes = (rows as List)
            .map((row) => RouteModel.fromMap(row as Map<String, dynamic>))
            .toList();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Rotalar yüklenemedi: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, style: const TextStyle(color: Colors.red)))
              : _routes.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 80),
                        Center(child: Text('Sana atanmış bir rota yok.')),
                      ],
                    )
                  : ListView.builder(
                      itemCount: _routes.length,
                      itemBuilder: (context, index) {
                        final route = _routes[index];
                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          child: ListTile(
                            leading: const Icon(Icons.directions_bus),
                            title: Text(route.name),
                            subtitle: Text(route.dayLabel),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => RouteRunScreen(route: route)),
                              );
                            },
                          ),
                        );
                      },
                    ),
    );
  }
}
