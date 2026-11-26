import 'package:nutri_flow/core/text/ascii_digits.dart';

/// App-wide settings the administrator keeps on the server (one row,
/// `public.app_settings`). The support contact prints in the footer of
/// every exported PDF, next to the app's logo and name; without a phone
/// number the footer carries the logo and name only.
///
/// Only the admin reads or writes the row (RLS); the PDF service reads it
/// with its own key. Every value is optional: an empty one is null.
class AppSettings {
  const AppSettings({
    this.supportPhone,
    this.supportEmail,
    this.supportWebsite,
  });

  /// The row as the server sends it. Blank values read as null.
  factory AppSettings.fromMap(Map<String, dynamic> map) => AppSettings(
    supportPhone: _text(map['support_phone']),
    supportEmail: _text(map['support_email']),
    supportWebsite: _text(map['support_website']),
  );

  /// What the admin typed, as the server stores it: trimmed, blank as
  /// null, the phone's Arabic-Indic digits as Latin ones and the web
  /// address's scheme in lower case.
  factory AppSettings.fromForm({
    required String phone,
    required String email,
    required String website,
  }) => AppSettings(
    supportPhone: normalPhone(phone),
    supportEmail: _text(email),
    supportWebsite: normalWebsite(website),
  );

  /// The same rules as the database's checks on `app_settings` (migration
  /// 20261120120000_app_settings): a write that breaks one is refused
  /// there too (23514).
  static final phoneShape = RegExp(r'^[0-9 +().-]{3,40}$');
  static final emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final websiteShape = RegExp(r'^https?://[^\s]+$');

  /// The longest email or web address the database keeps: the PDF
  /// footer has room for no more.
  static const maxLength = 120;

  final String? supportPhone;
  final String? supportEmail;
  final String? supportWebsite;

  /// Nothing set: the PDF footer shows the logo and name only.
  bool get isEmpty =>
      supportPhone == null && supportEmail == null && supportWebsite == null;

  /// The writable columns. A null clears the value.
  Map<String, dynamic> toMap() => {
    'support_phone': _text(supportPhone),
    'support_email': _text(supportEmail),
    'support_website': _text(supportWebsite),
  };

  /// [input] trimmed with Latin digits; null when blank. A number copied
  /// from a contact card or a chat often carries invisible characters: a
  /// no-break or narrow space reads as a space, and the direction marks
  /// and isolates around it are dropped, so the number that looks right
  /// is the one that is saved.
  static String? normalPhone(String input) =>
      _text(asciiDigits(input).replaceAll(_spaces, ' ').replaceAll(_marks, ''));

  static final _spaces = RegExp('[\u00A0\u2007\u2009\u202F]');
  static final _marks = RegExp(
    '[\u061C\u200E\u200F\u202A-\u202E\u2066-\u2069\uFEFF]',
  );

  /// [input] trimmed with its scheme in lower case ("HTTPS://" is
  /// "https://"); null when blank.
  static String? normalWebsite(String input) {
    final text = _text(input);
    if (text == null) return null;
    return text.replaceFirstMapped(
      RegExp('^https?://', caseSensitive: false),
      (m) => m[0]!.toLowerCase(),
    );
  }

  /// Whether the phone, email and website read as the database requires
  /// (a null is always fine).
  /// The phone also needs three digits (the database's shape alone takes
  /// "---"), like the dietitian's number on the admin's profile sheet.
  static bool phoneIsValid(String? phone) =>
      phone == null ||
      (phoneShape.hasMatch(phone) &&
          RegExp('[0-9]').allMatches(phone).length >= 3);

  static bool emailIsValid(String? email) =>
      email == null ||
      (email.length <= maxLength && emailShape.hasMatch(email));

  static bool websiteIsValid(String? website) =>
      website == null ||
      (website.length <= maxLength && websiteShape.hasMatch(website));

  static String? _text(Object? value) => switch (value) {
    final String s when s.trim().isNotEmpty => s.trim(),
    _ => null,
  };

  @override
  String toString() =>
      'AppSettings(phone: $supportPhone, email: $supportEmail, '
      'website: $supportWebsite)';
}
