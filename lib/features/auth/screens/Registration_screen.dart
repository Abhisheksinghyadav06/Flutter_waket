import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waket/features/waiter/screens/waiter_main_screen.dart';
import '../../../providers/auth_provider.dart';
import '../../vendor/screens/vendor_dashboard.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  final _experienceController = TextEditingController();
  final _locationController = TextEditingController();

  final _businessNameController = TextEditingController();
  final _vendorReferralCodeController = TextEditingController();

  String? _selectedRole;

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _experienceController.dispose();
    _locationController.dispose();
    _businessNameController.dispose();
    _vendorReferralCodeController.dispose();
    super.dispose();
  }

  Future<void> _completeRegistration() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedRole == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please select a role (Vendor or Waiter)"),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final User? firebaseUser = FirebaseAuth.instance.currentUser;

    if (firebaseUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("No active session found. Please log in again."),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final isWaiter = _selectedRole == 'waiter';

    try {
      // 1. Explicitly save inputs to Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(firebaseUser.uid)
          .set({
            'uid': firebaseUser.uid,
            'name': _nameController.text.trim(),
            'age': int.tryParse(_ageController.text.trim()) ?? 0,
            'experience': int.tryParse(_experienceController.text.trim()) ?? 0,
            'location': _locationController.text.trim(),
            'role': _selectedRole,
            'businessName': isWaiter
                ? null
                : _businessNameController.text.trim(),
            'vendorReferralCode': isWaiter
                ? _vendorReferralCodeController.text.trim()
                : null,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));

      // 2. Trigger AuthProvider method (Wrapped in try/catch so it won't break navigation if it fails internally)
      try {
        await context.read<AuthProvider>().selectRole(
          _selectedRole!,
          vendorReferralCode: _vendorReferralCodeController.text,
          waiterName: _nameController.text.trim(),
          waiterExperience:
              int.tryParse(_experienceController.text.trim()) ?? 0,
        );
      } catch (providerError) {
        debugPrint("AuthProvider selectRole warning: $providerError");
      }

      if (!mounted) return;

      // 3. Show Success Dialog & Navigate Smoothly
      final referralCode = context
          .read<AuthProvider>()
          .currentUser
          ?.referralCode;
      final message = isWaiter
          ? _vendorReferralCodeController.text.trim().isNotEmpty
                ? 'You have been added to the vendor team.'
                : 'You can join a vendor team later from your dashboard.'
          : 'Your referral code is ${referralCode ?? 'available in your profile'}.';

      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.check_circle,
                color: Color(0xFF003EC7),
                size: 56,
              ),
              const SizedBox(height: 16),
              const Text(
                'Registration Complete!',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ],
          ),
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 1500));
      if (!mounted) return;

      Navigator.of(context, rootNavigator: true).pop();
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) =>
              isWaiter ? const WaiterMainScreen() : const VendorDashboard(),
        ),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error: $e"),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<AuthProvider>().isLoading;
    final bool canSubmit = !isLoading;

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9FC),
      extendBodyBehindAppBar: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(64),
        child: ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: AppBar(
              backgroundColor: const Color(0xFFF9F9FC).withOpacity(0.8),
              elevation: 0,
              centerTitle: true,
              title: const Text(
                'Waket',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF003EC7),
                  letterSpacing: -0.5,
                ),
              ),
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: 250,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    const Color(0xFF003EC7).withOpacity(0.05),
                    const Color(0xFFF9F9FC).withOpacity(0.0),
                  ],
                ),
              ),
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 130),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Text(
                          'Join the Waket Network',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1A1C1E),
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'All fields are compulsory. Complete your profile and select your role.',
                          style: TextStyle(
                            fontSize: 14,
                            color: Color(0xFF434656),
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 32),

                        LayoutBuilder(
                          builder: (context, constraints) {
                            bool isWide = constraints.maxWidth > 500;
                            return Wrap(
                              spacing: 16,
                              runSpacing: 16,
                              children: [
                                SizedBox(
                                  width: isWide
                                      ? (constraints.maxWidth / 2) - 8
                                      : constraints.maxWidth,
                                  child: _buildInputField(
                                    'FULL NAME *',
                                    'e.g. Arjun Kumar',
                                    _nameController,
                                    isRequired: true,
                                  ),
                                ),
                                SizedBox(
                                  width: isWide
                                      ? (constraints.maxWidth / 2) - 8
                                      : constraints.maxWidth,
                                  child: _buildInputField(
                                    'AGE *',
                                    'Enter age',
                                    _ageController,
                                    isNumber: true,
                                    isRequired: true,
                                  ),
                                ),
                                SizedBox(
                                  width: isWide
                                      ? (constraints.maxWidth / 2) - 8
                                      : constraints.maxWidth,
                                  child: _buildInputField(
                                    'EXPERIENCE (YEARS) *',
                                    'Years of experience',
                                    _experienceController,
                                    isNumber: true,
                                    isRequired: true,
                                  ),
                                ),
                                SizedBox(
                                  width: isWide
                                      ? (constraints.maxWidth / 2) - 8
                                      : constraints.maxWidth,
                                  child: _buildInputField(
                                    'LOCATION *',
                                    'e.g. Mumbai, Maharashtra',
                                    _locationController,
                                    isRequired: true,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 32),

                        LayoutBuilder(
                          builder: (context, constraints) {
                            bool isWide = constraints.maxWidth > 600;
                            return Flex(
                              direction: isWide
                                  ? Axis.horizontal
                                  : Axis.vertical,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: isWide ? 1 : 0,
                                  child: _buildVendorCard(),
                                ),
                                if (isWide)
                                  const SizedBox(width: 16)
                                else
                                  const SizedBox(height: 16),
                                Expanded(
                                  flex: isWide ? 1 : 0,
                                  child: _buildWaiterCard(),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              decoration: const BoxDecoration(
                color: Color(0xFFF9F9FC),
                border: Border(top: BorderSide(color: Color(0xFFE2E2E5))),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: canSubmit ? _completeRegistration : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF003EC7),
                        foregroundColor: Colors.white,
                        elevation: 4,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: isLoading
                          ? const SizedBox(
                              height: 24,
                              width: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text(
                                  'COMPLETE REGISTRATION',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.chevron_right,
                                  size: 22,
                                  color: Colors.white,
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField(
    String label,
    String hint,
    TextEditingController controller, {
    bool isNumber = false,
    bool isRequired = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Color(0xFF434656),
              letterSpacing: 0.5,
            ),
          ),
        ),
        TextFormField(
          controller: controller,
          keyboardType: isNumber ? TextInputType.number : TextInputType.text,
          style: const TextStyle(fontSize: 14),
          validator: isRequired
              ? (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'This field is required';
                  }
                  return null;
                }
              : null,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xFF737688)),
            filled: true,
            fillColor: const Color(0xFFF3F3F6),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFC3C5D9)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFC3C5D9)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: Color(0xFF003EC7),
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Colors.red, width: 1),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Colors.red, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVendorCard() {
    bool isSelected = _selectedRole == 'vendor';

    return GestureDetector(
      onTap: () => setState(() => _selectedRole = 'vendor'),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF003EC7).withOpacity(0.5)
                : const Color(0xFFE2E2E5),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF003EC7).withOpacity(0.05),
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
                ]
              : [],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDDE1FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.business_center,
                    color: Color(0xFF003EC7),
                    size: 22,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFF0052FF)
                        : const Color(0xFFE2E2E5),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'BUSINESS',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                      color: isSelected
                          ? Colors.white
                          : const Color(0xFF434656),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'I am a Vendor',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1A1C1E),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'I want to hire and manage professional staff for my events.',
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF434656),
                height: 1.4,
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              child: isSelected
                  ? Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'BUSINESS OR ENTERPRISE NAME *',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF003EC7),
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _businessNameController,
                            style: const TextStyle(fontSize: 14),
                            validator: (value) {
                              if (_selectedRole == 'vendor' &&
                                  (value == null || value.trim().isEmpty)) {
                                return 'Business name is required';
                              }
                              return null;
                            },
                            decoration: InputDecoration(
                              hintText: 'Enter company name',
                              hintStyle: const TextStyle(
                                color: Color(0xFF737688),
                              ),
                              filled: true,
                              fillColor: const Color(0xFFF9F9FC),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: Color(0xFFC3C5D9),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: Color(0xFF003EC7),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Text(
                  'SELECT VENDOR ROLE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                    color: isSelected
                        ? const Color(0xFF003EC7)
                        : const Color(0xFF737688),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.arrow_forward,
                  size: 16,
                  color: isSelected
                      ? const Color(0xFF003EC7)
                      : const Color(0xFF737688),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWaiterCard() {
    bool isSelected = _selectedRole == 'waiter';

    return GestureDetector(
      onTap: () => setState(() => _selectedRole = 'waiter'),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF003EC7).withOpacity(0.5)
                : const Color(0xFFE2E2E5),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF003EC7).withOpacity(0.05),
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
                ]
              : [],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFDBCE),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.person,
                    color: Color(0xFFA33800),
                    size: 22,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFFCD4800)
                        : const Color(0xFFE2E2E5),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'STAFF',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                      color: isSelected
                          ? Colors.white
                          : const Color(0xFF434656),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'I am a Waiter',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1A1C1E),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'I want to find professional hospitality work and grow my career.',
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF434656),
                height: 1.4,
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              child: isSelected
                  ? Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'VENDOR REFERRAL CODE (OPTIONAL)',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFA33800),
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            height: 44,
                            child: TextField(
                              controller: _vendorReferralCodeController,
                              textCapitalization: TextCapitalization.characters,
                              style: const TextStyle(fontSize: 14),
                              decoration: InputDecoration(
                                hintText: 'Leave blank to join a team later',
                                hintStyle: const TextStyle(
                                  color: Color(0xFF737688),
                                ),
                                filled: true,
                                fillColor: const Color(0xFFF9F9FC),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFC3C5D9),
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: const BorderSide(
                                    color: Color(0xFF003EC7),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Text(
                  'SELECT WAITER ROLE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                    color: isSelected
                        ? const Color(0xFF003EC7)
                        : const Color(0xFF737688),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.arrow_forward,
                  size: 16,
                  color: isSelected
                      ? const Color(0xFF003EC7)
                      : const Color(0xFF737688),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
