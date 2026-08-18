import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../providers/vendor_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../data/models/event_model.dart';
import '../../../data/models/user_model.dart';

class AssignWaitersScreen extends StatefulWidget {
  final EventModel event;

  const AssignWaitersScreen({super.key, required this.event});

  @override
  State<AssignWaitersScreen> createState() => _AssignWaitersScreenState();
}

class _AssignWaitersScreenState extends State<AssignWaitersScreen> {
  final TextEditingController phoneController = TextEditingController();

  UserModel? searchedWaiter;

  bool isSearching = false;

  @override
  void dispose() {
    phoneController.dispose();

    super.dispose();
  }

  Future<void> searchWaiter() async {
    final phone = phoneController.text.trim();

    if (phone.length != 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Enter valid 10 digit number")),
      );

      return;
    }

    setState(() {
      isSearching = true;
    });

    final waiter = await context.read<VendorProvider>().searchWaiterByPhone(
      phone,
    );

    if (!mounted) return;

    setState(() {
      searchedWaiter = waiter;

      isSearching = false;
    });

    if (waiter == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Waiter not found")));
    }
  }

  Future<void> sendRequest() async {
    if (searchedWaiter == null) {
      return;
    }

    final authProvider = context.read<AuthProvider>();

    final vendorId = authProvider.currentUser!.uid;

    debugPrint("===== ASSIGN WAITER =====");

    debugPrint("Event ID: ${widget.event.id}");

    debugPrint("Waiter ID: ${searchedWaiter!.uid}");

    bool success = await context.read<VendorProvider>().sendWaiterRequest(
      vendorId: vendorId,
      waiter: searchedWaiter!,
      eventId: widget.event.id!,
      eventData: widget.event,
    );
    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Waiter request sent"),
          backgroundColor: Colors.green,
        ),
      );

      setState(() {
        searchedWaiter = null;

        phoneController.clear();
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Request failed"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Assign Waiter")),

      body: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          children: [
            Text(
              widget.event.eventName,

              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 20),

            TextField(
              controller: phoneController,

              keyboardType: TextInputType.phone,

              maxLength: 10,

              decoration: InputDecoration(
                hintText: "Enter waiter mobile number",

                prefixIcon: const Icon(Icons.phone),

                suffixIcon: IconButton(
                  icon: const Icon(Icons.search),

                  onPressed: searchWaiter,
                ),

                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),

            const SizedBox(height: 20),

            if (isSearching) const CircularProgressIndicator(),

            if (searchedWaiter != null)
              Card(
                elevation: 3,

                child: ListTile(
                  leading: CircleAvatar(
                    child: Text(
                      searchedWaiter!.name.isNotEmpty
                          ? searchedWaiter!.name[0]
                          : "W",
                    ),
                  ),

                  title: Text(searchedWaiter!.name),

                  subtitle: Text(searchedWaiter!.phone),

                  trailing: ElevatedButton(
                    onPressed: sendRequest,

                    child: const Text("ADD"),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
