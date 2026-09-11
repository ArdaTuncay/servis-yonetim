class Student {
  final String id;
  final String companyId;
  final String fullName;
  final String? addressText;
  final double? lat;
  final double? lng;
  final String? guardianPhone;
  final String? note;

  Student({
    required this.id,
    required this.companyId,
    required this.fullName,
    this.addressText,
    this.lat,
    this.lng,
    this.guardianPhone,
    this.note,
  });

  factory Student.fromMap(Map<String, dynamic> map) {
    return Student(
      id: map['id'] as String,
      companyId: map['company_id'] as String,
      fullName: map['full_name'] as String,
      addressText: map['address_text'] as String?,
      lat: (map['lat'] as num?)?.toDouble(),
      lng: (map['lng'] as num?)?.toDouble(),
      guardianPhone: map['guardian_phone'] as String?,
      note: map['note'] as String?,
    );
  }

  Map<String, dynamic> toUpsertMap({required String companyId}) {
    return {
      'company_id': companyId,
      'full_name': fullName,
      'address_text': addressText,
      'lat': lat,
      'lng': lng,
      'guardian_phone': guardianPhone,
      'note': note,
    };
  }
}
