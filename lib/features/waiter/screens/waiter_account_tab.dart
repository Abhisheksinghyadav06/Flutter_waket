import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class WaiterAccountTab extends StatefulWidget {
  const WaiterAccountTab({super.key});

  @override
  State<WaiterAccountTab> createState() => _WaiterAccountTabState();
}

class _WaiterAccountTabState extends State<WaiterAccountTab> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String selectedAgency = "All";
  List<String> agencyList = ["All"];

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    final screenWidth = MediaQuery.of(context).size.width;

    if (user == null) {
      return const Scaffold(
        body: Center(child: Text("Please log in to view your account")),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          "My Wallet & Earnings",
          style: TextStyle(
            color: Color(0xFF003EC7),
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ),
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot>(
          stream: _firestore
              .collection('event_assignments')
              .where('waiterId', isEqualTo: user.uid)
              .snapshots(),
          builder: (context, assignmentSnapshot) {
            return StreamBuilder<QuerySnapshot>(
              stream: _firestore
                  .collection('waiter_transactions')
                  .where('waiterId', isEqualTo: user.uid)
                  .orderBy('timestamp', descending: true)
                  .snapshots(),
              builder: (context, txSnapshot) {
                if (assignmentSnapshot.connectionState ==
                        ConnectionState.waiting ||
                    txSnapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                // 1. Build Agency List dynamically from assignments
                // 1. Build Agency List dynamically from assignments using vendorId as unique key
                agencyList = ["All"];
                Map<String, String> vendorIdToNameMap = {};
                Map<String, String> uniqueVendorsMap =
                    {}; // Tracks latest name per vendorId

                if (assignmentSnapshot.hasData) {
                  for (var doc in assignmentSnapshot.data!.docs) {
                    final data = doc.data() as Map<String, dynamic>;
                    final vendor =
                        (data["vendorName"] ?? data["agencyName"] ?? "")
                            .toString()
                            .trim();
                    final vId = data["vendorId"]?.toString().trim();

                    if (vId != null && vId.isNotEmpty && vendor.isNotEmpty) {
                      vendorIdToNameMap[vId] = vendor;
                      uniqueVendorsMap[vId] =
                          vendor; // Overwrites old names if the vendor updated it
                    } else if (vendor.isNotEmpty &&
                        !uniqueVendorsMap.containsValue(vendor)) {
                      uniqueVendorsMap[doc.id] = vendor;
                    }
                  }

                  // Populate the final agency list from the unique, updated vendor names
                  for (String vName in uniqueVendorsMap.values) {
                    if (!agencyList.contains(vName)) {
                      agencyList.add(vName);
                    }
                  }
                }

                if (!agencyList.contains(selectedAgency)) {
                  selectedAgency = "All";
                }

                // 2. Calculate Duties & Earnings per Agency
                int totalDuty = 0;
                int completedDuty = 0;
                int acceptedDuty = 0;
                int pendingDuty = 0;
                int rejectedDuty = 0;
                double totalEarnings = 0.0;

                Map<String, double> agencyEarningsMap = {};

                if (assignmentSnapshot.hasData) {
                  for (var doc in assignmentSnapshot.data!.docs) {
                    final data = doc.data() as Map<String, dynamic>;
                    final vendor =
                        (data["vendorName"] ?? data["agencyName"] ?? "Unknown")
                            .toString()
                            .trim();
                    final status = (data["status"] ?? "")
                        .toString()
                        .toLowerCase();

                    double rate = 0.0;
                    if (status == 'completed' || status == 'present') {
                      rate = ((data["waiterRate"] ?? data["rate"] ?? 0) as num)
                          .toDouble();
                    }

                    agencyEarningsMap[vendor] =
                        (agencyEarningsMap[vendor] ?? 0.0) + rate;

                    if (selectedAgency != "All" && vendor != selectedAgency) {
                      continue;
                    }

                    totalDuty++;
                    switch (status) {
                      case "completed":
                      case "present":
                        completedDuty++;
                        totalEarnings += rate;
                        break;
                      case "accepted":
                        acceptedDuty++;
                        break;
                      case "pending":
                      case "waiting_approval":
                        pendingDuty++;
                        break;
                      case "rejected":
                        rejectedDuty++;
                        break;
                    }
                  }
                }

                // 3. Process Transactions & Map Received Amounts per Agency Accurately
                double todayEarning = 0.0;
                double weekEarning = 0.0;
                double monthEarning = 0.0;
                double allTimeEarning = 0.0;
                double totalAmountReceived = 0.0;

                Map<String, double> agencyReceivedMap = {};
                List<DocumentSnapshot> transactions = [];
                DateTime now = DateTime.now();
                DateTime today = DateTime(now.year, now.month, now.day);
                DateTime weekStart = today.subtract(
                  Duration(days: now.weekday - 1),
                );

                if (txSnapshot.hasData) {
                  transactions = txSnapshot.data!.docs;

                  for (var doc in transactions) {
                    final data = doc.data() as Map<String, dynamic>;
                    double amount = ((data['amount'] ?? 0) as num).toDouble();
                    String type = data['type'] ?? 'credit';
                    String txAgency =
                        (data['agencyName'] ?? data['vendorName'] ?? '')
                            .toString()
                            .trim();
                    String txVendorId = (data['vendorId'] ?? '')
                        .toString()
                        .trim();
                    String subtitle = (data['subtitle'] ?? '')
                        .toString()
                        .toLowerCase();
                    String title = (data['title'] ?? '')
                        .toString()
                        .toLowerCase();

                    // Resolve Agency Name precisely
                    String matchedAgency = txAgency;
                    if (matchedAgency.isEmpty &&
                        vendorIdToNameMap.containsKey(txVendorId)) {
                      matchedAgency = vendorIdToNameMap[txVendorId]!;
                    }

                    if (matchedAgency.isEmpty) {
                      for (String agency in agencyList) {
                        if (agency != "All" &&
                            (subtitle.contains(agency.toLowerCase()) ||
                                title.contains(agency.toLowerCase()))) {
                          matchedAgency = agency;
                          break;
                        }
                      }
                    }

                    if (type == 'credit') {
                      allTimeEarning += amount;

                      if (matchedAgency.isNotEmpty) {
                        agencyReceivedMap[matchedAgency] =
                            (agencyReceivedMap[matchedAgency] ?? 0.0) + amount;
                      } else if (subtitle.contains("abhi") ||
                          subtitle.contains("abhishek")) {
                        for (String agency in agencyList) {
                          if (agency.toLowerCase().contains("abhi")) {
                            agencyReceivedMap[agency] =
                                (agencyReceivedMap[agency] ?? 0.0) + amount;
                            matchedAgency = agency;
                            break;
                          }
                        }
                      }

                      if (data['timestamp'] != null) {
                        DateTime txDate = (data['timestamp'] as Timestamp)
                            .toDate();
                        DateTime cleanTxDate = DateTime(
                          txDate.year,
                          txDate.month,
                          txDate.day,
                        );

                        if (cleanTxDate == today) todayEarning += amount;
                        if (cleanTxDate.isAfter(
                          weekStart.subtract(const Duration(days: 1)),
                        )) {
                          weekEarning += amount;
                        }
                        if (txDate.year == now.year &&
                            txDate.month == now.month) {
                          monthEarning += amount;
                        }
                      }
                    } else {}
                  }
                }

                // Finalize Totals based on selection
                if (selectedAgency == "All") {
                  totalEarnings = agencyEarningsMap.values.fold(
                    0.0,
                    (sum, val) => sum + val,
                  );
                  totalAmountReceived = agencyReceivedMap.values.fold(
                    0.0,
                    (sum, val) => sum + val,
                  );
                } else {
                  totalEarnings = agencyEarningsMap[selectedAgency] ?? 0.0;
                  totalAmountReceived =
                      agencyReceivedMap[selectedAgency] ?? 0.0;
                }

                // Automatically calculates pending amount (Total Earnings - Total Received)
                double totalPendingAmount =
                    (totalEarnings - totalAmountReceived).clamp(
                      0.0,
                      double.infinity,
                    );

                // 4. Calculate Pending Amount accurately (Total Earnings - Total Received)
                (totalEarnings - totalAmountReceived).clamp(
                  0.0,
                  double.infinity,
                );

                // Filter transactions feed (Strictly showing only filtered agency when selected)
                final filteredTransactions = transactions.where((doc) {
                  if (selectedAgency == "All") return true;
                  final data = doc.data() as Map<String, dynamic>;
                  String txAgency =
                      (data['agencyName'] ?? data['vendorName'] ?? '')
                          .toString()
                          .trim();
                  String txVendorId = (data['vendorId'] ?? '')
                      .toString()
                      .trim();
                  String subtitle = (data['subtitle'] ?? '')
                      .toString()
                      .toLowerCase();
                  String title = (data['title'] ?? '').toString().toLowerCase();

                  String matchedAgency = txAgency;
                  if (matchedAgency.isEmpty &&
                      vendorIdToNameMap.containsKey(txVendorId)) {
                    matchedAgency = vendorIdToNameMap[txVendorId]!;
                  }

                  return matchedAgency.toLowerCase() ==
                          selectedAgency.toLowerCase() ||
                      subtitle.contains(selectedAgency.toLowerCase()) ||
                      title.contains(selectedAgency.toLowerCase()) ||
                      (selectedAgency.toLowerCase().contains("abhi") &&
                          (subtitle.contains("abhi") ||
                              subtitle.contains("abhishek")));
                }).toList();

                return RefreshIndicator(
                  onRefresh: () async {
                    await Future.delayed(const Duration(milliseconds: 500));
                  },
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // TOTAL EARNED BALANCE CARD
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF0D47A1), Color(0xFF1976D2)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF0D47A1).withOpacity(0.3),
                                blurRadius: 10,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Total Earned Balance",
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                "₹${NumberFormat('#,##0.00').format(totalEarnings)}", // Fetches from Total Earnings
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 32,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 20),

                        // AGENCY FILTER DROPDOWN
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: selectedAgency,
                          // Add menu constraints to prevent overflow and make it look clean
                          menuMaxHeight: 250,
                          decoration: InputDecoration(
                            labelText: "Filter by Agency Name",
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: Colors.grey.shade300,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: Colors.grey.shade300,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                          items: agencyList.map((agency) {
                            return DropdownMenuItem(
                              value: agency,
                              child: Text(
                                agency,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF1A1C1E),
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              selectedAgency = value!;
                            });
                          },
                        ),

                        const SizedBox(height: 16),

                        // AGENCY SUMMARY CARD WITH HIGHLIGHTED RECEIVED & PENDING BOXES
                        Card(
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.analytics,
                                      color: Colors.blue,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        selectedAgency == "All"
                                            ? "Overall Agency Summary"
                                            : "$selectedAgency Summary",
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(height: 25),
                                _buildSummaryRow(
                                  "Total Duties",
                                  totalDuty.toString(),
                                ),
                                _buildSummaryRow(
                                  "Completed",
                                  completedDuty.toString(),
                                ),
                                _buildSummaryRow(
                                  "Accepted",
                                  acceptedDuty.toString(),
                                ),
                                _buildSummaryRow(
                                  "Pending",
                                  pendingDuty.toString(),
                                ),
                                _buildSummaryRow(
                                  "Rejected",
                                  rejectedDuty.toString(),
                                ),
                                const Divider(height: 25),
                                _buildSummaryRow(
                                  "Total Earnings",
                                  "₹${totalEarnings.toStringAsFixed(0)}",
                                ),
                                const SizedBox(height: 16),

                                // SIDE-BY-SIDE BOXES FOR RECEIVED (GREEN) & PENDING (RED)
                                Row(
                                  children: [
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: Colors.green.shade50,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: Colors.green.shade200,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              "Total Received",
                                              style: TextStyle(
                                                color: Colors.green.shade800,
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              "₹${totalAmountReceived.toStringAsFixed(0)}",
                                              style: TextStyle(
                                                color: Colors.green.shade700,
                                                fontSize: 18,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: Colors.red.shade50,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: Colors.red.shade200,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              "Total Pending",
                                              style: TextStyle(
                                                color: Colors.red.shade800,
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              "₹${totalPendingAmount.toStringAsFixed(0)}",
                                              style: TextStyle(
                                                color: Colors.red.shade700,
                                                fontSize: 18,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 24),
                        const Text(
                          "Earnings Summary",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // EARNINGS SUMMARY GRID
                        GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          childAspectRatio: screenWidth < 360 ? 1.8 : 2.2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          children: [
                            _buildSummaryBox(
                              "Today",
                              "₹${NumberFormat('#,##0').format(todayEarning)}",
                              Colors.green.shade50,
                              Colors.green.shade700,
                            ),
                            _buildSummaryBox(
                              "This Week",
                              "₹${NumberFormat('#,##0').format(weekEarning)}",
                              Colors.blue.shade50,
                              Colors.blue.shade700,
                            ),
                            _buildSummaryBox(
                              "This Month",
                              "₹${NumberFormat('#,##0').format(monthEarning)}",
                              Colors.orange.shade50,
                              Colors.orange.shade800,
                            ),
                            _buildSummaryBox(
                              "All Time",
                              "₹${NumberFormat('#,##0').format(allTimeEarning)}",
                              Colors.purple.shade50,
                              Colors.purple.shade700,
                            ),
                          ],
                        ),

                        const SizedBox(height: 24),
                        Text(
                          selectedAgency == "All"
                              ? "Recent Transactions"
                              : "Transactions for $selectedAgency",
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // TRANSACTIONS FEED
                        filteredTransactions.isEmpty
                            ? Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(30),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.grey.shade200,
                                  ),
                                ),
                                child: const Column(
                                  children: [
                                    Icon(
                                      Icons.receipt_long,
                                      color: Colors.grey,
                                      size: 40,
                                    ),
                                    SizedBox(height: 10),
                                    Text(
                                      "No transactions recorded for this selection.",
                                      style: TextStyle(color: Colors.grey),
                                    ),
                                  ],
                                ),
                              )
                            : ListView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: filteredTransactions.length,
                                itemBuilder: (context, index) {
                                  final tx =
                                      filteredTransactions[index].data()
                                          as Map<String, dynamic>;
                                  final isCredit =
                                      (tx['type'] ?? 'credit') == 'credit';
                                  final amount = tx['amount'] ?? 0;
                                  final title = tx['title'] ?? 'Payment';
                                  final subtitle = tx['subtitle'] ?? '';
                                  final timestamp =
                                      tx['timestamp'] as Timestamp?;
                                  final dateStr = timestamp != null
                                      ? DateFormat(
                                          'dd MMM yyyy, hh:mm a',
                                        ).format(timestamp.toDate())
                                      : 'Just now';

                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 12),
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Colors.grey.shade200,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          backgroundColor: isCredit
                                              ? Colors.green.shade50
                                              : Colors.red.shade50,
                                          radius: 20,
                                          child: Icon(
                                            isCredit
                                                ? Icons.arrow_downward
                                                : Icons.arrow_upward,
                                            color: isCredit
                                                ? Colors.green
                                                : Colors.red,
                                            size: 20,
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                title,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 15,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              if (subtitle.isNotEmpty) ...[
                                                Text(
                                                  subtitle,
                                                  style: TextStyle(
                                                    color: Colors.grey.shade600,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                              ],
                                              Text(
                                                dateStr,
                                                style: TextStyle(
                                                  color: Colors.grey.shade500,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          "${isCredit ? '+' : '-'}₹${NumberFormat('#,##0').format(amount)}",
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                            color: isCredit
                                                ? Colors.green.shade700
                                                : Colors.red.shade700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildSummaryBox(
    String title,
    String value,
    Color bgColor,
    Color textColor,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            style: TextStyle(
              color: textColor.withOpacity(0.8),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              color: textColor,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 15, color: Colors.black87),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Colors.black,
            ),
          ),
        ],
      ),
    );
  }
}
