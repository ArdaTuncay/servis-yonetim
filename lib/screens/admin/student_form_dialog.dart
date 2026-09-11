import 'package:flutter/material.dart';

import '../../models/student.dart';
import '../../services/geocoding_service.dart';

class StudentFormDialog extends StatefulWidget {
  final Student? existing;

  const StudentFormDialog({super.key, this.existing});

  @override
  State<StudentFormDialog> createState() => _StudentFormDialogState();
}

class _StudentFormDialogState extends State<StudentFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _fullNameController;
  late final TextEditingController _addressController;
  late final TextEditingController _latController;
  late final TextEditingController _lngController;
  late final TextEditingController _guardianPhoneController;
  late final TextEditingController _noteController;

  bool _searchingLocation = false;
  String? _locationMessage;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _fullNameController = TextEditingController(text: existing?.fullName ?? '');
    _addressController = TextEditingController(text: existing?.addressText ?? '');
    _latController = TextEditingController(text: existing?.lat?.toString() ?? '');
    _lngController = TextEditingController(text: existing?.lng?.toString() ?? '');
    _guardianPhoneController = TextEditingController(text: existing?.guardianPhone ?? '');
    _noteController = TextEditingController(text: existing?.note ?? '');
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _addressController.dispose();
    _latController.dispose();
    _lngController.dispose();
    _guardianPhoneController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _findLocation() async {
    if (_addressController.text.trim().isEmpty) return;
    setState(() {
      _searchingLocation = true;
      _locationMessage = null;
    });
    try {
      final result = await GeocodingService.search(_addressController.text.trim());
      if (!mounted) return;
      if (result == null) {
        setState(() {
          _locationMessage = 'Konum bulunamadı, lat/lng\'yi manuel girebilirsin.';
        });
      } else {
        setState(() {
          _latController.text = result.lat.toString();
          _lngController.text = result.lng.toString();
          _locationMessage = 'Konum bulundu.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _locationMessage = 'Konum aranırken hata oluştu: $e';
      });
    } finally {
      if (mounted) setState(() => _searchingLocation = false);
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final student = Student(
      id: widget.existing?.id ?? '',
      companyId: widget.existing?.companyId ?? '',
      fullName: _fullNameController.text.trim(),
      addressText: _addressController.text.trim().isEmpty ? null : _addressController.text.trim(),
      lat: double.tryParse(_latController.text.trim()),
      lng: double.tryParse(_lngController.text.trim()),
      guardianPhone:
          _guardianPhoneController.text.trim().isEmpty ? null : _guardianPhoneController.text.trim(),
      note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
    );
    Navigator.of(context).pop(student);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Öğrenci Ekle' : 'Öğrenciyi Düzenle'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _fullNameController,
                  decoration: const InputDecoration(labelText: 'Ad Soyad *'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Zorunlu alan' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _addressController,
                  decoration: const InputDecoration(labelText: 'Adres'),
                  maxLines: 2,
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _searchingLocation ? null : _findLocation,
                    icon: _searchingLocation
                        ? const SizedBox(
                            height: 16,
                            width: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.location_searching),
                    label: const Text('Konumu Bul (Nominatim)'),
                  ),
                ),
                if (_locationMessage != null) ...[
                  const SizedBox(height: 4),
                  Text(_locationMessage!, style: Theme.of(context).textTheme.bodySmall),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _latController,
                        decoration: const InputDecoration(labelText: 'Lat (manuel de girilebilir)'),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _lngController,
                        decoration: const InputDecoration(labelText: 'Lng (manuel de girilebilir)'),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _guardianPhoneController,
                  decoration: const InputDecoration(labelText: 'Veli Telefonu'),
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _noteController,
                  decoration: const InputDecoration(labelText: 'Not'),
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('İptal')),
        FilledButton(onPressed: _save, child: const Text('Kaydet')),
      ],
    );
  }
}
