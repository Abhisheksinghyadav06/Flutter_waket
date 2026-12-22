import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_model.dart';

class AuthRepository {
  AuthRepository({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  String? _verificationId;
  int? _resendToken;
  String? _pendingPhone;

  User? get currentUser => _auth.currentUser;

  /// Accepts an Indian 10-digit number, 0-prefixed number, or E.164 number.
  /// The app currently assumes India (+91) for 10-digit input.
  String normalizePhoneNumber(String input) {
    final raw = input.trim();
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');

    if (raw.startsWith('+')) {
      if (digits.length < 10 || digits.length > 15) {
        throw const FormatException(
          'Enter a valid international phone number.',
        );
      }
      return '+$digits';
    }

    if (digits.length == 10) return '+91$digits';
    if (digits.length == 11 && digits.startsWith('0')) {
      return '+91${digits.substring(1)}';
    }
    if (digits.length == 12 && digits.startsWith('91')) return '+$digits';

    throw const FormatException(
      'Enter a valid 10-digit Indian mobile number or a number with country code.',
    );
  }

  String nationalNumber(String e164Phone) {
    if (e164Phone.startsWith('+91') && e164Phone.length == 13) {
      return e164Phone.substring(3);
    }
    return e164Phone.replaceAll(RegExp(r'[^0-9]'), '');
  }

  /// Internal Firebase email alias. Users still enter their mobile number.
  /// Never use this alias for sending email or as a user-facing email address.
  String loginEmailForPhone(String phone) {
    final digits = normalizePhoneNumber(
      phone,
    ).replaceAll(RegExp(r'[^0-9]'), '');
    return 'phone_$digits@users.waket.app';
  }

  Future<void> sendOTP(
    String phoneNumber, {
    bool forceResending = false,
  }) async {
    final normalized = normalizePhoneNumber(phoneNumber);
    _pendingPhone = normalized;
    _verificationId = null;

    final completer = Completer<void>();

    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: normalized,
        timeout: const Duration(seconds: 60),
        forceResendingToken: forceResending ? _resendToken : null,
        verificationCompleted: (PhoneAuthCredential credential) {
          // Keep manual OTP entry as the registration UX.
          // Firebase may still auto-resolve on supported Android devices.
        },
        verificationFailed: (FirebaseAuthException error) {
          if (!completer.isCompleted) {
            completer.completeError(error);
          }
        },
        codeSent: (String verificationId, int? resendToken) {
          _verificationId = verificationId;
          _resendToken = resendToken;
          if (!completer.isCompleted) completer.complete();
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          _verificationId = verificationId;
          // Usually codeSent has already completed this future.
        },
      );
    } catch (error) {
      if (!completer.isCompleted) completer.completeError(error);
    }

    return completer.future;
  }

  Future<UserCredential> verifyOTP(String otp) async {
    final verificationId = _verificationId;
    final phone = _pendingPhone;

    if (verificationId == null || phone == null) {
      throw StateError('OTP session expired. Please request a new OTP.');
    }
    if (otp.trim().length != 6) {
      throw const FormatException('Enter the 6-digit OTP.');
    }

    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: otp.trim(),
    );

    final signedInUser = _auth.currentUser;

    try {
      if (signedInUser != null && signedInUser.isAnonymous) {
        // Preserve the anonymous UID and all documents already owned by it.
        return await signedInUser.linkWithCredential(credential);
      }

      if (signedInUser != null &&
          signedInUser.phoneNumber == phone &&
          signedInUser.providerData.any((p) => p.providerId == 'phone')) {
        return await signedInUser.reauthenticateWithCredential(credential);
      }

      return await _auth.signInWithCredential(credential);
    } on FirebaseAuthException catch (error) {
      if (error.code == 'credential-already-in-use') {
        throw FirebaseAuthException(
          code: error.code,
          message:
              'This phone number is already linked to another Firebase account. Do not create another profile; the existing account needs a UID/data migration check.',
        );
      }
      rethrow;
    }
  }

  Future<void> setPasswordForCurrentPhoneUser(String password) async {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      throw StateError('Verify your mobile number before setting a password.');
    }

    final phone = user.phoneNumber ?? _pendingPhone;
    if (phone == null) {
      throw StateError('Verified phone number is missing from this account.');
    }

    final expectedEmail = loginEmailForPhone(phone);
    final passwordProvider = user.providerData
        .where((provider) => provider.providerId == 'password')
        .toList();

    if (passwordProvider.isNotEmpty) {
      final linkedEmail = (passwordProvider.first.email ?? '').toLowerCase();
      if (linkedEmail != expectedEmail.toLowerCase()) {
        throw StateError(
          'This Firebase account already has a different email/password credential. A safe account migration is required before phone/password login can be enabled.',
        );
      }
      await user.updatePassword(password);
    } else {
      final emailCredential = EmailAuthProvider.credential(
        email: expectedEmail,
        password: password,
      );
      await user.linkWithCredential(emailCredential);
    }

    await _auth.currentUser?.reload();
  }

  Future<UserModel> signInWithPhoneAndPassword({
    required String phoneNumber,
    required String password,
  }) async {
    final phone = normalizePhoneNumber(phoneNumber);
    final email = loginEmailForPhone(phone);

    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = result.user;
      if (user == null) throw StateError('Firebase did not return a user.');

      var profile = await getUserData(user.uid);
      profile ??= await findUserByPhone(phone);

      if (profile == null) {
        await _auth.signOut();
        throw StateError(
          'Authentication succeeded, but the WAKET profile was not found. Contact support before creating another account.',
        );
      }

      if (profile.uid != user.uid) {
        await _auth.signOut();
        throw StateError(
          'A profile for this phone number exists under a different UID. A safe data migration is required; no existing data was changed.',
        );
      }

      if (profile.accountStatus.toLowerCase() != 'active') {
        await _auth.signOut();
        throw StateError('This account is not active. Contact WAKET support.');
      }

      if (profile.role != 'vendor' && profile.role != 'waiter') {
        await _auth.signOut();
        throw StateError(
          'Your account role is missing. Contact WAKET support.',
        );
      }

      return profile;
    } on FirebaseAuthException catch (error) {
      if (error.code == 'user-not-found' ||
          error.code == 'wrong-password' ||
          error.code == 'invalid-credential' ||
          error.code == 'invalid-login-credentials') {
        throw FirebaseAuthException(
          code: 'invalid-credentials',
          message: 'Incorrect mobile number or password.',
        );
      }
      rethrow;
    }
  }

  Future<UserModel> saveRegistrationProfile({
    required String name,
    required String phoneNumber,
    required String role,
    required int age,
    required int experience,
    required String location,
    String businessName = '',
    String vendorReferralCode = '',
  }) async {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      throw StateError('Complete OTP verification before registration.');
    }

    final phone = normalizePhoneNumber(phoneNumber);
    if (user.phoneNumber != phone) {
      throw StateError(
        'The verified mobile number does not match the registration number.',
      );
    }

    final users = _firestore.collection('users');
    final userRef = users.doc(user.uid);
    final existingSnapshot = await userRef.get();

    if (!existingSnapshot.exists) {
      final legacyProfile = await _findProfileDocumentByPhone(phone);
      if (legacyProfile != null && legacyProfile.id != user.uid) {
        throw StateError(
          'An older WAKET profile already exists for this number under a different UID (${legacyProfile.id}). Registration was stopped to protect existing events, attendance and transactions.',
        );
      }
    }

    final existing = existingSnapshot.data() ?? <String, dynamic>{};
    final existingRole = (existing['role'] ?? '').toString().toLowerCase();
    final selectedRole = existingRole.isNotEmpty ? existingRole : role;

    if (selectedRole != 'vendor' && selectedRole != 'waiter') {
      throw StateError('Select Vendor or Waiter.');
    }

    final now = FieldValue.serverTimestamp();
    final referralCode = selectedRole == 'vendor'
        ? ((existing['referralCode'] ?? '').toString().isNotEmpty
              ? existing['referralCode'].toString()
              : _vendorReferralCode(user.uid))
        : null;

    final data = <String, dynamic>{
      'uid': user.uid,
      'phone': phone,
      'mobileNumber': nationalNumber(phone),
      'userId': nationalNumber(phone),
      'name': (existing['name'] ?? '').toString().isNotEmpty
          ? existing['name']
          : name.trim(),
      'age': existing['age'] ?? age,
      'experience': existing['experience'] ?? experience,
      'location': (existing['location'] ?? '').toString().isNotEmpty
          ? existing['location']
          : location.trim(),
      'role': selectedRole,
      'businessName': (existing['businessName'] ?? '').toString().isNotEmpty
          ? existing['businessName']
          : (selectedRole == 'vendor' ? businessName.trim() : null),
      'vendorReferralCode':
          (existing['vendorReferralCode'] ?? '').toString().isNotEmpty
          ? existing['vendorReferralCode']
          : (selectedRole == 'waiter' && vendorReferralCode.trim().isNotEmpty
                ? vendorReferralCode.trim().toUpperCase()
                : null),
      'profileCompleted': true,
      'accountStatus': existing['accountStatus'] ?? 'active',
      'updatedAt': now,
      if (!existingSnapshot.exists) 'createdAt': now,
      if (referralCode != null) 'referralCode': referralCode,
    };

    await userRef.set(data, SetOptions(merge: true));

    if (selectedRole == 'waiter' && vendorReferralCode.trim().isNotEmpty) {
      await addWaiterToVendorTeam(
        waiterId: user.uid,
        waiterName: name.trim(),
        phone: phone,
        experience: experience,
        referralCode: vendorReferralCode,
      );
    }

    final saved = await userRef.get();
    return UserModel.fromMap(saved.data()!, saved.id);
  }

  Future<void> addWaiterToVendorTeam({
    required String waiterId,
    required String waiterName,
    required String phone,
    required int experience,
    required String referralCode,
  }) async {
    final normalizedCode = referralCode.trim().toUpperCase();
    final vendorQuery = await _firestore
        .collection('users')
        .where('referralCode', isEqualTo: normalizedCode)
        .get();

    QueryDocumentSnapshot<Map<String, dynamic>>? vendor;
    for (final candidate in vendorQuery.docs) {
      if ((candidate.data()['role'] ?? '').toString().toLowerCase() ==
          'vendor') {
        vendor = candidate;
        break;
      }
    }

    if (vendor == null) {
      throw StateError('Enter a valid Vendor referral code.');
    }

    await _firestore
        .collection('vendor_waiters')
        .doc('${vendor.id}_$waiterId')
        .set({
          'vendorId': vendor.id,
          'waiterId': waiterId,
          'waiterName': waiterName,
          'phone': phone,
          'experience': experience,
          'joinedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
  }

  String _vendorReferralCode(String uid) {
    final prefix = uid.length >= 6 ? uid.substring(0, 6) : uid;
    return 'WAKET-${prefix.toUpperCase()}';
  }

  Future<UserModel?> getUserData(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    if (!doc.exists || doc.data() == null) return null;
    return UserModel.fromMap(doc.data()!, doc.id);
  }

  Future<UserModel?> findUserByPhone(String phone) async {
    final doc = await _findProfileDocumentByPhone(normalizePhoneNumber(phone));
    if (doc == null || doc.data() == null) return null;
    return UserModel.fromMap(doc.data()!, doc.id);
  }

  Future<DocumentSnapshot<Map<String, dynamic>>?> _findProfileDocumentByPhone(
    String phone,
  ) async {
    final normalized = normalizePhoneNumber(phone);
    final national = nationalNumber(normalized);
    final found = <String, DocumentSnapshot<Map<String, dynamic>>>{};

    for (final field in ['phone', 'mobileNumber', 'userId']) {
      for (final value in {normalized, national}) {
        final query = await _firestore
            .collection('users')
            .where(field, isEqualTo: value)
            .limit(3)
            .get();
        for (final doc in query.docs) {
          found[doc.id] = doc;
        }
      }
    }

    if (found.length > 1) {
      throw StateError(
        'Multiple WAKET profiles use this mobile number. Contact support for safe account reconciliation.',
      );
    }
    return found.values.isEmpty ? null : found.values.first;
  }

  /// Backward-compatible method for any older provider call.
  Future<void> saveUserRole(String uid, String phone, String role) async {
    final userRef = _firestore.collection('users').doc(uid);
    await userRef.set({
      'uid': uid,
      'phone': phone,
      'role': role,
      'profileCompleted': true,
      'accountStatus': 'active',
      'updatedAt': FieldValue.serverTimestamp(),
      if (role == 'vendor') 'referralCode': _vendorReferralCode(uid),
    }, SetOptions(merge: true));
  }

  Future<void> logout() async {
    await _auth.signOut();
    _verificationId = null;
    _pendingPhone = null;
  }
}
