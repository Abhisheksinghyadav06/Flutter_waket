import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/models/user_model.dart';
import '../../../providers/auth_provider.dart';
import '../../vendor/screens/vendor_main_screen.dart';
import '../../waiter/screens/waiter_main_screen.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _otp = TextEditingController();
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _age = TextEditingController();
  final _experience = TextEditingController();
  final _location = TextEditingController();
  final _businessName = TextEditingController();
  final _referralCode = TextEditingController();

  bool _otpSent = false;
  bool _otpVerified = false;
  bool _showPassword = false;
  bool _showConfirmPassword = false;
  String _role = 'vendor';

  @override
  void dispose() {
    _phone.dispose();
    _otp.dispose();
    _name.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    _age.dispose();
    _experience.dispose();
    _location.dispose();
    _businessName.dispose();
    _referralCode.dispose();
    super.dispose();
  }

  Future<void> _sendOtp({bool resend = false}) async {
    try {
      await context.read<AuthProvider>().sendOtp(
        _phone.text.trim(),
        forceResending: resend,
      );
      if (!mounted) return;
      setState(() {
        _otpSent = true;
        _otpVerified = false;
      });
      _message('OTP sent to ${_phone.text.trim()}');
    } catch (error) {
      if (!mounted) return;
      _message(_errorText(error));
    }
  }

  Future<void> _verifyOtp() async {
    try {
      await context.read<AuthProvider>().verifyOtp(_otp.text.trim());
      if (!mounted) return;
      setState(() => _otpVerified = true);
      _message('Mobile number verified successfully.');
    } catch (error) {
      if (!mounted) return;
      _message(_errorText(error));
    }
  }

  Future<void> _completeRegistration() async {
    if (!_otpVerified) {
      _message('Please verify your mobile number with OTP first.');
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    if (_password.text != _confirmPassword.text) {
      _message('Password and confirm password do not match.');
      return;
    }

    try {
      final user = await context.read<AuthProvider>().completeRegistration(
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        password: _password.text,
        role: _role,
        age: int.tryParse(_age.text.trim()) ?? 0,
        experience: int.tryParse(_experience.text.trim()) ?? 0,
        location: _location.text.trim(),
        businessName: _businessName.text.trim(),
        vendorReferralCode: _referralCode.text.trim(),
      );

      if (!mounted) return;
      _openDashboard(user);
    } catch (error) {
      if (!mounted) return;
      _message(_errorText(error));
    }
  }

  void _openDashboard(UserModel user) {
    final Widget page = user.role == 'vendor'
        ? const VendorMainScreen()
        : const WaiterMainScreen();

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => page),
      (route) => false,
    );
  }

  String _errorText(Object error) {
    return context.read<AuthProvider>().errorMessage ??
        error.toString().replaceFirst('Exception: ', '');
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value), behavior: SnackBarBehavior.floating),
    );
  }

  InputDecoration _decoration(String hint, {Widget? suffix}) {
    return InputDecoration(
      hintText: hint,
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFFF4F6FA),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: Color(0xFFE1E5ED)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: Color(0xFFE1E5ED)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: Color(0xFF003EC7), width: 1.5),
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    String? hint,
    TextInputType keyboardType = TextInputType.text,
    bool requiredField = true,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.7,
              color: Color(0xFF555B68),
            ),
          ),
          const SizedBox(height: 7),
          TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            maxLines: maxLines,
            validator:
                validator ??
                (value) {
                  if (requiredField &&
                      (value == null || value.trim().isEmpty)) {
                    return 'This field is required';
                  }
                  return null;
                },
            decoration: _decoration(hint ?? 'Enter $label'),
          ),
        ],
      ),
    );
  }

  Widget _passwordField(
    String label,
    TextEditingController controller,
    bool obscure,
    VoidCallback toggle,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.7,
              color: Color(0xFF555B68),
            ),
          ),
          const SizedBox(height: 7),
          TextFormField(
            controller: controller,
            obscureText: obscure,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Password is required';
              }
              if (value.length < 6) return 'Minimum 6 characters required';
              return null;
            },
            decoration: _decoration(
              'Enter $label',
              suffix: IconButton(
                onPressed: toggle,
                icon: Icon(obscure ? Icons.visibility_off : Icons.visibility),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FE),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F9FE),
        elevation: 0,
        title: const Text(
          'Create WAKET Account',
          style: TextStyle(
            color: Color(0xFF003EC7),
            fontWeight: FontWeight.bold,
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF003EC7)),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
            children: [
              _section(
                title: '1. Verify your mobile number',
                subtitle: 'Every new account must verify its phone number.',
                child: Column(
                  children: [
                    _field(
                      'Mobile number',
                      _phone,
                      hint: '10-digit number (India +91)',
                      keyboardType: TextInputType.phone,
                      validator: (value) {
                        final digits = (value ?? '').replaceAll(
                          RegExp(r'[^0-9]'),
                          '',
                        );
                        if (digits.length != 10 &&
                            !(digits.length == 12 && digits.startsWith('91'))) {
                          return 'Enter a valid 10-digit Indian number';
                        }
                        return null;
                      },
                    ),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: auth.isLoading || _otpVerified
                            ? null
                            : () => _sendOtp(),
                        icon: const Icon(Icons.sms_outlined),
                        label: Text(_otpSent ? 'Resend OTP' : 'Send OTP'),
                      ),
                    ),
                    if (_otpSent && !_otpVerified) ...[
                      const SizedBox(height: 14),
                      _field(
                        '6-digit OTP',
                        _otp,
                        hint: 'Enter OTP received on your phone',
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if ((value ?? '').trim().length != 6) {
                            return 'Enter the 6-digit OTP';
                          }
                          return null;
                        },
                      ),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: auth.isLoading ? null : _verifyOtp,
                          child: const Text('VERIFY OTP'),
                        ),
                      ),
                    ],
                    if (_otpVerified)
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.verified, color: Colors.green),
                        title: Text(
                          'Mobile number verified',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                  ],
                ),
              ),
              if (_otpVerified) ...[
                const SizedBox(height: 16),
                _section(
                  title: '2. Complete your profile',
                  subtitle:
                      'Set a password and choose your WAKET account role.',
                  child: Column(
                    children: [
                      _field('Full name', _name),
                      _passwordField(
                        'Password',
                        _password,
                        !_showPassword,
                        () => setState(() => _showPassword = !_showPassword),
                      ),
                      _passwordField(
                        'Confirm password',
                        _confirmPassword,
                        !_showConfirmPassword,
                        () => setState(
                          () => _showConfirmPassword = !_showConfirmPassword,
                        ),
                      ),
                      _field('Age', _age, keyboardType: TextInputType.number),
                      _field(
                        'Experience (years)',
                        _experience,
                        keyboardType: TextInputType.number,
                      ),
                      _field('Location', _location),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'SELECT YOUR ROLE',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.7,
                            color: Color(0xFF555B68),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _roleChoice(
                              'vendor',
                              'Vendor',
                              Icons.business_center_outlined,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _roleChoice(
                              'waiter',
                              'Waiter',
                              Icons.person_outline,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (_role == 'vendor')
                        _field(
                          'Business name',
                          _businessName,
                          requiredField: false,
                        ),
                      if (_role == 'waiter')
                        _field(
                          'Vendor referral code (optional)',
                          _referralCode,
                          requiredField: false,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: auth.isLoading ? null : _completeRegistration,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF003EC7),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: auth.isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text(
                            'CREATE ACCOUNT',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                  ),
                ),
              ],
              if (auth.isLoading) ...[
                const SizedBox(height: 14),
                const Center(child: Text('Please wait...')),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _section({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE5E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1A1C1E),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            style: const TextStyle(color: Color(0xFF707684), fontSize: 12),
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }

  Widget _roleChoice(String value, String label, IconData icon) {
    final selected = _role == value;
    return InkWell(
      onTap: () => setState(() => _role = value),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFEFF3FF) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFF003EC7) : const Color(0xFFE1E5ED),
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, color: const Color(0xFF003EC7), size: 25),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}
