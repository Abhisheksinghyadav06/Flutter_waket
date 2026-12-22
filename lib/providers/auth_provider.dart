import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../data/models/user_model.dart';
import '../data/repositories/auth_repository.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthRepository? repository})
    : _repository = repository ?? AuthRepository();

  final AuthRepository _repository;

  bool _isLoading = false;
  String? _errorMessage;
  UserModel? _currentUser;
  String _phoneNumber = '';

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  UserModel? get currentUser => _currentUser;
  String get phoneNumber => _phoneNumber;

  void _startLoading() {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
  }

  void _finishLoading() {
    _isLoading = false;
    notifyListeners();
  }

  void _setError(Object error) {
    _isLoading = false;
    _errorMessage = error is FirebaseAuthException
        ? (error.message ?? error.code)
        : error.toString().replaceFirst('Exception: ', '');
    notifyListeners();
  }

  Future<void> sendOtp(String phone, {bool forceResending = false}) async {
    _startLoading();
    try {
      _phoneNumber = _repository.normalizePhoneNumber(phone);
      await _repository.sendOTP(_phoneNumber, forceResending: forceResending);
    } catch (error) {
      _setError(error);
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> verifyOtp(String otp) async {
    _startLoading();
    try {
      final result = await _repository.verifyOTP(otp);
      final user = result.user;
      if (user == null) throw StateError('Firebase user was not returned.');
      _phoneNumber = user.phoneNumber ?? _phoneNumber;
      _currentUser = await _repository.getUserData(user.uid);
      if (_currentUser == null && user.phoneNumber != null) {
        final legacyProfile = await _repository.findUserByPhone(
          user.phoneNumber!,
        );
        if (legacyProfile != null && legacyProfile.uid != user.uid) {
          throw StateError(
            'An older WAKET profile exists under a different Firebase UID. '
            'OTP was verified, but registration was stopped to protect existing data. '
            'A UID migration check is required.',
          );
        }
        _currentUser = legacyProfile;
      }
    } catch (error) {
      _setError(error);
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<UserModel> completeRegistration({
    required String name,
    required String phone,
    required String password,
    required String role,
    required int age,
    required int experience,
    required String location,
    String businessName = '',
    String vendorReferralCode = '',
  }) async {
    _startLoading();
    try {
      await _repository.setPasswordForCurrentPhoneUser(password);
      _currentUser = await _repository.saveRegistrationProfile(
        name: name,
        phoneNumber: phone,
        role: role,
        age: age,
        experience: experience,
        location: location,
        businessName: businessName,
        vendorReferralCode: vendorReferralCode,
      );
      return _currentUser!;
    } catch (error) {
      _setError(error);
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<UserModel> loginWithPhonePassword(
    String phone,
    String password,
  ) async {
    _startLoading();
    try {
      _currentUser = await _repository.signInWithPhoneAndPassword(
        phoneNumber: phone,
        password: password,
      );
      _phoneNumber = _currentUser!.phone;
      return _currentUser!;
    } catch (error) {
      _setError(error);
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setNewPasswordAfterOtp(String newPassword) async {
    _startLoading();
    try {
      await _repository.setPasswordForCurrentPhoneUser(newPassword);
      await _repository.logout();
      _currentUser = null;
    } catch (error) {
      _setError(error);
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<UserModel?> restoreSession() async {
    try {
      final firebaseUser = _repository.currentUser;
      if (firebaseUser == null || firebaseUser.isAnonymous) {
        _currentUser = null;
        return null;
      }

      _currentUser = await _repository.getUserData(firebaseUser.uid);
      if (_currentUser == null) {
        _currentUser = await _repository.findUserByPhone(
          firebaseUser.phoneNumber ?? '',
        );
      }

      if (_currentUser == null || _currentUser!.uid != firebaseUser.uid) {
        _currentUser = null;
        return null;
      }

      final role = _currentUser!.role.toLowerCase();
      if (role != 'vendor' && role != 'waiter') {
        _currentUser = null;
        return null;
      }
      if (_currentUser!.accountStatus.toLowerCase() != 'active') {
        _currentUser = null;
        return null;
      }
      return _currentUser;
    } catch (error) {
      debugPrint('Session restore failed: $error');
      _currentUser = null;
      return null;
    } finally {
      notifyListeners();
    }
  }

  /// Kept for compatibility with older screens.
  Future<void> checkAuthStatus() async {
    await restoreSession();
  }

  /// Kept for compatibility with older screens.
  Future<bool> selectRole(
    String role, {
    String? vendorReferralCode,
    String waiterName = '',
    int waiterExperience = 0,
  }) async {
    final user = _repository.currentUser;
    if (user == null) return false;

    _startLoading();
    try {
      await _repository.saveUserRole(
        user.uid,
        user.phoneNumber ?? _phoneNumber,
        role,
      );
      _currentUser = await _repository.getUserData(user.uid);
      return true;
    } catch (error) {
      _setError(error);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    _startLoading();
    try {
      await _repository.logout();
      _currentUser = null;
      _phoneNumber = '';
    } catch (error) {
      _setError(error);
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
