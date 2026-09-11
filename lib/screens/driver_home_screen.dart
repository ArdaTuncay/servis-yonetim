import 'package:flutter/material.dart';

import 'driver/driver_routes_tab.dart';
import '../widgets/logout_button.dart';

class DriverHomeScreen extends StatelessWidget {
  const DriverHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rotalarım'),
        actions: const [LogoutButton()],
      ),
      body: const DriverRoutesTab(),
    );
  }
}
