enum AppRole { customer, manager, admin, unknown }

class AppUser {
  const AppUser({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.profileImage,
    required this.profileImagePublicId,
    required this.role,
    required this.assignedBarbershopId,
    required this.isActive,
  });

  final String uid;
  final String fullName;
  final String email;
  final String phone;
  final String profileImage;
  final String profileImagePublicId;
  final AppRole role;
  final String? assignedBarbershopId;
  final bool isActive;

  factory AppUser.fromMap(String uid, Map<String, dynamic> data) {
    return AppUser(
      uid: uid,
      fullName: data['fullName'] as String? ?? '',
      email: data['email'] as String? ?? '',
      phone: data['phone'] as String? ?? '',
      profileImage: data['profileImage'] as String? ?? '',
      profileImagePublicId: data['profileImagePublicId'] as String? ?? '',
      role: _parseRole(data['role']),
      assignedBarbershopId: data['assignedBarbershopId'] as String?,
      isActive: data['status'] == 'active',
    );
  }

  static AppRole _parseRole(Object? value) {
    switch (value) {
      case 'customer':
        return AppRole.customer;
      case 'manager':
        return AppRole.manager;
      case 'admin':
        return AppRole.admin;
      default:
        return AppRole.unknown;
    }
  }
}
