/// Authenticated driver profile returned by `/api/auth/driver/login` and `/api/auth/me`.
class DriverModel {
  final String id;
  final String name;
  final String phone;
  final String preferredLang;
  final bool isActive;
  final String nationalId;
  final String licenseNo;
  final DateTime licenseExpiry;
  final String registeredByOperatorId;

  const DriverModel({
    required this.id,
    required this.name,
    required this.phone,
    required this.preferredLang,
    required this.isActive,
    required this.nationalId,
    required this.licenseNo,
    required this.licenseExpiry,
    required this.registeredByOperatorId,
  });

  bool get isLicenseValid => licenseExpiry.isAfter(DateTime.now());

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'DR';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  DriverModel copyWith({String? preferredLang}) {
    return DriverModel(
      id: id,
      name: name,
      phone: phone,
      preferredLang: preferredLang ?? this.preferredLang,
      isActive: isActive,
      nationalId: nationalId,
      licenseNo: licenseNo,
      licenseExpiry: licenseExpiry,
      registeredByOperatorId: registeredByOperatorId,
    );
  }

  factory DriverModel.fromJson(Map<String, dynamic> json) {
    final expiryRaw = json['licenseExpiry'] as String?;
    return DriverModel(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      phone: (json['phone'] as String?) ?? '',
      preferredLang: (json['preferredLang'] as String?) ?? 'EN',
      isActive: (json['isActive'] as bool?) ?? true,
      nationalId: (json['nationalId'] as String?) ?? '',
      licenseNo: (json['licenseNo'] as String?) ?? '',
      licenseExpiry: expiryRaw != null
          ? (DateTime.tryParse(expiryRaw) ?? DateTime.now())
          : DateTime.now(),
      registeredByOperatorId: (json['registeredByOperatorId'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'phone': phone,
      'preferredLang': preferredLang,
      'isActive': isActive,
      'nationalId': nationalId,
      'licenseNo': licenseNo,
      'licenseExpiry': licenseExpiry.toUtc().toIso8601String(),
      'registeredByOperatorId': registeredByOperatorId,
    };
  }
}
