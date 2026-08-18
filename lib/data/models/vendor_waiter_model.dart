import 'package:cloud_firestore/cloud_firestore.dart';

class VendorWaiterModel {
  final String id;
  final String vendorId;
  final String waiterId;
  final String waiterName;
  final String phone;
  final int experience;
  final DateTime joinedAt;
  final String status;

  VendorWaiterModel({
    required this.id,
    required this.vendorId,
    required this.waiterId,
    required this.waiterName,
    required this.phone,
    required this.experience,
    required this.joinedAt,
    required this.status,
  });

  factory VendorWaiterModel.fromMap(
    Map<String, dynamic> map,
    String documentId,
  ) {
    return VendorWaiterModel(
      id: documentId,
      vendorId: map['vendorId'] ?? '',
      waiterId: map['waiterId'] ?? '',
      waiterName: map['waiterName'] ?? '',
      phone: map['phone'] ?? '',
      experience: map['experience'] ?? 0,
      joinedAt: (map['joinedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: map['status'] ?? 'active',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      "vendorId": vendorId,
      "waiterId": waiterId,
      "waiterName": waiterName,
      "phone": phone,
      "experience": experience,
      "joinedAt": Timestamp.fromDate(joinedAt),
      "status": status,
    };
  }
}
