class AppUser {
  AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.universityId,
    this.userType,
    this.phone,
    this.avatarUrl,
  });

  final String id;
  final String name;
  final String email;
  final String role; // customer, store_owner, admin
  final String? universityId;
  final String? userType; // student, lecturer, staff
  final String? phone;
  final String? avatarUrl;

  String get firstName => name.split(' ').first;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.take(2).map((p) => p.isEmpty ? '' : p[0].toUpperCase()).join();
  }

  String get typeLabel => switch (userType) {
        'lecturer' => 'Lecturer',
        'staff' => 'Staff',
        'student' => 'Student',
        _ => 'Customer',
      };

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'],
        name: j['name'] ?? '',
        email: j['email'] ?? '',
        role: j['role'] ?? 'customer',
        universityId: j['university_id'],
        userType: j['user_type'],
        phone: j['phone'],
        avatarUrl: j['avatar_url'],
      );
}
