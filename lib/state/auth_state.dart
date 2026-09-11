import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_user_profile.dart';

enum AuthStatus { loading, signedOut, signedIn }

class AppAuthState extends ChangeNotifier {
  final SupabaseClient _client = Supabase.instance.client;

  AuthStatus status = AuthStatus.loading;
  AppUserProfile? profile;
  String? errorMessage;

  AppAuthState() {
    _client.auth.onAuthStateChange.listen((data) {
      _onAuthChange(data.session);
    });
  }

  Future<void> _onAuthChange(Session? session) async {
    if (session == null) {
      status = AuthStatus.signedOut;
      profile = null;
      notifyListeners();
      return;
    }

    try {
      await _loadProfile(session.user.id);
      status = AuthStatus.signedIn;
    } catch (e) {
      errorMessage = 'Kullanıcı profili yüklenemedi: $e';
      status = AuthStatus.signedOut;
    }
    notifyListeners();
  }

  Future<void> _loadProfile(String authUserId) async {
    final row = await _client
        .from('app_users')
        .select()
        .eq('auth_user_id', authUserId)
        .single();
    profile = AppUserProfile.fromMap(row);
  }

  Future<String?> signIn(String email, String password) async {
    errorMessage = null;
    try {
      await _client.auth.signInWithPassword(email: email, password: password);
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return 'Beklenmeyen hata: $e';
    }
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
  }
}
