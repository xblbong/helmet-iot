class UserProfile {
  String name;
  int age;
  String gender;
  String scalpType; // Normal, Berminyak (Oily), Kering (Dry), Kombinasi, Sensitif
  String hairType;  // Lurus, Bergelombang, Keriting, Sangat Keriting
  String ridingFrequency; // Harian (ojek/kurir), Mingguan, Sesekali
  double avgDurationHours; // average hours per day

  UserProfile({
    required this.name,
    required this.age,
    required this.gender,
    required this.scalpType,
    required this.hairType,
    required this.ridingFrequency,
    required this.avgDurationHours,
  });

  factory UserProfile.defaultProfile() {
    return UserProfile(
      name: 'Rider Baru',
      age: 25,
      gender: 'Laki-laki',
      scalpType: 'Berminyak',
      hairType: 'Lurus',
      ridingFrequency: 'Harian',
      avgDurationHours: 4.0,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      name: json['name'] ?? '',
      age: json['age'] ?? 25,
      gender: json['gender'] ?? 'Laki-laki',
      scalpType: json['scalpType'] ?? 'Normal',
      hairType: json['hairType'] ?? 'Lurus',
      ridingFrequency: json['ridingFrequency'] ?? 'Harian',
      avgDurationHours: (json['avgDurationHours'] as num?)?.toDouble() ?? 1.0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'age': age,
      'gender': gender,
      'scalpType': scalpType,
      'hairType': hairType,
      'ridingFrequency': ridingFrequency,
      'avgDurationHours': avgDurationHours,
    };
  }
}
