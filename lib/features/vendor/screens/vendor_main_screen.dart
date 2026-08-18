import 'package:flutter/material.dart';
import 'package:waket/data/models/event_model.dart';
import 'package:waket/features/vendor/screens/staff_management_screen.dart';
import 'package:waket/features/vendor/screens/vendor_account_tab.dart';
import 'package:waket/features/vendor/screens/vendor_events_screen.dart';

import 'vendor_dashboard.dart';

class VendorMainScreen extends StatefulWidget {
  const VendorMainScreen({super.key});

  @override
  State<VendorMainScreen> createState() => _VendorMainScreenState();
}

class _VendorMainScreenState extends State<VendorMainScreen> {
  int _currentIndex = 0;

  // The 4 screens that the bottom navigation will switch between
  final List<Widget> _tabs = [
    const VendorDashboard(),
    const VendorEventsScreen(),
    StaffManagementScreen(
      event: EventModel(
        id: '',
        eventName: '',
        eventDate: DateTime.now(),
        location: '',
        waiterRequired: 0,
        waiterRate: 0,
        assignedCount: 0,
        status: '',
        vendorId: '',
        createdAt: null,
        category: '',
        startTime: '',
        endTime: '',
        estimatedBudget: 0,
      ),
    ),
    const VendorAccountTab(), // <--- Correctly maps to your updated account/billing tab
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack preserves the state of your dashboard when switching tabs
      body: IndexedStack(index: _currentIndex, children: _tabs),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: const Color(0xFF003EC7),
        unselectedItemColor: const Color(0xFF737688),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_outlined),
            activeIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.event_available_outlined),
            activeIcon: Icon(Icons.event_available),
            label: 'Events',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.group_outlined),
            activeIcon: Icon(Icons.group),
            label: 'Staff',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.payments_outlined),
            activeIcon: Icon(Icons.payments),
            label: 'Account',
          ),
        ],
      ),
    );
  }
}
