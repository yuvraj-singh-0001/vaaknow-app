class AppUser {
  final String id;
  final String firstName;
  final String lastName;
  final String emailOrPhone;
  final String avatar;
  final String bio;
  final String workplace;
  final String education;
  final String location;
  final String hometown;
  final String role; // 'student' | 'parent'
  final String gender;
  final bool isPublicProfile;
  final bool isVerified;
  final bool isOnline;
  final String? lastSeen;
  final String? createdAt;
  final String status; // 'self' | 'friends' | 'request_sent' | 'request_received' | 'none'

  const AppUser({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.emailOrPhone = '',
    this.avatar = '',
    this.bio = '',
    this.workplace = '',
    this.education = '',
    this.location = '',
    this.hometown = '',
    this.role = 'student',
    this.gender = '',
    this.isPublicProfile = false,
    this.isVerified = false,
    this.isOnline = false,
    this.lastSeen,
    this.createdAt,
    this.status = 'none',
  });

  String get fullName {
    final combined = '$firstName $lastName'.trim();
    return combined.isEmpty ? 'Vaaknow User' : combined;
  }

  bool get isParent => role == 'parent';

  bool get showVerified =>
      isVerified || id == '6a59dbe1d7d3d61365e278cb';

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final rawName = (json['name'] ?? '').toString().trim();
    final parts = rawName.isNotEmpty ? rawName.split(RegExp(r'\s+')) : <String>[];
    final first = (json['firstName'] ?? (parts.isNotEmpty ? parts.first : '')).toString();
    final last = (json['lastName'] ?? (parts.length > 1 ? parts.sublist(1).join(' ') : '')).toString();

    return AppUser(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      firstName: first,
      lastName: last,
      emailOrPhone: (json['emailOrPhone'] ?? '').toString(),
      avatar: (json['avatar'] ?? '').toString(),
      bio: (json['bio'] ?? '').toString(),
      workplace: (json['workplace'] ?? '').toString(),
      education: (json['education'] ?? '').toString(),
      location: (json['location'] ?? '').toString(),
      hometown: (json['hometown'] ?? '').toString(),
      role: (json['role'] ?? 'student').toString(),
      gender: (json['gender'] ?? '').toString(),
      isPublicProfile: json['isPublicProfile'] == true,
      isVerified: json['isVerified'] == true,
      isOnline: json['isOnline'] == true,
      lastSeen: json['lastSeen']?.toString(),
      createdAt: json['createdAt']?.toString(),
      status: (json['status'] ?? 'none').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'firstName': firstName,
        'lastName': lastName,
        'emailOrPhone': emailOrPhone,
        'avatar': avatar,
        'bio': bio,
        'workplace': workplace,
        'education': education,
        'location': location,
        'hometown': hometown,
        'role': role,
        'gender': gender,
        'isPublicProfile': isPublicProfile,
        'isVerified': isVerified,
        'isOnline': isOnline,
        'lastSeen': lastSeen,
        'createdAt': createdAt,
        'status': status,
      };

  AppUser copyWith({
    String? avatar,
    String? bio,
    String? workplace,
    String? education,
    String? location,
    String? hometown,
    bool? isPublicProfile,
    bool? isVerified,
    bool? isOnline,
    String? lastSeen,
    String? status,
  }) {
    return AppUser(
      id: id,
      firstName: firstName,
      lastName: lastName,
      emailOrPhone: emailOrPhone,
      avatar: avatar ?? this.avatar,
      bio: bio ?? this.bio,
      workplace: workplace ?? this.workplace,
      education: education ?? this.education,
      location: location ?? this.location,
      hometown: hometown ?? this.hometown,
      role: role,
      gender: gender,
      isPublicProfile: isPublicProfile ?? this.isPublicProfile,
      isVerified: isVerified ?? this.isVerified,
      isOnline: isOnline ?? this.isOnline,
      lastSeen: lastSeen ?? this.lastSeen,
      createdAt: createdAt,
      status: status ?? this.status,
    );
  }
}
