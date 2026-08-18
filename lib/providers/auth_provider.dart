import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../data/repositories/auth_repository.dart';
import '../data/models/user_model.dart';

class AuthProvider with ChangeNotifier {
  final AuthRepository _authRepository = AuthRepository();

  bool _isLoading = false;
  String? _errorMessage;
  UserModel? _currentUser;
  String _phoneNumber = '';

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  UserModel? get currentUser => _currentUser;
  String get phoneNumber => _phoneNumber;

  // 1. Initiate Phone Login
  Future<void> loginWithPhone(String phone, VoidCallback onCodeSent) async {
    _setLoading(true);
    _phoneNumber = phone;

    try {
      await _authRepository.sendOTP(phone, (String verificationId) {
        _setLoading(false);
        onCodeSent();
      });
    } catch (e) {
      _setError(e.toString());
    }
  }

  // 2. Verify OTP
  Future<bool> verifyOTP(String otp) async {
    _setLoading(true);
    try {
      UserCredential credential = await _authRepository.verifyOTP(otp);

      if (credential.user != null) {
        // A Firestore profile is optional for newly verified users. Do not
        // treat a profile-read failure as an OTP verification failure.
        try {
          _currentUser = await _authRepository.getUserData(
            credential.user!.uid,
          );
          // If user document not found by UID, try to locate by phone number
          if (_currentUser == null && _phoneNumber.isNotEmpty) {
            final byPhone = await _authRepository.findUserByPhone(_phoneNumber);
            if (byPhone != null) {
              _currentUser = byPhone;
            }
          }
        } catch (e) {
          debugPrint('Unable to load user profile: $e');
          _currentUser = null;
        }
        _setLoading(false);
        return true;
      }
      _setLoading(false);
      return false;
    } on FirebaseAuthException catch (e) {
      _setError(e.message ?? 'Invalid OTP. Please try again.');
      return false;
    } catch (e) {
      // Friendly message when verification flow never established a session id
      final msg = e.toString();
      if (msg.contains('Verification ID is null') ||
          msg.contains('verification id is null')) {
        _setError('No verification session found. Please request a new code.');
      } else {
        _setError(msg);
      }
      return false;
    }
  }

  // Check if user is already authenticated
  Future<void> checkAuthStatus() async {
    _setLoading(true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        _currentUser = await _authRepository.getUserData(user.uid);
        if (_currentUser == null && user.phoneNumber != null) {
          _currentUser = await _authRepository.findUserByPhone(
            user.phoneNumber!,
          );
        }
      } else {
        _currentUser = null;
      }
      _setLoading(false);
    } catch (e) {
      debugPrint('Error checking auth status: $e');
      _setLoading(false);
      _currentUser = null;
    }
  }

  // 3. Save Role
  Future<bool> selectRole(
    String role, {
    String? vendorReferralCode,
    String waiterName = '',
    int waiterExperience = 0,
  }) async {
    _setLoading(true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // Fallback to Firebase user phone if _phoneNumber was cleared/empty
        final phoneToSave = _phoneNumber.isNotEmpty
            ? _phoneNumber
            : (user.phoneNumber ?? '');

        await _authRepository.saveUserRole(user.uid, phoneToSave, role);

        if (role == 'waiter' &&
            vendorReferralCode != null &&
            vendorReferralCode.trim().isNotEmpty) {
          await _authRepository.addWaiterToVendorTeam(
            waiterId: user.uid,
            waiterName: waiterName,
            phone: phoneToSave,
            experience: waiterExperience,
            referralCode: vendorReferralCode,
          );
        }
        _currentUser = await _authRepository.getUserData(user.uid);
      }
      _setLoading(false);
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    }
  }

  // Logout the user
  Future<void> logout() async {
    _setLoading(true);
    try {
      await _authRepository.logout();
      _currentUser = null;
      _phoneNumber = '';
      _setLoading(false);
    } catch (e) {
      _setError('Failed to logout: ${e.toString()}');
    }
  }

  void _setLoading(bool value) {
    _isLoading = value;
    if (value) _errorMessage = null;
    notifyListeners();
  }

  void _setError(String message) {
    _isLoading = false;
    _errorMessage = message;
    notifyListeners();
  }
}
