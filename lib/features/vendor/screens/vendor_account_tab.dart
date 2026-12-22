import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import 'waiter_transaction_history_screen.dart';

class VendorAccountTab extends StatefulWidget {
  const VendorAccountTab({super.key});

  @override
  State<VendorAccountTab> createState() => _VendorAccountTabState();
}

class _VendorAccountTabState extends State<VendorAccountTab> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String _selectedFilter = "All";

  // Track selected waiter for the top dashboard statistics
  String? _selectedDashboardWaiterId;

  // Track selected waiter for the ledger section
  String? _selectedLedgerWaiterId;
  String? _selectedLedgerWaiterName;

  // Dialog to Add Money to Vendor Balance / Deposit Pool
  void _showAddMoneyDialog(BuildContext context, String vendorId) {
    final TextEditingController amountController = TextEditingController();
    final TextEditingController noteController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          "Add Funds / Deposit",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: "Amount (₹)",
                prefixIcon: Icon(Icons.currency_rupee),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              decoration: const InputDecoration(
                labelText: "Note / Reference (Optional)",
                prefixIcon: Icon(Icons.note),
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel", style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () async {
              final double amount =
                  double.tryParse(amountController.text.trim()) ?? 0.0;
              if (amount <= 0) return;

              await _firestore.collection('vendor_transactions').add({
                'vendorId': vendorId,
                'amount': amount,
                'type': 'credit',
                'mode': 'manual_deposit',
                'title': 'Funds Added',
                'subtitle': noteController.text.trim().isEmpty
                    ? 'Deposit'
                    : noteController.text.trim(),
                'timestamp': FieldValue.serverTimestamp(),
              });

              if (!context.mounted) return;
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text("Successfully added funds!"),
                  backgroundColor: Colors.green,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text("Add", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Dialog to Pay a Team Member (Updated to dispatch notification to waiter)
  void _showPayWaiterDialog(BuildContext context, String vendorId) {
    String? selectedWaiterId;
    String? selectedWaiterName;
    final TextEditingController amountController = TextEditingController();
    final TextEditingController noteController = TextEditingController();
    String paymentMode = "Cash";

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text(
            "Pay Team Member",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Select Waiter from Team:",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 6),
                  StreamBuilder<QuerySnapshot>(
                    stream: _firestore
                        .collection('vendor_waiters')
                        .where('vendorId', isEqualTo: vendorId)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) {
                        return const LinearProgressIndicator();
                      }
                      final waiters = snapshot.data!.docs;
                      if (waiters.isEmpty) {
                        return const Text(
                          "No waiters found in your team list.",
                          style: TextStyle(color: Colors.red, fontSize: 12),
                        );
                      }

                      return DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: selectedWaiterId,
                        hint: const Text(
                          "Choose Waiter",
                          style: TextStyle(color: Colors.black87),
                        ),
                        items: waiters.map((doc) {
                          final data = doc.data() as Map<String, dynamic>;
                          final wId = data['waiterId'] ?? doc.id;
                          final wName =
                              data['name'] ?? data['waiterName'] ?? 'Waiter';
                          return DropdownMenuItem<String>(
                            value: wId,
                            child: Text(
                              wName,
                              style: const TextStyle(color: Colors.black87),
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          setDialogState(() {
                            selectedWaiterId = val;
                            final match = waiters.firstWhere(
                              (d) =>
                                  (d.data() as Map)['waiterId'] == val ||
                                  d.id == val,
                            );
                            selectedWaiterName =
                                (match.data() as Map)['name'] ??
                                (match.data() as Map)['waiterName'] ??
                                'Waiter';
                          });
                        },
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: amountController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: "Amount (₹)",
                      prefixIcon: Icon(Icons.currency_rupee),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: paymentMode,
                    items: const [
                      DropdownMenuItem(
                        value: "Cash",
                        child: Text(
                          "Cash Payment",
                          style: TextStyle(color: Colors.black87),
                        ),
                      ),
                      DropdownMenuItem(
                        value: "Online / UPI",
                        child: Text(
                          "Online / UPI Payment",
                          style: TextStyle(color: Colors.black87),
                        ),
                      ),
                    ],
                    onChanged: (val) {
                      setDialogState(() {
                        paymentMode = val!;
                      });
                    },
                    decoration: const InputDecoration(
                      labelText: "Payment Mode",
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: noteController,
                    decoration: const InputDecoration(
                      labelText: "Event / Reference Note",
                      hintText: "E.g., Wedding shift payout",
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel", style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () async {
                if (selectedWaiterId == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Please select a waiter")),
                  );
                  return;
                }
                final double amount =
                    double.tryParse(amountController.text.trim()) ?? 0.0;
                if (amount <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Please enter a valid amount"),
                    ),
                  );
                  return;
                }

                try {
                  // Get Vendor Name for message
                  final vendorDoc = await _firestore
                      .collection('users')
                      .doc(vendorId)
                      .get();
                  final vendorName = vendorDoc.exists
                      ? (vendorDoc.data()?['name'] ??
                            vendorDoc.data()?['companyName'] ??
                            'Vendor')
                      : 'Vendor';

                  // 1. Create the pending debit transaction for the vendor
                  DocumentReference txRef = await _firestore
                      .collection('vendor_transactions')
                      .add({
                        'vendorId': vendorId,
                        'waiterId': selectedWaiterId,
                        'waiterName': selectedWaiterName,
                        'amount': amount,
                        'type': 'debit',
                        'paymentStatus': 'pending_confirmation',
                        'mode': paymentMode.toLowerCase(),
                        'title':
                            'Payment to $selectedWaiterName ($paymentMode)',
                        'subtitle': noteController.text.trim().isEmpty
                            ? 'Payroll Payout'
                            : noteController.text.trim(),
                        'timestamp': FieldValue.serverTimestamp(),
                      });

                  // 2. Push notification directly to waiter_notifications feed so waiter screen listens & shows it
                  await _firestore.collection('waiter_notifications').add({
                    'waiterId': selectedWaiterId,
                    'vendorId': vendorId,
                    'vendorName': vendorName,
                    'transactionId': txRef.id,
                    'title': 'Payment Confirmation Required',
                    'message':
                        '$vendorName sent you ₹$amount via $paymentMode. Please confirm receipt.',
                    'amount': amount,
                    'type': 'payment_confirmation',
                    'status': 'pending',
                    'createdAt': FieldValue.serverTimestamp(),
                  });

                  if (!context.mounted) return;
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        "Payout sent! Notification dispatched to waiter.",
                      ),
                      backgroundColor: Colors.orange,
                    ),
                  );
                } catch (e) {
                  debugPrint("Payout Error: $e");
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text("Failed to send payout: $e"),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                "Send Payout",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: Text("Please log in")));
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9FC),
      appBar: AppBar(
        title: const Text(
          'Payroll & Billing',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: const Color(0xFFE2E2E5), height: 1),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore
            .collection('event_assignments')
            .where('vendorId', isEqualTo: user.uid)
            .snapshots(),
        builder: (context, assignmentSnapshot) {
          return StreamBuilder<QuerySnapshot>(
            stream: _firestore
                .collection('vendor_transactions')
                .where('vendorId', isEqualTo: user.uid)
                .orderBy('timestamp', descending: true)
                .snapshots(),
            builder: (context, txSnapshot) {
              if (assignmentSnapshot.connectionState ==
                      ConnectionState.waiting ||
                  txSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              double totalPool = 0.0;
              double totalBilling = 0.0;
              double paidAmount = 0.0;
              int totalCompletedDuties = 0;

              // 1. Process Pool (Credits) from vendor transactions
              if (txSnapshot.hasData) {
                for (var doc in txSnapshot.data!.docs) {
                  final data = doc.data() as Map<String, dynamic>;
                  double amount = ((data['amount'] ?? 0) as num).toDouble();
                  if ((data['type'] ?? 'credit') == 'credit') {
                    totalPool += amount;
                  }
                }
              }

              // 2. Process Duties & Billing based on selected waiter filter
              if (assignmentSnapshot.hasData) {
                for (var doc in assignmentSnapshot.data!.docs) {
                  final data = doc.data() as Map<String, dynamic>;
                  final status = (data['status'] ?? '')
                      .toString()
                      .toLowerCase();
                  final attendance = (data['attendanceStatus'] ?? '')
                      .toString()
                      .toLowerCase();
                  final wId = data['waiterId'];

                  // If a specific waiter is chosen, filter calculations for them
                  if (_selectedDashboardWaiterId != null &&
                      wId != _selectedDashboardWaiterId) {
                    continue;
                  }

                  if (status == 'completed' || attendance == 'present') {
                    double rate =
                        ((data['waiterRate'] ?? data['rate'] ?? 0) as num)
                            .toDouble();
                    totalBilling += rate;
                    totalCompletedDuties++;
                  }
                }
              }

              // 3. Process Paid amount from debits matching the selected waiter
              if (txSnapshot.hasData) {
                for (var doc in txSnapshot.data!.docs) {
                  final data = doc.data() as Map<String, dynamic>;
                  double amount = ((data['amount'] ?? 0) as num).toDouble();
                  String type = data['type'] ?? 'credit';
                  String paymentStatus = (data['paymentStatus'] ?? 'pending')
                      .toString()
                      .toLowerCase();
                  String wId = data['waiterId'] ?? '';

                  if (type == 'debit' && paymentStatus == 'paid') {
                    if (_selectedDashboardWaiterId == null ||
                        wId == _selectedDashboardWaiterId) {
                      paidAmount += amount;
                    }
                  }
                }
              }

              double pendingAmount = totalBilling - paidAmount;
              if (pendingAmount < 0) pendingAmount = 0.0;

              final transactions = txSnapshot.hasData
                  ? txSnapshot.data!.docs
                  : [];
              final filteredTransactions = transactions.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final type = data['type'] ?? 'credit';
                if (_selectedFilter == "All") return true;
                if (_selectedFilter == "Paid") {
                  return type == 'debit' &&
                      (data['paymentStatus'] ?? '').toLowerCase() == 'paid';
                }
                if (_selectedFilter == "Pending") {
                  return type == 'debit' &&
                      (data['paymentStatus'] ?? '').toLowerCase() != 'paid';
                }
                return true;
              }).toList();

              return RefreshIndicator(
                onRefresh: () async {},
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ==========================
                      // FINANCIAL DASHBOARD CARD WITH WAITER SELECTOR
                      // ==========================
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E2E5)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.02),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.payments_outlined,
                              size: 48,
                              color: AppColors.primary,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Team Payroll Dashboard',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Waiter Selector Dropdown for Stats
                            StreamBuilder<QuerySnapshot>(
                              stream: _firestore
                                  .collection('vendor_waiters')
                                  .where('vendorId', isEqualTo: user.uid)
                                  .snapshots(),
                              builder: (context, teamSnap) {
                                final teamWaiters = teamSnap.hasData
                                    ? teamSnap.data!.docs
                                    : [];
                                return DropdownButtonFormField<String?>(
                                  isExpanded: true,
                                  initialValue: _selectedDashboardWaiterId,
                                  hint: const Text(
                                    "All Team Members Combined",
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  items: [
                                    const DropdownMenuItem<String?>(
                                      value: null,
                                      child: Text(
                                        "All Team Members Combined",
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    ...teamWaiters.map((doc) {
                                      final data =
                                          doc.data() as Map<String, dynamic>;
                                      final wId = data['waiterId'] ?? doc.id;
                                      final wName =
                                          data['name'] ??
                                          data['waiterName'] ??
                                          'Waiter';
                                      return DropdownMenuItem<String?>(
                                        value: wId,
                                        child: Text(
                                          wName,
                                          style: const TextStyle(fontSize: 13),
                                        ),
                                      );
                                    }),
                                  ],
                                  onChanged: (val) {
                                    setState(() {
                                      _selectedDashboardWaiterId = val;
                                    });
                                  },
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor: const Color(0xFFF9F9FC),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: BorderSide.none,
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: BorderSide(
                                        color: Colors.grey.shade200,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Total Pool: ₹${NumberFormat('#,##0.00').format(totalPool)} | Completed Duties: $totalCompletedDuties',
                              style: const TextStyle(
                                color: AppColors.textVariant,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Live Dynamic Stats Row
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _buildMiniStat(
                                  'TOTAL BILLING',
                                  '₹${NumberFormat('#,##0').format(totalBilling)}',
                                ),
                                _buildMiniStat(
                                  'PAID',
                                  '₹${NumberFormat('#,##0').format(paidAmount)}',
                                ),
                                _buildMiniStat(
                                  'PENDING',
                                  '₹${NumberFormat('#,##0').format(pendingAmount)}',
                                  isAlert: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () =>
                                        _showAddMoneyDialog(context, user.uid),
                                    icon: const Icon(Icons.add, size: 16),
                                    label: const Text("Add Funds"),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () =>
                                        _showPayWaiterDialog(context, user.uid),
                                    icon: const Icon(Icons.payment, size: 16),
                                    label: const Text("Pay Waiter"),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.green,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // ==========================
                      // VIEW INDIVIDUAL WAITER LEDGER SECTION
                      // ==========================
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "View Team Member Ledger",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 10),
                            StreamBuilder<QuerySnapshot>(
                              stream: _firestore
                                  .collection('vendor_waiters')
                                  .where('vendorId', isEqualTo: user.uid)
                                  .snapshots(),
                              builder: (context, teamSnapshot) {
                                if (!teamSnapshot.hasData) {
                                  return const LinearProgressIndicator();
                                }
                                final waiters = teamSnapshot.data!.docs;
                                if (waiters.isEmpty) {
                                  return const Text(
                                    "No team members found.",
                                    style: TextStyle(
                                      color: Colors.grey,
                                      fontSize: 12,
                                    ),
                                  );
                                }

                                // Collect valid waiter IDs for safety validation
                                List<String> validIds = waiters.map((doc) {
                                  final data =
                                      doc.data() as Map<String, dynamic>;
                                  return (data['waiterId'] ?? doc.id)
                                      .toString();
                                }).toList();

                                // Nested StreamBuilder to listen to live updates from the central 'users' collection
                                return StreamBuilder<QuerySnapshot>(
                                  stream: _firestore
                                      .collection('users')
                                      .snapshots(),
                                  builder: (context, userSnapshot) {
                                    Map<String, String> userNamesMap = {};
                                    if (userSnapshot.hasData) {
                                      for (var userDoc
                                          in userSnapshot.data!.docs) {
                                        final userData =
                                            userDoc.data()
                                                as Map<String, dynamic>;
                                        String uName =
                                            userData['name'] ??
                                            userData['fullName'] ??
                                            userData['username'] ??
                                            'Waiter';
                                        userNamesMap[userDoc.id] = uName;
                                      }
                                    }

                                    // Reset selected ID if it no longer exists
                                    if (_selectedLedgerWaiterId != null &&
                                        !validIds.contains(
                                          _selectedLedgerWaiterId,
                                        )) {
                                      _selectedLedgerWaiterId = null;
                                      _selectedLedgerWaiterName = null;
                                    }

                                    return Column(
                                      children: [
                                        DropdownButtonFormField<String>(
                                          isExpanded: true,
                                          initialValue: _selectedLedgerWaiterId,
                                          hint: const Text(
                                            "Select Team Member",
                                            style: TextStyle(
                                              color: Colors.black87,
                                              fontSize: 13,
                                            ),
                                          ),
                                          items: waiters.map((doc) {
                                            final data =
                                                doc.data()
                                                    as Map<String, dynamic>;
                                            final wId =
                                                (data['waiterId'] ?? doc.id)
                                                    .toString();

                                            // Fetch real-time updated name from user map, fallback to stored name
                                            final wName =
                                                userNamesMap[wId] ??
                                                data['name'] ??
                                                data['waiterName'] ??
                                                'Waiter';

                                            return DropdownMenuItem<String>(
                                              value: wId,
                                              child: Text(
                                                wName,
                                                style: const TextStyle(
                                                  color: Colors.black87,
                                                  fontSize: 14,
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                          onChanged: (val) {
                                            setState(() {
                                              _selectedLedgerWaiterId = val;
                                              if (val != null) {
                                                // Update ledger name dynamically based on live map or fallback
                                                _selectedLedgerWaiterName =
                                                    userNamesMap[val] ??
                                                    (waiters
                                                            .firstWhere(
                                                              (d) =>
                                                                  (d.data()
                                                                          as Map)['waiterId'] ==
                                                                      val ||
                                                                  d.id == val,
                                                            )
                                                            .data()
                                                        as Map)['waiterName'] ??
                                                    'Waiter';
                                              }
                                            });
                                          },
                                          decoration: const InputDecoration(
                                            border: OutlineInputBorder(),
                                            contentPadding:
                                                EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 8,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        SizedBox(
                                          width: double.infinity,
                                          height: 50,
                                          child: ElevatedButton(
                                            onPressed:
                                                _selectedLedgerWaiterId == null
                                                ? null
                                                : () {
                                                    Navigator.push(
                                                      context,
                                                      MaterialPageRoute(
                                                        builder: (context) =>
                                                            WaiterTransactionHistoryScreen(
                                                              waiterId:
                                                                  _selectedLedgerWaiterId!,
                                                              waiterName:
                                                                  _selectedLedgerWaiterName ??
                                                                  'Waiter',
                                                            ),
                                                      ),
                                                    );
                                                  },
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  AppColors.primary,
                                              foregroundColor: Colors.white,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                            ),
                                            child: const Text(
                                              "View Full Ledger",
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Header and Filter Chips Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            "Payroll & Feed",
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Row(
                            children: [
                              _buildFilterChip("All"),
                              const SizedBox(width: 6),
                              _buildFilterChip("Paid"),
                              const SizedBox(width: 6),
                              _buildFilterChip("Pending"),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Filtered Transactions Feed
                      filteredTransactions.isEmpty
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(30),
                                child: Text(
                                  "No transactions match this filter.",
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: filteredTransactions.length,
                              itemBuilder: (context, index) {
                                final doc = filteredTransactions[index];
                                final tx = doc.data() as Map<String, dynamic>;
                                final amount = ((tx['amount'] ?? 0) as num)
                                    .toDouble();
                                final title = tx['title'] ?? 'Payment';
                                final subtitle = tx['subtitle'] ?? '';
                                final paymentStatus =
                                    (tx['paymentStatus'] ?? 'pending')
                                        .toString()
                                        .toLowerCase();

                                final timestamp = tx['timestamp'] as Timestamp?;
                                final dateStr = timestamp != null
                                    ? DateFormat(
                                        'dd MMM yyyy, hh:mm a',
                                      ).format(timestamp.toDate())
                                    : 'Just now';

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0xFFE2E2E5),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        backgroundColor: paymentStatus == 'paid'
                                            ? Colors.blue.shade100
                                            : Colors.orange.shade100,
                                        child: Icon(
                                          Icons.payment,
                                          color: paymentStatus == 'paid'
                                              ? Colors.blue
                                              : Colors.orange,
                                          size: 18,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              title,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              subtitle,
                                              style: const TextStyle(
                                                color: AppColors.textVariant,
                                                fontSize: 11,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                Text(
                                                  dateStr,
                                                  style: const TextStyle(
                                                    color:
                                                        AppColors.textVariant,
                                                    fontSize: 10,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        paymentStatus == 'paid'
                                                        ? Colors.green.shade50
                                                        : Colors.orange.shade50,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          4,
                                                        ),
                                                    border: Border.all(
                                                      color:
                                                          paymentStatus ==
                                                              'paid'
                                                          ? Colors
                                                                .green
                                                                .shade200
                                                          : Colors
                                                                .orange
                                                                .shade200,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    paymentStatus.toUpperCase(),
                                                    style: TextStyle(
                                                      fontSize: 9,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color:
                                                          paymentStatus ==
                                                              'paid'
                                                          ? Colors.green
                                                          : Colors
                                                                .orange
                                                                .shade800,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        "-₹$amount",
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildFilterChip(String label) {
    final bool isSelected = _selectedFilter == label;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: isSelected ? Colors.white : AppColors.textVariant,
        ),
      ),
      selected: isSelected,
      selectedColor: AppColors.primary,
      backgroundColor: Colors.grey.shade200,
      onSelected: (selected) {
        setState(() {
          _selectedFilter = label;
        });
      },
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildMiniStat(String label, String amount, {bool isAlert = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: AppColors.textVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          amount,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: isAlert ? Colors.orange.shade800 : AppColors.onSurface,
          ),
        ),
      ],
    );
  }
}
