const Map<int, String> dayOfWeekLabels = {
  1: 'Pazartesi',
  2: 'Salı',
  3: 'Çarşamba',
  4: 'Perşembe',
  5: 'Cuma',
};

class RouteModel {
  final String id;
  final String companyId;
  final String name;
  final int dayOfWeek;
  final String? driverId;
  final String? driverName;

  RouteModel({
    required this.id,
    required this.companyId,
    required this.name,
    required this.dayOfWeek,
    this.driverId,
    this.driverName,
  });

  factory RouteModel.fromMap(Map<String, dynamic> map) {
    final driver = map['driver'] as Map<String, dynamic>?;
    return RouteModel(
      id: map['id'] as String,
      companyId: map['company_id'] as String,
      name: map['name'] as String,
      dayOfWeek: map['day_of_week'] as int,
      driverId: map['driver_id'] as String?,
      driverName: driver?['full_name'] as String?,
    );
  }

  String get dayLabel => dayOfWeekLabels[dayOfWeek] ?? 'Bilinmiyor';
}
