import 'package:flutter_test/flutter_test.dart';
import 'package:servis_app/models/app_user_profile.dart';

void main() {
  test('AppUserProfile.fromMap parses role correctly', () {
    final profile = AppUserProfile.fromMap({
      'id': 'u1',
      'company_id': 'c1',
      'role': 'admin',
      'full_name': 'Test Admin',
    });

    expect(profile.isAdmin, isTrue);
    expect(profile.isDriver, isFalse);
    expect(profile.fullName, 'Test Admin');
  });
}
