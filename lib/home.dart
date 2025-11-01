import 'package:flutter/material.dart';
import 'package:nibbler_userapp/nibblies/diary/features/today.dart';
import 'package:nibbler_userapp/nibblies/todo/sceens/todo_list_screen.dart';

class HomePage extends StatelessWidget {
  const HomePage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: 16.0,
          crossAxisSpacing: 16.0,
          children: [
            DashboardButton(
              icon: Icons.calendar_today,
              label: 'Today',
              color: Colors.blue,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const TodayScreen()),
                );
              },
            ),
            DashboardButton(
              icon: Icons.analytics,
              label: 'Analytics',
              color: Colors.green,
              onTap: () {
                // Add analytics functionality here
                 Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const TodoListScreen()),
                );
              },
            ),
            DashboardButton(
              icon: Icons.settings,
              label: 'Settings',
              color: Colors.orange,
              onTap: () {
                // Add settings functionality here
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Settings pressed')),
                );
              },
            ),
            DashboardButton(
              icon: Icons.person,
              label: 'Profile',
              color: Colors.purple,
              onTap: () {
                // Add profile functionality here
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Profile pressed')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class DashboardButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const DashboardButton({
    Key? key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 48,
                color: Colors.white,
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
