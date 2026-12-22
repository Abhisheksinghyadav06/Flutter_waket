import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waket/data/models/event_model.dart';
import 'package:waket/data/models/vendor_waiter_model.dart';
import 'package:waket/providers/vendor_provider.dart';
import 'package:url_launcher/url_launcher.dart';

class Staff {
  final String id, name, phone, exp, status;
  bool isSelected;
  Staff(
    this.id,
    this.name,
    this.phone,
    this.exp,
    this.status, {
    this.isSelected = false,
  });
}

class StaffManagementScreen extends StatefulWidget {
  final int initialTab;
  final EventModel event;

  const StaffManagementScreen({
    super.key,
    this.initialTab = 0,
    required this.event,
  });

  @override
  State<StaffManagementScreen> createState() => _StaffManagementScreenState();
}

class _StaffManagementScreenState extends State<StaffManagementScreen> {
  Staff? _foundWaiter;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  // Persistent map to track selection states across stream re-builds
  final Map<String, bool> _selectedStaffIds = {};

  @override
  void initState() {
    super.initState();
  }

  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    try {
      if (await canLaunchUrl(launchUri)) {
        await launchUrl(launchUri);
      } else {
        debugPrint('Could not launch $phoneNumber');
      }
    } catch (e) {
      debugPrint('Error launching phone dialer: $e');
    }
  }

  Future<void> _searchAndAddWaiter() async {
    String rawInput = _phoneController.text.trim();

    if (rawInput.length != 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Enter a valid 10 digit mobile number"),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    String phoneWithCode = "+91$rawInput";

    try {
      final querySnapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('phone', whereIn: [phoneWithCode, rawInput])
          .where('role', isEqualTo: 'waiter')
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        final doc = querySnapshot.docs.first;
        final data = doc.data();

        setState(() {
          _foundWaiter = Staff(
            doc.id,
            data["name"] ?? data["fullName"] ?? data["username"] ?? "Waiter",
            data["phone"] ?? phoneWithCode,
            (data["experience"] ?? "0 Years").toString(),
            "PRESENT",
          );
        });
      } else {
        setState(() {
          _foundWaiter = null;
        });

        if (!mounted) return;
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text("Not Found"),
            content: const Text("No waiter found with this mobile number."),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  "OK",
                  style: TextStyle(color: Color(0xFF003EC7)),
                ),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Search Error: $e"),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _sendInvitation() async {
    if (_foundWaiter == null) return;

    try {
      final vendor = FirebaseAuth.instance.currentUser;
      if (vendor == null) return;

      final vendorDoc = await FirebaseFirestore.instance
          .collection("users")
          .doc(vendor.uid)
          .get();

      final vendorData = vendorDoc.data() ?? {};
      final vendorName =
          vendorData["name"] ?? vendorData["fullName"] ?? "Vendor";

      DocumentReference requestRef = await FirebaseFirestore.instance
          .collection("requests")
          .add({
            "vendorId": vendor.uid,
            "vendorName": vendorName,
            "waiterId": _foundWaiter!.id,
            "waiterName": _foundWaiter!.name,
            "waiterPhone": _foundWaiter!.phone,
            "title": "Team Request",
            "message": "$vendorName wants to add you to their team.",
            "type": "team_request",
            "status": "pending",
            "createdAt": FieldValue.serverTimestamp(),
            "timestamp": FieldValue.serverTimestamp(),
          });

      await FirebaseFirestore.instance.collection("waiter_notifications").add({
        "waiterId": _foundWaiter!.id,
        "vendorId": vendor.uid,
        "vendorName": vendorName,
        "requestId": requestRef.id,
        "waiterName": _foundWaiter!.name,
        "phone": _foundWaiter!.phone,
        "title": "Team Request",
        "message": "$vendorName wants to add you to their team",
        "type": "team_request",
        "status": "pending",
        "createdAt": FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Request sent successfully!"),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );

      setState(() {
        _foundWaiter = null;
        _phoneController.clear();
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Failed: $e"),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _assignSelectedWaiters(List<Staff> teamList) async {
    final vendor = FirebaseAuth.instance.currentUser;
    if (vendor == null) return;

    final selectedWaiters = teamList
        .where((e) => _selectedStaffIds[e.id] == true)
        .toList();

    final waiters = selectedWaiters.map((staff) {
      return VendorWaiterModel(
        id: "",
        vendorId: vendor.uid,
        waiterId: staff.id,
        waiterName: staff.name,
        phone: staff.phone,
        experience: 0,
        joinedAt: DateTime.now(),
        status: '',
      );
    }).toList();

    if (selectedWaiters.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please select at least one waiter."),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final success = await Provider.of<VendorProvider>(
      context,
      listen: false,
    ).assignMultipleWaiters(widget.event, vendor.uid, waiters);

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Waiters assigned successfully."),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Failed to assign waiters."),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTab,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F6F9),
        appBar: _buildAppBar(),
        body: Column(
          children: [
            Container(
              color: Colors.white,
              child: const TabBar(
                labelColor: Color(0xFF003EC7),
                unselectedLabelColor: Color(0xFF737688),
                indicatorColor: Color(0xFF003EC7),
                indicatorWeight: 3,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
                tabs: [
                  Tab(text: "My Team"),
                  Tab(text: "Registered Waiters"),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [_buildMyTeamView(), _buildRegisteredView()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMyTeamView() {
    final vendorId = FirebaseAuth.instance.currentUser?.uid;

    if (vendorId == null) {
      return const Center(child: Text("Please log in"));
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('vendor_waiters')
          .where('vendorId', isEqualTo: vendorId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(
            child: Text(
              "No team members added yet.",
              style: TextStyle(
                color: Color(0xFF737688),
                fontWeight: FontWeight.w500,
              ),
            ),
          );
        }

        final teamList = snapshot.data!.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final id = data["waiterId"] ?? doc.id;
          return Staff(
            id,
            data["waiterName"] ?? "Unknown",
            data["phone"] ?? "",
            data["experience"] ?? "0 Years",
            data["status"] ?? "active",
            isSelected: _selectedStaffIds[id] ?? false,
          );
        }).toList();

        final filteredTeam = teamList.where((staff) {
          if (_searchController.text.isNotEmpty) {
            return staff.name.toLowerCase().contains(
              _searchController.text.toLowerCase(),
            );
          }
          return true;
        }).toList();

        final selected = filteredTeam
            .where((s) => _selectedStaffIds[s.id] == true)
            .toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() {}),
                decoration: InputDecoration(
                  prefixIcon: const Icon(
                    Icons.search,
                    color: Color(0xFF003EC7),
                  ),
                  hintText: "Search team members...",
                  hintStyle: const TextStyle(
                    color: Color(0xFF737688),
                    fontSize: 14,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: 0,
                    horizontal: 16,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: Colors.grey.shade200),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: Colors.grey.shade200),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: Color(0xFF003EC7),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: filteredTeam.isEmpty
                  ? const Center(
                      child: Text(
                        "No matching team members found.",
                        style: TextStyle(color: Color(0xFF737688)),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      itemCount: filteredTeam.length,
                      itemBuilder: (context, index) {
                        return _buildStaffCard(filteredTeam[index]);
                      },
                    ),
            ),
            if (selected.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 15,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF003EC7).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.group_rounded,
                              color: Color(0xFF003EC7),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "${selected.length} Waiter${selected.length > 1 ? 's' : ''} Selected",
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: Color(0xFF1F2024),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  selected.map((s) => s.name).join(", "),
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF737688),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () =>
                                  setState(() => _selectedStaffIds.clear()),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: Colors.grey.shade300),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text(
                                "CANCEL",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF737688),
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              onPressed: () =>
                                  _assignSelectedWaiters(filteredTeam),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF003EC7),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Text(
                                "ASSIGN TO ${widget.event.eventName.toUpperCase()}",
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildRegisteredView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Find New Waiters",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1F2024),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  "Search registered professionals by mobile number",
                  style: TextStyle(fontSize: 12, color: Color(0xFF737688)),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    hintText: "Enter 10 digit mobile number",
                    hintStyle: const TextStyle(
                      color: Color(0xFF737688),
                      fontSize: 14,
                    ),
                    prefixIcon: const Icon(
                      Icons.phone_android,
                      color: Color(0xFF003EC7),
                      size: 20,
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF9F9FC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade200),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade200),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: Color(0xFF003EC7),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _searchAndAddWaiter,
                    icon: const Icon(Icons.search, size: 18),
                    label: const Text(
                      "SEARCH WAITER",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF003EC7),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_foundWaiter != null) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: const Color(0xFF003EC7).withOpacity(0.3),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF003EC7).withOpacity(0.06),
                    blurRadius: 15,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: const Color(0xFF003EC7).withOpacity(0.1),
                    child: const Icon(Icons.person, color: Color(0xFF003EC7)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _foundWaiter!.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: Color(0xFF1F2024),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _foundWaiter!.phone,
                          style: const TextStyle(
                            color: Color(0xFF737688),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: _sendInvitation,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF003EC7),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      "INVITE",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 60),
          if (_foundWaiter == null) ...[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.5),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.group_add_rounded,
                size: 48,
                color: Color(0xFF737688),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              "Expand Your Network",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Color(0xFF1F2024),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              "Enter a registered mobile number above to search and invite professional staff to join your team.",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF737688),
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStaffCard(Staff staff) {
    bool isSelected = _selectedStaffIds[staff.id] ?? false;

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(staff.id)
          .snapshots(),
      builder: (context, snapshot) {
        String name = staff.name;
        String phone = staff.phone;
        String exp = staff.exp;
        String location = "";
        String photoUrl = "";

        if (snapshot.hasData && snapshot.data!.exists) {
          final userData = snapshot.data!.data() as Map<String, dynamic>;

          String fetchedName =
              userData["name"] ??
              userData["fullName"] ??
              userData["username"] ??
              "";
          if (fetchedName.isNotEmpty) {
            name = fetchedName;
          }

          phone = userData["phone"] ?? userData["phoneNumber"] ?? staff.phone;
          exp = (userData["experience"] ?? staff.exp).toString();
          location = userData["location"] ?? userData["city"] ?? "";
          photoUrl = userData["profileImageUrl"] ?? userData["photoUrl"] ?? "";
        }

        bool isActive =
            staff.status.toLowerCase() == "present" ||
            staff.status.toLowerCase() == "active";

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                setState(() {
                  _selectedStaffIds[staff.id] = !isSelected;
                });
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    SizedBox(
                      height: 24,
                      width: 24,
                      child: Checkbox(
                        value: isSelected,
                        activeColor: const Color(0xFF003EC7),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                        onChanged: (value) {
                          setState(() {
                            _selectedStaffIds[staff.id] = value ?? false;
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 14),
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: Colors.grey.shade100,
                      backgroundImage: photoUrl.isNotEmpty
                          ? NetworkImage(photoUrl)
                          : null,
                      child: photoUrl.isEmpty
                          ? const Icon(Icons.person, color: Color(0xFF003EC7))
                          : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Color(0xFF1F2024),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          InkWell(
                            onTap: () => _makePhoneCall(phone),
                            borderRadius: BorderRadius.circular(4),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 2.0,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.phone_outlined,
                                    size: 13,
                                    color: Color(0xFF003EC7),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    phone,
                                    style: const TextStyle(
                                      color: Color(0xFF003EC7),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      decoration: TextDecoration.underline,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(
                                Icons.work_outline_rounded,
                                size: 13,
                                color: Color(0xFF003EC7),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                "$exp Experience",
                                style: const TextStyle(
                                  color: Color(0xFF003EC7),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          if (location.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 13,
                                  color: Color(0xFF737688),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    location,
                                    style: const TextStyle(
                                      color: Color(0xFF737688),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isActive
                            ? const Color(0xFF10B981).withOpacity(0.1)
                            : Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        staff.status.toUpperCase(),
                        style: TextStyle(
                          color: isActive
                              ? const Color(0xFF10B981)
                              : Colors.orange.shade800,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      title: const Text(
        "Staff Management",
        style: TextStyle(
          color: Color(0xFF003EC7),
          fontWeight: FontWeight.bold,
          fontSize: 18,
        ),
      ),
      iconTheme: const IconThemeData(color: Color(0xFF1F2024)),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(color: const Color(0xFFE2E2E5), height: 1),
      ),
      actions: [
        IconButton(
          onPressed: () {},
          icon: const Icon(
            Icons.notifications_none_rounded,
            color: Color(0xFF1F2024),
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(right: 16, left: 4),
          child: CircleAvatar(
            radius: 16,
            backgroundImage: NetworkImage('https://i.pravatar.cc/150?img=11'),
          ),
        ),
      ],
    );
  }
}
