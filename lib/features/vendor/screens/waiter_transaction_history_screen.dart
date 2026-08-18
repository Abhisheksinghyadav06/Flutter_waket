import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';

class WaiterTransactionHistoryScreen extends StatelessWidget {
  final String waiterId;
  final String waiterName;

  const WaiterTransactionHistoryScreen({
    super.key,
    required this.waiterId,
    required this.waiterName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9FC),
      appBar: AppBar(
        title: Text(
          "$waiterName's Ledger",
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('vendor_transactions')
            .where('waiterId', isEqualTo: waiterId)
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text(
                "No transaction history with this waiter.",
                style: TextStyle(color: Colors.grey),
              ),
            );
          }

          final docs = snapshot.data!.docs;
          double totalPaid = 0.0;

          for (var doc in docs) {
            final data = doc.data() as Map<String, dynamic>;
            if ((data['paymentStatus'] ?? '') == 'paid') {
              totalPaid += ((data['amount'] ?? 0) as num).toDouble();
            }
          }

          return Column(
            children: [
              // Summary Header Banner
              Container(
                padding: const EdgeInsets.all(24),
                color: AppColors.primary,
                width: double.infinity,
                child: Column(
                  children: [
                    const Text(
                      "Total Settled Payouts",
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "₹${NumberFormat('#,##0').format(totalPaid)}",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index].data() as Map<String, dynamic>;
                    final amount = ((data['amount'] ?? 0) as num).toDouble();
                    final status = (data['paymentStatus'] ?? 'pending')
                        .toString()
                        .toLowerCase();
                    final title = data['title'] ?? 'Payment';
                    final subtitle = data['subtitle'] ?? '';
                    final timestamp = data['timestamp'] as Timestamp?;
                    final dateStr = timestamp != null
                        ? DateFormat(
                            'dd MMM yyyy, hh:mm a',
                          ).format(timestamp.toDate())
                        : 'Just now';

                    Color statusColor = Colors.orange;
                    if (status == 'paid') statusColor = Colors.green;
                    if (status == 'disputed') statusColor = Colors.red;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E2E5)),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: status == 'paid'
                                ? Colors.green.shade100
                                : Colors.orange.shade100,
                            child: Icon(
                              Icons.receipt_long,
                              color: status == 'paid'
                                  ? Colors.green
                                  : Colors.orange,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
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
                                        color: AppColors.textVariant,
                                        fontSize: 10,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: statusColor.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        status.toUpperCase(),
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: statusColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Text(
                            "₹$amount",
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
