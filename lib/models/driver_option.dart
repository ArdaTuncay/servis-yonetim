class DriverOption {
  final String id;
  final String fullName;

  DriverOption({required this.id, required this.fullName});

  factory DriverOption.fromMap(Map<String, dynamic> map) {
    return DriverOption(
      id: map['id'] as String,
      fullName: map['full_name'] as String,
    );
  }
}
