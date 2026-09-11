import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/auth_state.dart';

class LogoutButton extends StatelessWidget {
  const LogoutButton({super.key});

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: () => context.read<AppAuthState>().signOut(),
      icon: const Icon(Icons.logout, color: Colors.white),
      label: const Text('Çıkış Yap', style: TextStyle(color: Colors.white)),
    );
  }
}
