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
    this.accountStatus = "active",
    this.referralCode,
    required this.createdAt,
    required this.updatedAt,
  });

  factory UserModel.fromMap(Map<String, dynamic> map, String documentId) {
    return UserModel(
      uid: documentId,

      phone: map["phone"] ?? "",

      role: map["role"] ?? "",

      name: map.containsKey("name") ? map["name"] : "Waiter",

      profileCompleted: map["profileCompleted"] ?? false,

      accountStatus: map["accountStatus"] ?? "active",

      referralCode: map["referralCode"],

      createdAt: map["createdAt"] != null
          ? (map["createdAt"] as Timestamp).toDate()
          : DateTime.now(),

      updatedAt: map["updatedAt"] != null
          ? (map["updatedAt"] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      "uid": uid,

      "phone": phone,

      "role": role,
      "name": name,

      "profileCompleted": profileCompleted,

      "accountStatus": accountStatus,

      "createdAt": createdAt,

      "updatedAt": updatedAt,
    };
  }
}
