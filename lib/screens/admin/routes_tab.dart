import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/route_model.dart';
import '../../services/routes_service.dart';
import '../../state/auth_state.dart';
import 'route_detail_screen.dart';
import 'route_form_dialog.dart';

class RoutesTab extends StatefulWidget {
  const RoutesTab({super.key});

  @override
  State<RoutesTab> createState() => _RoutesTabState();
}

class _RoutesTabState extends State<RoutesTab> {
  final _service = RoutesService();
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
      final routes = await _service.list();
      if (!mounted) return;
      setState(() => _routes = routes);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Rotalar yüklenemedi: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createRoute() async {
    final companyId = context.read<AppAuthState>().profile!.companyId;
    final result = await showDialog<RouteFormResult>(
      context: context,
      builder: (_) => const RouteFormDialog(),
    );
    if (result == null) return;

    try {
      await _service.create(companyId: companyId, name: result.name, dayOfWeek: result.dayOfWeek);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Oluşturulamadı: $e')));
    }
  }

  Future<void> _confirmDelete(RouteModel route) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Rotayı Sil'),
        content: Text('${route.name} silinsin mi? Bu işlem geri alınamaz.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('İptal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _service.delete(route.id);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Silinemedi: $e')));
    }
  }

  Future<void> _openDetail(RouteModel route) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RouteDetailScreen(route: route)),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!, style: const TextStyle(color: Colors.red)))
                : _routes.isEmpty
                    ? const Center(child: Text('Henüz rota oluşturulmadı.'))
                    : ListView.builder(
                        itemCount: _routes.length,
                        itemBuilder: (context, index) {
                          final route = _routes[index];
                          return ListTile(
                            title: Text(route.name),
                            subtitle: Text(
                              '${route.dayLabel} · Şoför: ${route.driverName ?? 'Atanmadı'}',
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _confirmDelete(route),
                            ),
                            onTap: () => _openDetail(route),
                          );
                        },
                      ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createRoute,
        icon: const Icon(Icons.add),
        label: const Text('Rota Oluştur'),
      ),
    );
  }
}
