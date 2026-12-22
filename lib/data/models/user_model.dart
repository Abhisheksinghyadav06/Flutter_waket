import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String phone;
  final String role;
  final String name;
  final bool profileCompleted;
  final String accountStatus;
  final String? referralCode;
  final DateTime createdAt;
  final DateTime updatedAt;

  UserModel({
    required this.uid,
    required this.phone,
    required this.role,
    required this.name,
    this.profileCompleted = false,
    this.accountStatus = 'active',
    this.referralCode,
    required this.createdAt,
    required this.updatedAt,
  });

  static DateTime _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.now();
  }

  factory UserModel.fromMap(Map<String, dynamic> map, String documentId) {
    return UserModel(
      uid: (map['uid'] ?? documentId).toString(),
      phone: (map['phone'] ?? map['mobileNumber'] ?? map['userId'] ?? '')
          .toString(),
      role: (map['role'] ?? '').toString().toLowerCase(),
      name: (map['name'] ?? '').toString(),
      profileCompleted: map['profileCompleted'] == true,
      accountStatus: (map['accountStatus'] ?? 'active').toString(),
      referralCode: map['referralCode']?.toString(),
      createdAt: _readDate(map['createdAt']),
      updatedAt: _readDate(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'phone': phone,
      'role': role,
      'name': name,
      'profileCompleted': profileCompleted,
      'accountStatus': accountStatus,
      if (referralCode != null) 'referralCode': referralCode,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }
}
