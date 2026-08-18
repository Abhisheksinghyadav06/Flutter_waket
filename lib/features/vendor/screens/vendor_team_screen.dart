import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waket/data/models/event_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/vendor_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../data/models/vendor_waiter_model.dart';
import '../../../data/models/user_model.dart';

class VendorTeamScreen extends StatelessWidget {
  const VendorTeamScreen({
    super.key,
    required int initialTab,
    required EventModel event,
  });

  void _showAddWaiterModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const _AddWaiterBottomSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vendorId = context.read<AuthProvider>().currentUser!.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Staff Directory'),
        actions: [
          TextButton.icon(
            onPressed: () => _showAddWaiterModal(context),
            icon: const Icon(Icons.person_add, color: AppColors.primary),
            label: const Text(
              'Add Waiter',
              style: TextStyle(color: AppColors.primary),
            ),
          ),
        ],
      ),
      body: StreamBuilder<List<VendorWaiterModel>>(
        stream: context.read<VendorProvider>().getVendorTeam(vendorId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return _buildEmptyState(context);
          }

          final team = snapshot.data!;
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: team.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final member = team[index];
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                leading: CircleAvatar(
                  backgroundColor: AppColors.surface,
                  child: Text(
                    member.waiterName.isNotEmpty ? member.waiterName[0] : 'W',
                    style: const TextStyle(color: AppColors.primary),
                  ),
                ),
                title: Text(
                  member.waiterName.isNotEmpty
                      ? member.waiterName
                      : 'Pending Profile',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(member.phone),
                trailing: const Icon(
                  Icons.chevron_right,
                  color: AppColors.textVariant,
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.group_off_outlined, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          const Text(
            'Your team is empty',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const Text(
            'Add waiters by searching their registered mobile number.',
            style: TextStyle(color: AppColors.textVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => _showAddWaiterModal(context),
            child: const Text('Search & Add Waiters'),
          ),
        ],
      ),
    );
  }
}

class _AddWaiterBottomSheet extends StatefulWidget {
  const _AddWaiterBottomSheet();

  @override
  State<_AddWaiterBottomSheet> createState() => _AddWaiterBottomSheetState();
}

class _AddWaiterBottomSheetState extends State<_AddWaiterBottomSheet> {
  final _phoneController = TextEditingController();
  UserModel? _foundWaiter;
  bool _searched = false;

  void _search() async {
    if (_phoneController.text.length != 10) return;
    final phone = _phoneController.text.trim();
    final waiter = await context.read<VendorProvider>().searchWaiterByPhone(
      phone,
    );

    setState(() {
      _foundWaiter = waiter;
      _searched = true;
    });
  }

  void _invite() async {
    if (_foundWaiter == null) return;
    final vendorId = context.read<AuthProvider>().currentUser!.uid;
    bool success = await context.read<VendorProvider>().sendWaiterRequest(
      vendorId: vendorId,
      waiter: _foundWaiter!,
      eventData: EventModel(
        eventName: '',
        eventDate: DateTime.now(),
        startTime: '',
        endTime: '',
        location: '',
        category: '',
        vendorId: '',
        waiterRate: 0,
        waiterRequired: 0,
        estimatedBudget: 0,
      ), // Dummy EventModel
      eventId: '',
    );

    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Waiter added to team!'
                : 'Waiter is already in your team',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<VendorProvider>().isLoading;

    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 24,
        right: 24,
        top: 24,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Add Waiter to Team',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (!_searched || _foundWaiter == null) ...[
            const Text(
              'MOBILE NUMBER',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: AppColors.textVariant,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    maxLength: 10,
                    decoration: InputDecoration(
                      hintText: '10-digit mobile number',
                      counterText: '',
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: isLoading ? null : _search,
                  child: isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white),
                        )
                      : const Text('Search'),
                ),
              ],
            ),
            if (_searched && _foundWaiter == null)
              const Padding(
                padding: EdgeInsets.only(top: 16.0),
                child: Text(
                  'No waiter found with this registered number.',
                  style: TextStyle(color: AppColors.secondary),
                ),
              ),
            const SizedBox(height: 32),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: AppColors.primaryContainer,
                    child: Icon(Icons.person, color: Colors.white),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Registered Waiter',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          _foundWaiter!.phone,
                          style: const TextStyle(color: AppColors.textVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: isLoading ? null : _invite,
                child: isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Invite to Network'),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ],
      ),
    );
  }
}
