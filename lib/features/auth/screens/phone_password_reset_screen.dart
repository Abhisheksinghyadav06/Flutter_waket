import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../providers/auth_provider.dart';

class PhonePasswordResetScreen extends StatefulWidget {
  const PhonePasswordResetScreen({super.key});

  @override
  State<PhonePasswordResetScreen> createState() =>
      _PhonePasswordResetScreenState();
}

class _PhonePasswordResetScreenState extends State<PhonePasswordResetScreen> {
  final _phone = TextEditingController();
  final _otp = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _otpSent = false;
  bool _verified = false;
  bool _hidePassword = true;

  @override
  void dispose() {
    _phone.dispose();
    _otp.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _message(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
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
        _verified = false;
      });
      _message('OTP sent.');
    } catch (error) {
      if (!mounted) return;
      _message(context.read<AuthProvider>().errorMessage ?? error.toString());
    }
  }

  Future<void> _verifyOtp() async {
    try {
      final authProvider = context.read<AuthProvider>();
      await authProvider.verifyOtp(_otp.text.trim());
      if (authProvider.currentUser == null) {
        await authProvider.logout();
        throw StateError(
          'No existing WAKET profile was found for this mobile number. '
          'Please create a new account instead.',
        );
      }
      if (!mounted) return;
      setState(() => _verified = true);
      _message('Mobile number verified. Set your new password.');
    } catch (error) {
      if (!mounted) return;
      _message(context.read<AuthProvider>().errorMessage ?? error.toString());
    }
  }

  Future<void> _reset() async {
    if (_password.text.length < 6) {
      _message('Password must contain at least 6 characters.');
      return;
    }
    if (_password.text != _confirm.text) {
      _message('Passwords do not match.');
      return;
    }

    try {
      await context.read<AuthProvider>().setNewPasswordAfterOtp(_password.text);
      if (!mounted) return;
      _message('Password updated. Please login with your new password.');
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      _message(context.read<AuthProvider>().errorMessage ?? error.toString());
    }
  }

  InputDecoration _decoration(String hint) => InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: const Color(0xFFF4F6FA),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(11)),
  );

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Reset password')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Verify your mobile number to reset your WAKET password.',
            style: TextStyle(color: Color(0xFF666B78)),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: _decoration('10-digit mobile number'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: auth.isLoading || _verified
                ? null
                : () => _sendOtp(resend: _otpSent),
            child: Text(_otpSent ? 'Resend OTP' : 'Send OTP'),
          ),
          if (_otpSent && !_verified) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _otp,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: _decoration('6-digit OTP').copyWith(counterText: ''),
            ),
            ElevatedButton(
              onPressed: auth.isLoading ? null : _verifyOtp,
              child: const Text('VERIFY OTP'),
            ),
          ],
          if (_verified) ...[
            const SizedBox(height: 18),
            TextField(
              controller: _password,
              obscureText: _hidePassword,
              decoration: _decoration('New password').copyWith(
                suffixIcon: IconButton(
                  onPressed: () =>
                      setState(() => _hidePassword = !_hidePassword),
                  icon: Icon(
                    _hidePassword ? Icons.visibility_off : Icons.visibility,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _confirm,
              obscureText: _hidePassword,
              decoration: _decoration('Confirm new password'),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: auth.isLoading ? null : _reset,
              child: const Text('UPDATE PASSWORD'),
            ),
          ],
          if (auth.isLoading) ...[
            const SizedBox(height: 18),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    );
  }
}
