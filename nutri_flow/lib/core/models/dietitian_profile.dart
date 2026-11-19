/// The clinic profile printed on every PDF a dietitian exports: their
/// name (the signature), the clinic's name, logo and contact, and their
/// photo. One row per dietitian account (`owner_id`).
///
/// Managed by the administrator only (migration
/// 20261120100000_profile_admin_only): a dietitian reads their row, and
/// the database refuses any write of these columns from them (403).
class DietitianProfile {
  const DietitianProfile({
    required this.id,
    this.ownerId,
    this.name,
    this.clinicName,
    this.logoUrl,
    this.photoUrl,
    this.phone,
    this.email,
    this.address,
  });

  factory DietitianProfile.fromMap(Map<String, dynamic> map) =>
      DietitianProfile(
        id: map['id'] as String,
        ownerId: map['owner_id'] as String?,
        name: map['name'] as String?,
        clinicName: map['clinic_name'] as String?,
        logoUrl: map['logo_url'] as String?,
        photoUrl: map['photo_url'] as String?,
        phone: map['phone'] as String?,
        email: map['email'] as String?,
        address: map['address'] as String?,
      );

  /// Empty for a profile not saved yet.
  final String id;

  /// The dietitian account the profile belongs to.
  final String? ownerId;

  /// The dietitian's own name: the signature on the PDF.
  final String? name;

  /// The clinic's name, printed on the cover and in the footer.
  final String? clinicName;
  final String? logoUrl;
  final String? photoUrl;
  final String? phone;
  final String? email;
  final String? address;

  /// Every managed column, with the owner set explicitly: the admin writes
  /// another account's row, so the database default (the caller) would be
  /// wrong.
  Map<String, dynamic> toAdminMap() => {
    'owner_id': ownerId,
    'name': name,
    'clinic_name': clinicName,
    'logo_url': logoUrl,
    'photo_url': photoUrl,
    'phone': phone,
    'email': email,
    'address': address,
  };
}
