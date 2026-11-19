/// Packages, subscriptions and where a dietitian stands.
library;

DateTime? _date(Object? v) =>
    v == null ? null : DateTime.parse(v as String).toLocal();

double _num(Object? v) => v == null ? 0 : (v as num).toDouble();

class Package {
  const Package({
    required this.name,
    required this.durationDays,
    this.id,
    this.price = 0,
    this.currency = 'USD',
    this.features = const ['all'],
    this.active = true,
  });

  factory Package.fromMap(Map<String, dynamic> m) => Package(
    id: m['id'] as String?,
    name: m['name'] as String? ?? '',
    durationDays: (m['duration_days'] as num?)?.toInt() ?? 0,
    price: _num(m['price']),
    currency: m['currency'] as String? ?? 'USD',
    features: [for (final f in (m['features'] as List? ?? const [])) '$f'],
    active: m['active'] as bool? ?? true,
  );

  final String? id;
  final String name;
  final int durationDays;
  final double price;
  final String currency;

  /// `['all']` = everything.
  final List<String> features;
  final bool active;

  bool get unlocksEverything => features.contains('all');

  Map<String, dynamic> toMap() => {
    'name': name.trim(),
    'duration_days': durationDays,
    'price': price,
    'currency': currency,
    'features': features,
    'active': active,
  };

  Package copyWith({bool? active}) => Package(
    id: id,
    name: name,
    durationDays: durationDays,
    price: price,
    currency: currency,
    features: features,
    active: active ?? this.active,
  );
}

class Subscription {
  const Subscription({
    required this.id,
    required this.startsAt,
    required this.endsAt,
    this.packageName,
    this.price,
    this.currency,
    this.status = 'active',
    this.createdAt,
  });

  factory Subscription.fromMap(Map<String, dynamic> m) => Subscription(
    id: m['id'] as String,
    startsAt: _date(m['starts_at'])!,
    endsAt: _date(m['ends_at'])!,
    packageName: m['package_name'] as String?,
    price: m['price'] == null ? null : _num(m['price']),
    currency: m['currency'] as String?,
    status: m['status'] as String? ?? 'active',
    createdAt: _date(m['created_at']),
  );

  final String id;
  final DateTime startsAt;
  final DateTime endsAt;
  final String? packageName;
  final double? price;
  final String? currency;
  final String status;
  final DateTime? createdAt;

  bool runningAt(DateTime now) =>
      status == 'active' && !startsAt.isAfter(now) && endsAt.isAfter(now);

  bool upcomingAt(DateTime now) => status == 'active' && startsAt.isAfter(now);
}

class AdminContact {
  const AdminContact({required this.name, this.email, this.phone});
  final String name;
  final String? email;
  final String? phone;

  static AdminContact? fromMap(Object? m) {
    if (m is! Map) return null;
    return AdminContact(
      name: m['name'] as String? ?? '',
      email: m['email'] as String?,
      phone: m['phone'] as String?,
    );
  }
}

/// my_status(): enough to choose between the app, the warning banner and
/// the "subscription expired" screen.
class SubscriptionStatus {
  const SubscriptionStatus({
    required this.active,
    this.endsAt,
    this.daysLeft = 0,
    this.currentPackage,
    this.adminContact,
  });

  factory SubscriptionStatus.fromMap(Map<String, dynamic> m) =>
      SubscriptionStatus(
        active: m['active'] as bool? ?? false,
        endsAt: _date(m['ends_at']),
        daysLeft: (m['days_left'] as num?)?.toInt() ?? 0,
        currentPackage: m['current_package'] as String?,
        adminContact: AdminContact.fromMap(m['admin_contact']),
      );

  final bool active;
  final DateTime? endsAt;
  final int daysLeft;
  final String? currentPackage;
  final AdminContact? adminContact;

  /// The last week: warn, every launch, until renewed.
  bool get endingSoon => active && daysLeft <= 7;
}

enum Standing {
  active,
  expiring,
  expired,
  none,
  disabled;

  static Standing parse(String? v) => Standing.values.firstWhere(
    (s) => s.name == v,
    orElse: () => Standing.none,
  );
}

/// A row of the admin's dietitian list.
class DietitianSummary {
  const DietitianSummary({
    required this.id,
    required this.email,
    required this.fullName,
    this.phone,
    this.disabled = false,
    this.mustChangePassword = false,
    this.endsAt,
    this.daysLeft = 0,
    this.standing = Standing.none,
  });

  factory DietitianSummary.fromMap(Map<String, dynamic> m) => DietitianSummary(
    id: m['id'] as String,
    email: m['email'] as String? ?? '',
    fullName: m['full_name'] as String? ?? '',
    phone: m['phone'] as String?,
    disabled: m['disabled'] as bool? ?? false,
    mustChangePassword: m['must_change_password'] as bool? ?? false,
    endsAt: _date(m['ends_at']),
    daysLeft: (m['days_left'] as num?)?.toInt() ?? 0,
    standing: Standing.parse(m['status'] as String?),
  );

  final String id;
  final String email;
  final String fullName;
  final String? phone;
  final bool disabled;
  final bool mustChangePassword;
  final DateTime? endsAt;
  final int daysLeft;
  final Standing standing;
}

class DietitianPage {
  const DietitianPage(this.items, this.total);
  final List<DietitianSummary> items;
  final int total;
}

class AdminOverview {
  const AdminOverview({
    this.active = 0,
    this.expiring = 0,
    this.expired = 0,
    this.never = 0,
    this.disabled = 0,
  });

  factory AdminOverview.fromMap(Map<String, dynamic> m) {
    int n(String k) => (m[k] as num?)?.toInt() ?? 0;
    return AdminOverview(
      active: n('active'),
      expiring: n('expiring'),
      expired: n('expired'),
      never: n('never'),
      disabled: n('disabled'),
    );
  }

  final int active;
  final int expiring;
  final int expired;
  final int never;
  final int disabled;

  /// No dietitian account exists at all.
  bool get isEmpty =>
      active == 0 &&
      expiring == 0 &&
      expired == 0 &&
      never == 0 &&
      disabled == 0;
}

/// A food other dietitians can see, for moderation.
class SharedFood {
  const SharedFood({
    required this.id,
    required this.name,
    this.ownerName,
    this.householdMeasure,
    this.hidden = false,
  });

  factory SharedFood.fromMap(Map<String, dynamic> m) => SharedFood(
    id: m['id'] as String,
    name: m['name'] as String? ?? '',
    ownerName: (m['owner'] as Map?)?['full_name'] as String?,
    householdMeasure: m['household_measure'] as String?,
    hidden: m['hidden'] as bool? ?? false,
  );

  final String id;
  final String name;
  final String? ownerName;
  final String? householdMeasure;
  final bool hidden;
}

/// A new account and the temporary password, shown once.
class NewAccount {
  const NewAccount({required this.summary, required this.temporaryPassword});
  final DietitianSummary summary;
  final String temporaryPassword;
}
