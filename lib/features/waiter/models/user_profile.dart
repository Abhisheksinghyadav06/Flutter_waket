class UserProfile {
  final String id;
  final String fullName;
  final String phoneNumber;
  final String avatarUrl;
  final String email;

  UserProfile({
    required this.id,
    required this.fullName,
    required this.phoneNumber,
    required this.avatarUrl,
    required this.email,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] ?? '',
      fullName: json['fullName'] ?? '',
      phoneNumber: json['phoneNumber'] ?? '',
      avatarUrl: json['avatarUrl'] ?? '',
      email: json['email'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fullName': fullName,
      'phoneNumber': phoneNumber,
      'avatarUrl': avatarUrl,
      'email': email,
    };
  }
}
