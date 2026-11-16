class DietitianProfile {
  final String id;
  final String? name;
  final String? logoUrl;

  /// Clinic contact, printed on the PDF (migration
  /// 20261114140000_clinic_contact). Saved separately through
  /// `DietitianProfileRepository.saveContact`, so [toInsertMap] stays valid on
  /// a database without these columns.
  final String? phone;
  final String? email;
  final String? address;

  const DietitianProfile({
    required this.id,
    this.name,
    this.logoUrl,
    this.phone,
    this.email,
    this.address,
  });

  factory DietitianProfile.fromMap(Map<String, dynamic> map) =>
      DietitianProfile(
        id: map['id'] as String,
        name: map['name'] as String?,
        logoUrl: map['logo_url'] as String?,
        phone: map['phone'] as String?,
        email: map['email'] as String?,
        address: map['address'] as String?,
      );

  Map<String, dynamic> toInsertMap() => {'name': name, 'logo_url': logoUrl};

  Map<String, dynamic> toContactMap() => {
    'phone': phone,
    'email': email,
    'address': address,
  };
}
