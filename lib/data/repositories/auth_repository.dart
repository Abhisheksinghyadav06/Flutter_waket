import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';

class AuthRepository {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? _verificationId;

  // 1. Send OTP (Completely safe from SMS auto-read broadcast crashes)
  Future<void> sendOTP(String phoneNumber, Function(String) onCodeSent) async {
    print("========== SEND OTP ==========");
    print("Phone: $phoneNumber");

    _verificationId = null;
    final completer = Completer<void>();

    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      timeout: const Duration(seconds: 60),

      // Auto-resolution ko safely handle karein taaki background broadcast crash na ho
      verificationCompleted: (PhoneAuthCredential credential) async {
        print("verificationCompleted (Ignored to prevent auto-read crash)");
      },

      verificationFailed: (FirebaseAuthException e) {
        print("verificationFailed");
        print("Code : ${e.code}");
        print("Message : ${e.message}");

        if (!completer.isCompleted) {
          completer.completeError(
            Exception(e.message ?? "OTP verification failed"),
          );
        }
      },

      codeSent: (String verificationId, int? resendToken) {
        print("codeSent");
        print("Verification ID : $verificationId");

        _verificationId = verificationId;
        onCodeSent(verificationId);

        if (!completer.isCompleted) {
          completer.complete();
        }
      },

      codeAutoRetrievalTimeout: (String verificationId) {
        print("timeout / auto-retrieval finished");
        _verificationId = verificationId;

        if (!completer.isCompleted) {
          try {
            completer.complete();
          } catch (_) {}
        }
      },
    );

    return completer.future;
  }

  // 2. Verify OTP
  Future<UserCredential> verifyOTP(String otp) async {
    if (_verificationId == null) throw Exception("Verification ID is null");

    PhoneAuthCredential credential = PhoneAuthProvider.credential(
      verificationId: _verificationId!,
      smsCode: otp,
    );
    return await _auth.signInWithCredential(credential);
  }

  // 3. Save Role
  Future<void> saveUserRole(String uid, String phone, String role) async {
    final userDoc = _firestore.collection('users').doc(uid);
    final docSnapshot = await userDoc.get();
    final updatedAt = DateTime.now();

    if (!docSnapshot.exists) {
      UserModel newUser = UserModel(
        uid: uid,
        phone: phone,
        name: "",
        role: role,
        referralCode: role == 'vendor' ? _vendorReferralCode(uid) : null,
        createdAt: updatedAt,
        updatedAt: updatedAt,
      );
      await userDoc.set(newUser.toMap());
    } else {
      final Map<String, dynamic> updateData = {
        'phone': phone,
        'role': role,
        'profileCompleted': true,
        'accountStatus': 'active',
        'updatedAt': updatedAt,
      };
      if (role == 'vendor') {
        updateData['referralCode'] = _vendorReferralCode(uid);
      }
      await userDoc.set(updateData, SetOptions(merge: true));
    }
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
      if (candidate.data()['role'] == 'vendor') {
        vendor = candidate;
        break;
      }
    }

    if (vendor == null) {
      throw Exception('Enter a valid vendor referral code.');
    }

    final vendorId = vendor.id;
    final teamMember = _firestore
        .collection('vendor_waiters')
        .doc('${vendorId}_$waiterId');

    await teamMember.set({
      'vendorId': vendorId,
      'waiterId': waiterId,
      'waiterName': waiterName,
      'phone': phone,
      'experience': experience,
      'joinedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  String _vendorReferralCode(String uid) {
    return 'WAKET-${uid.substring(0, 6).toUpperCase()}';
  }

  // 4. Fetch User Data
  Future<UserModel?> getUserData(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    if (doc.exists) {
      return UserModel.fromMap(doc.data()!, doc.id);
    }
    return null;
  }

  /// Find a user document by phone number. Returns first match or null.
  Future<UserModel?> findUserByPhone(String phone) async {
    final query = await _firestore
        .collection('users')
        .where('phone', isEqualTo: phone)
        .limit(1)
        .get();

    if (query.docs.isNotEmpty) {
      final doc = query.docs.first;
      return UserModel.fromMap(doc.data(), doc.id);
    }
    return null;
  }

  // 5. Logout
  Future<void> logout() async {
    await _auth.signOut();
    _verificationId = null;
  }
}
