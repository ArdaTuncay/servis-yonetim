import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/admin_home_screen.dart';
import 'screens/driver_home_screen.dart';
import 'screens/login_screen.dart';
import 'state/auth_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: 'assets/app.env');

  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    publishableKey: dotenv.env['SUPABASE_ANON_KEY']!,
  );

  runApp(const ServisApp());
}

class ServisApp extends StatelessWidget {
  const ServisApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppAuthState(),
      child: MaterialApp(
        title: 'Servis Yönetim Sistemi',
        theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
        home: const _RootRouter(),
      ),
    );
  }
}

class _RootRouter extends StatelessWidget {
  const _RootRouter();

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AppAuthState>();

    return switch (authState.status) {
      AuthStatus.loading => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      AuthStatus.signedOut => const LoginScreen(),
      AuthStatus.signedIn => authState.profile == null
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : authState.profile!.isAdmin
              ? const AdminHomeScreen()
              : const DriverHomeScreen(),
    };
  }
}
