import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/report_models.dart';
import '../../services/reports_service.dart';
import '../../utils/date_utils.dart';

class ReportsTab extends StatefulWidget {
  const ReportsTab({super.key});

  @override
  State<ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<ReportsTab> {
  final _service = ReportsService();

  DateTime _selectedDate = DateTime.now();
  List<AttendanceReportRow> _dailyRows = [];
  List<StudentAbsenceSummary> _absenceSummary = [];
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
      final results = await Future.wait([
        _service.logsForDate(_selectedDate),
        _service.last30DaysAbsenceSummary(),
      ]);
      if (!mounted) return;
      setState(() {
        _dailyRows = results[0] as List<AttendanceReportRow>;
        _absenceSummary = results[1] as List<StudentAbsenceSummary>;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Rapor yüklenemedi: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    setState(() => _selectedDate = picked);
    _load();
  }

  Future<void> _exportDailyCsv() async {
    final buffer = StringBuffer();
    buffer.writeln('Rota,Ogrenci,Durum,Saat');
    for (final row in _dailyRows) {
      final time =
          '${row.timestamp.toLocal().hour.toString().padLeft(2, '0')}:${row.timestamp.toLocal().minute.toString().padLeft(2, '0')}';
      buffer.writeln('${_csvEscape(row.routeName)},${_csvEscape(row.studentName)},${statusLabel(row.status)},$time');
    }
    final uri = Uri.dataFromString(buffer.toString(), mimeType: 'text/csv', encoding: utf8);
    final launched = await launchUrl(uri);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('CSV açılamadı.')));
    }
  }

  String _csvEscape(String value) => value.contains(',') ? '"$value"' : value;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, style: const TextStyle(color: Colors.red)))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Tarih: ${formatDateYmd(_selectedDate)}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Row(
                          children: [
                            TextButton.icon(
                              onPressed: _pickDate,
                              icon: const Icon(Icons.calendar_today),
                              label: const Text('Tarih Seç'),
                            ),
                            IconButton(
                              onPressed: _dailyRows.isEmpty ? null : _exportDailyCsv,
                              icon: const Icon(Icons.download),
                              tooltip: 'CSV Olarak Dışa Aktar',
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _dailyRows.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Text('Bu tarihte kayıt yok.'),
                          )
                        : SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              columns: const [
                                DataColumn(label: Text('Rota')),
                                DataColumn(label: Text('Öğrenci')),
                                DataColumn(label: Text('Durum')),
                                DataColumn(label: Text('Saat')),
                              ],
                              rows: _dailyRows.map((row) {
                                final local = row.timestamp.toLocal();
                                final time =
                                    '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
                                return DataRow(cells: [
                                  DataCell(Text(row.routeName)),
                                  DataCell(Text(row.studentName)),
                                  DataCell(Text(statusLabel(row.status))),
                                  DataCell(Text(time)),
                                ]);
                              }).toList(),
                            ),
                          ),
                    const Divider(height: 32),
                    Text(
                      'Son 30 Gün Devamsızlık Özeti',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    _absenceSummary.isEmpty
                        ? const Text('Kayıtlı öğrenci yok.')
                        : SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              columns: const [
                                DataColumn(label: Text('Öğrenci')),
                                DataColumn(label: Text('Devamsız Gün Sayısı')),
                              ],
                              rows: _absenceSummary
                                  .map((s) => DataRow(cells: [
                                        DataCell(Text(s.studentName)),
                                        DataCell(Text('${s.absentDays}')),
                                      ]))
                                  .toList(),
                            ),
                          ),
                  ],
                ),
    );
  }
}
