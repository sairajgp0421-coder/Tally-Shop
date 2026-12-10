enum UserRole {
  owner,
  admin,
  staff,
  accountant,
  manager;

  String get displayName {
    switch (this) {
      case UserRole.owner:
        return 'Owner';
      case UserRole.admin:
        return 'Admin';
      case UserRole.staff:
        return 'Staff';
      case UserRole.accountant:
        return 'Accountant';
      case UserRole.manager:
        return 'Manager';
    }
  }

  String get dbValue => name.toUpperCase();

  static UserRole fromString(String value) {
    switch (value.toUpperCase()) {
      case 'OWNER':
        return UserRole.owner;
      case 'ADMIN':
        return UserRole.admin;
      case 'ACCOUNTANT':
        return UserRole.accountant;
      case 'MANAGER':
        return UserRole.manager;
      case 'STAFF':
      default:
        return UserRole.staff;
    }
  }
}

extension UserRoleExtension on UserRole {
  static UserRole fromString(String value) => UserRole.fromString(value);
}

class UserProfile {
  final String id;
  final String companyId;
  final String fullName;
  final String email;
  final UserRole role;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const UserProfile({
    required this.id,
    required this.companyId,
    required this.fullName,
    required this.email,
    required this.role,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isOwnerOrAdmin => role == UserRole.owner || role == UserRole.admin;
  bool get isStaff => role == UserRole.staff;

  /// Centralized route permission check
  bool canAccessRoute(String route) {
    if (!isActive) return false;

    // Owners and Admins have unrestricted access to all modules
    if (isOwnerOrAdmin) return true;

    // Staff restrictions
    if (isStaff) {
      // Restricted areas for Staff:
      if (route.startsWith('/accounting')) return false;
      if (route.startsWith('/gst')) return false;
      if (route.startsWith('/settings')) return false;

      // Staff allowed areas:
      if (route == '/' ||
          route == '/dashboard' ||
          route.startsWith('/transactions') ||
          route.startsWith('/masters') ||
          route.startsWith('/inventory') ||
          route.startsWith('/reports') ||
          route.startsWith('/auth')) {
        return true;
      }
      return false;
    }

    // Accountant restrictions (access to transactions, accounting, gst, reports; no system settings, migration, or maintenance)
    if (role == UserRole.accountant) {
      if (route.startsWith('/settings')) return false;
      if (route.startsWith('/migration')) return false;
      if (route.startsWith('/maintenance')) return false;
      return true;
    }

    // Default allow for dashboard / auth
    return route == '/' || route == '/dashboard' || route.startsWith('/auth');
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      companyId: json['company_id'] as String,
      fullName: json['full_name'] as String,
      email: json['email'] as String,
      role: UserRoleExtension.fromString(json['role'] as String? ?? 'STAFF'),
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company_id': companyId,
      'full_name': fullName,
      'email': email,
      'role': role.dbValue,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
