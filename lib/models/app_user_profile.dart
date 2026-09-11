class AppUserProfile {
  final String id;
  final String companyId;
  final String role;
  final String fullName;

  AppUserProfile({
    required this.id,
    required this.companyId,
    required this.role,
    required this.fullName,
  });

  factory AppUserProfile.fromMap(Map<String, dynamic> map) {
    return AppUserProfile(
      id: map['id'] as String,
      companyId: map['company_id'] as String,
      role: map['role'] as String,
      fullName: map['full_name'] as String,
    );
  }

  bool get isAdmin => role == 'admin';
  bool get isDriver => role == 'driver';
}
