// lib/models/app_user.dart
// Giữ nguyên signature gốc: AppUser.fromMap(String uid, Map map)
// + thêm avatarUrl (không phá code cũ)

class AppUser {
  final String uid;
  final String email;
  final String displayName;
  final String createdAt;

  // NEW: ảnh đại diện
  final String? avatarUrl;

  const AppUser({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.createdAt,
    this.avatarUrl,
  });

  factory AppUser.fromMap(String uid, Map<dynamic, dynamic> map) {
    return AppUser(
      uid: uid,
      email: (map['email'] ?? '').toString(),
      displayName: (map['displayName'] ?? '').toString(),
      createdAt: (map['createdAt'] ?? '').toString(),
      avatarUrl: map['avatarUrl']?.toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'email': email,
        'displayName': displayName,
        'createdAt': createdAt,
        if (avatarUrl != null) 'avatarUrl': avatarUrl,
      };
}
