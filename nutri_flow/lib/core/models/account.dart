/// Who is signed in: the caller's own `accounts` row.
enum AccountRole {
  admin,
  dietitian;

  static AccountRole parse(String value) => switch (value) {
    'admin' => AccountRole.admin,
    _ => AccountRole.dietitian,
  };
}

class Account {
  const Account({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.phone,
    this.disabled = false,
    this.mustChangePassword = false,
  });

  final String id;
  final String email;
  final String fullName;
  final String? phone;
  final AccountRole role;
  final bool disabled;
  final bool mustChangePassword;

  bool get isAdmin => role == AccountRole.admin;

  factory Account.fromMap(Map<String, dynamic> m) => Account(
    id: m['id'] as String,
    email: m['email'] as String? ?? '',
    fullName: m['full_name'] as String? ?? '',
    phone: m['phone'] as String?,
    role: AccountRole.parse(m['role'] as String? ?? ''),
    disabled: m['disabled'] as bool? ?? false,
    mustChangePassword: m['must_change_password'] as bool? ?? false,
  );

  Account copyWith({bool? mustChangePassword}) => Account(
    id: id,
    email: email,
    fullName: fullName,
    phone: phone,
    role: role,
    disabled: disabled,
    mustChangePassword: mustChangePassword ?? this.mustChangePassword,
  );
}
