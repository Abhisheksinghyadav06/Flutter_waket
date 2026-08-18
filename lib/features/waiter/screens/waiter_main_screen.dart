import 'package:flutter/material.dart';
import 'package:waket/features/waiter/screens/waiter_dashboard.dart';
import 'package:waket/features/waiter/screens/waiter_events_screen.dart';
import 'package:waket/features/waiter/screens/waiter_profile_tab.dart';
import 'package:waket/features/waiter/screens/waiter_account_tab.dart';

class WaiterMainScreen extends StatefulWidget {
  const WaiterMainScreen({super.key});

  @override
  State<WaiterMainScreen> createState() => _WaiterMainScreenState();
}

class _WaiterMainScreenState extends State<WaiterMainScreen> {
  int _currentIndex = 0;

  // Exactly 4 screens to match the 4 BottomNavigationBar items
  final List<Widget> _screen = [
    const WaiterDashboard(), // Loads your real Firebase-connected dashboard
    const WaiterEventsScreen(assignmentId: null, eventData: {}, eventId: null),
    const WaiterAccountTab(),
    const WaiterProfileTab(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9FC),

      body: IndexedStack(index: _currentIndex, children: _screen),

      // THE 4 BOTTOM ICONS ARE BUILT HERE
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: Colors.grey.shade300)),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: const Color(0xFF003EC7),
          unselectedItemColor: const Color(0xFF737688),
          selectedLabelStyle: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
          items: const [
            BottomNavigationBarItem(
              icon: Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Icon(Icons.dashboard_outlined),
              ),
              activeIcon: Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Icon(Icons.dashboard),
              ),
              label: 'Dashboard',
            ),
            BottomNavigationBarItem(
              icon: Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Icon(Icons.calendar_today_outlined),
              ),
              activeIcon: Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Icon(Icons.calendar_today),
              ),
              label: 'Events',
            ),
            BottomNavigationBarItem(
              icon: Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Icon(Icons.payments_outlined),
              ),
              activeIcon: Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Icon(Icons.payments),
              ),
              label: 'Account',
            ),
            BottomNavigationBarItem(
              icon: Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Icon(Icons.person_outline),
              ),
              activeIcon: Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Icon(Icons.person),
              ),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
