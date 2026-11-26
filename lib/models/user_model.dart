// lib/models/user_model.dart

import 'package:flutter/foundation.dart';

enum UserRole { admin, player, treasurer, president, coach, secretary }

// 🟢 EXTENSION SUR L'ENUM : Libellés UI
extension UserRoleExtension on UserRole {
  /// Libellé court en majuscules pour les titres de tableaux de bord (ex: "ESPACE JOUEUR")
  String get label {
    switch (this) {
      case UserRole.admin:
        return 'ADMINISTRATEUR';
      case UserRole.president:
        return 'PRÉSIDENT';
      case UserRole.secretary:
        return 'SECRÉTAIRE';
      case UserRole.coach:
        return 'ENTRAÎNEUR';
      case UserRole.treasurer:
        return 'TRÉSORIER';
      case UserRole.player:
      default:
        return 'JOUEUR';
    }
  }

  /// Libellé complet avec fonction/titre dans le club
  String get title {
    switch (this) {
      case UserRole.admin:
        return 'Capitaine / Admin';
      case UserRole.treasurer:
        return 'Trésorier';
      case UserRole.president:
        return 'Président';
      case UserRole.secretary:
        return 'Secrétaire Général';
      case UserRole.coach:
        return 'Coach / Entraîneur';
      case UserRole.player:
      default:
        return 'Joueur VSM PK11';
    }
  }
}

class UserModel {
  final int id;
  final String fullName;
  final String? email;
  final String phone;
  final String? photoUrl;
  final String? position;
  final int? jerseyNumber;
  final UserRole role;
  final String status; // 'active', 'pending', 'rejected', 'suspended'
  final bool isActive;

  // Champs dynamiques relatifs aux feuilles de match / présences
  String attendanceStatus; // 'present', 'late', 'absent'
  bool isStarter;

  UserModel({
    required this.id,
    required this.fullName,
    this.email,
    required this.phone,
    this.photoUrl,
    this.position,
    this.jerseyNumber,
    required this.role,
    this.status = 'pending',
    this.isActive = false,
    this.attendanceStatus = 'absent',
    this.isStarter = false,
  });

  // 🟢 GETTERS UI & RÔLES
  String get roleName => role.name;
  String get roleTitle => role.title;
  String get roleLabel => role.label;

  // 🟢 COPYWITH
  UserModel copyWith({
    int? id,
    String? fullName,
    String? email,
    String? phone,
    String? photoUrl,
    String? position,
    int? jerseyNumber,
    UserRole? role,
    String? status,
    bool? isActive,
    String? attendanceStatus,
    bool? isStarter,
  }) {
    return UserModel(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      photoUrl: photoUrl ?? this.photoUrl,
      position: position ?? this.position,
      jerseyNumber: jerseyNumber ?? this.jerseyNumber,
      role: role ?? this.role,
      status: status ?? this.status,
      isActive: isActive ?? this.isActive,
      attendanceStatus: attendanceStatus ?? this.attendanceStatus,
      isStarter: isStarter ?? this.isStarter,
    );
  }

  // 🟢 DESERIALISATION : Parsing du JSON Laravel
  factory UserModel.fromJson(Map<String, dynamic> json) {
    final parsedStatus = (json['status'] ?? 'pending').toString();
    final parsedIsActive =
        json['is_active'] == true ||
        json['is_active'] == 1 ||
        parsedStatus.toLowerCase() == 'active';

    return UserModel(
      id: json['id'] is int
          ? json['id']
          : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      fullName: json['name'] ?? json['full_name'] ?? json['fullName'] ?? '',
      email: json['email']?.toString(),
      phone: (json['phone'] ?? json['telephone'] ?? '').toString(),
      photoUrl: (json['photo_url'] ?? json['avatar'] ?? json['photo'])
          ?.toString(),
      position: json['position']?.toString(),
      jerseyNumber: json['jersey_number'] != null
          ? int.tryParse(json['jersey_number'].toString())
          : (json['number'] != null
                ? int.tryParse(json['number'].toString())
                : null),
      role: _roleFromString(json['role']?.toString() ?? 'player'),
      status: parsedStatus,
      isActive: parsedIsActive,
      attendanceStatus:
          (json['attendance']?['status'] ??
                  json['attendance_status'] ??
                  'absent')
              .toString(),
      isStarter:
          json['is_starter'] == true ||
          json['attendance']?['is_starter'] == true,
    );
  }

  // 🟢 SERIALISATION : Map JSON vers l'API Laravel
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': fullName,
      'email': email,
      'phone': phone,
      'photo_url': photoUrl,
      'position': position,
      'jersey_number': jerseyNumber,
      'role': role.name,
      'status': status,
      'is_active': isActive,
      'attendance_status': attendanceStatus,
      'is_starter': isStarter,
    };
  }

  // Helper de conversion chaîne API -> UserRole enum
  static UserRole _roleFromString(String roleStr) {
    final String cleanRole = roleStr.toLowerCase().trim();

    switch (cleanRole) {
      case 'admin':
        return UserRole.admin;
      case 'treasurer':
      case 'tresorier':
      case 'trésorier':
        return UserRole.treasurer;
      case 'president':
      case 'président':
        return UserRole.president;
      case 'secretary':
      case 'secretaire':
      case 'secrétaire':
        return UserRole.secretary;
      case 'coach':
      case 'entraineur':
      case 'entraîneur':
      case 'encadreur':
        return UserRole.coach;
      case 'player':
      case 'joueur':
      default:
        return UserRole.player;
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserModel &&
        other.id == id &&
        other.fullName == fullName &&
        other.email == email &&
        other.phone == phone &&
        other.photoUrl == photoUrl &&
        other.position == position &&
        other.jerseyNumber == jerseyNumber &&
        other.role == role &&
        other.status == status &&
        other.isActive == isActive &&
        other.attendanceStatus == attendanceStatus &&
        other.isStarter == isStarter;
  }

  @override
  int get hashCode => Object.hash(
    id,
    fullName,
    email,
    phone,
    photoUrl,
    position,
    jerseyNumber,
    role,
    status,
    isActive,
    attendanceStatus,
    isStarter,
  );

  @override
  String toString() {
    return 'UserModel(id: $id, fullName: $fullName, role: ${role.name}, status: $status)';
  }
}
