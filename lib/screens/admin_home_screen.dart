import 'package:flutter/material.dart';

import 'admin/reports_tab.dart';
import 'admin/routes_tab.dart';
import 'admin/students_tab.dart';
import '../widgets/logout_button.dart';

class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Yönetim Paneli'),
          actions: const [LogoutButton()],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Öğrenciler', icon: Icon(Icons.groups)),
              Tab(text: 'Rotalar', icon: Icon(Icons.alt_route)),
              Tab(text: 'Raporlar', icon: Icon(Icons.bar_chart)),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            StudentsTab(),
            RoutesTab(),
            ReportsTab(),
          ],
        ),
      ),
    );
  }
}
