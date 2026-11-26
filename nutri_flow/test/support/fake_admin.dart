import 'dart:typed_data';

import 'package:nutri_flow/core/models/app_settings.dart';
import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/data/repositories/admin_profile_repository.dart';
import 'package:nutri_flow/data/repositories/image_upload.dart';
import 'package:nutri_flow/data/repositories/list_page.dart';
import 'package:nutri_flow/services/admin_service.dart';

import 'fake_data.dart' show FakeBehaviour;

/// The admin area without a server.
class FakeAdminService implements AdminService {
  /// [behaviour] makes every read slow, hanging or failing; with
  /// [empty] there are no dietitians, packages, shared foods or history,
  /// and no support contact is set.
  FakeAdminService({
    this.behaviour = const FakeBehaviour(),
    this.empty = false,
  }) {
    if (empty) {
      packageRows.clear();
      foods.clear();
      profiles.clear();
      settings = const AppSettings();
      return;
    }
    final now = DateTime.now();
    dietitianRows.addAll([
      DietitianSummary(
        id: 'd1',
        email: 'lina@clinic.io',
        fullName: 'د. لينا مراد',
        endsAt: now.add(const Duration(days: 120)),
        daysLeft: 120,
        standing: Standing.active,
      ),
      DietitianSummary(
        id: 'd2',
        email: 'omar@clinic.io',
        fullName: 'د. عمر حداد',
        endsAt: now.add(const Duration(days: 4)),
        daysLeft: 4,
        standing: Standing.expiring,
      ),
      DietitianSummary(
        id: 'd3',
        email: 'rana@clinic.io',
        fullName: 'رنا سليمان',
        endsAt: now.subtract(const Duration(days: 9)),
        standing: Standing.expired,
      ),
      const DietitianSummary(
        id: 'd4',
        email: 'sara@clinic.io',
        fullName: 'سارة خوري',
        mustChangePassword: true,
      ),
    ]);
  }

  final FakeBehaviour behaviour;
  final bool empty;

  final dietitianRows = <DietitianSummary>[];
  final packageRows = <Package>[
    const Package(id: 'p1', name: 'شهري', durationDays: 30, price: 25),
    const Package(id: 'p2', name: 'سنوي', durationDays: 365, price: 250),
    const Package(id: 'p3', name: 'قديم', durationDays: 90, active: false),
  ];
  final usedPackages = {'p1'};
  final foods = <SharedFood>[
    const SharedFood(id: 'f1', name: 'خبز عربي', ownerName: 'مسؤول النظام'),
    const SharedFood(id: 'f2', name: 'لبنة', ownerName: 'د. عمر حداد'),
  ];
  final calls = <String>[];
  bool failCreateWithTaken = false;

  /// Clinic profiles by dietitian id. Lina has one; the others none yet.
  final profiles = <String, DietitianProfile>{
    'd1': const DietitianProfile(
      id: 'pr1',
      ownerId: 'd1',
      name: 'د. لينا مراد',
      clinicName: 'عيادة النخيل للتغذية',
      phone: '+961 1 234 567',
      email: 'info@nakheel.clinic',
      address: 'بيروت، الحمرا',
    ),
  };

  /// Every profile saved, in order.
  final savedProfiles = <DietitianProfile>[];

  /// Every image that passed the checks and was uploaded.
  final profileUploads =
      <({String dietitianId, ProfileImageKind kind, Uint8List bytes})>[];

  /// Make every profile save fail with this code.
  AdminFailureCode? failProfileSave;

  /// The app settings as the "server" has them.
  AppSettings settings = const AppSettings(
    supportPhone: '+961 1 234 567',
    supportEmail: 'support@nutriflow.app',
    supportWebsite: 'https://nutriflow.app',
  );

  /// Every app settings save that reached the "server", in order.
  final savedSettings = <AppSettings>[];

  /// Make every app settings save fail with this code.
  AdminFailureCode? failSettingsSave;

  @override
  Future<AdminOverview> overview() async {
    await behaviour.gate();
    return _overview();
  }

  AdminOverview _overview() => AdminOverview(
    active: dietitianRows
        .where(
          (d) =>
              d.standing == Standing.active || d.standing == Standing.expiring,
        )
        .length,
    expiring: dietitianRows
        .where((d) => d.standing == Standing.expiring)
        .length,
    expired: dietitianRows.where((d) => d.standing == Standing.expired).length,
    never: dietitianRows.where((d) => d.standing == Standing.none).length,
    disabled: dietitianRows
        .where((d) => d.standing == Standing.disabled)
        .length,
  );

  @override
  Future<DietitianPage> dietitians({
    String search = '',
    Standing? standing,
    int page = 0,
    int pageSize = 50,
  }) async {
    await behaviour.gate();
    calls.add('list:$search:${standing?.name}');
    final rows = [
      for (final d in dietitianRows)
        if ((standing == null || d.standing == standing) &&
            (search.isEmpty ||
                d.fullName.contains(search) ||
                d.email.contains(search)))
          d,
    ];
    return DietitianPage(rows, rows.length);
  }

  @override
  Future<NewAccount> createDietitian({
    required String email,
    required String fullName,
    String? phone,
  }) async {
    if (failCreateWithTaken) {
      throw const AdminFailure(AdminFailureCode.emailTaken);
    }
    calls.add('create:$email');
    final d = DietitianSummary(
      id: 'd${dietitianRows.length + 1}',
      email: email,
      fullName: fullName,
      phone: phone,
      mustChangePassword: true,
    );
    dietitianRows.add(d);
    return NewAccount(summary: d, temporaryPassword: 'Tmp7kQx9vWm2Pz');
  }

  @override
  Future<void> setDisabled(String id, {required bool disabled}) async {
    calls.add('${disabled ? 'disable' : 'enable'}:$id');
    final i = dietitianRows.indexWhere((d) => d.id == id);
    final d = dietitianRows[i];
    dietitianRows[i] = DietitianSummary(
      id: d.id,
      email: d.email,
      fullName: d.fullName,
      disabled: disabled,
      endsAt: d.endsAt,
      daysLeft: d.daysLeft,
      standing: disabled ? Standing.disabled : Standing.active,
    );
  }

  @override
  Future<String> resetPassword(String id) async {
    calls.add('reset:$id');
    return 'Nw4rTmpPass8x';
  }

  @override
  Future<List<Subscription>> history(String dietitianId) async {
    await behaviour.gate();
    return [
      if (!empty)
        Subscription(
          id: 's1',
          startsAt: DateTime(2026),
          endsAt: DateTime(2026, 2),
          packageName: 'شهري',
          price: 25,
          currency: 'USD',
        ),
    ];
  }

  @override
  Future<Subscription> activate(String dietitianId, String packageId) async {
    calls.add('activate:$dietitianId:$packageId');
    final p = packageRows.firstWhere((p) => p.id == packageId);
    final now = DateTime.now();
    return Subscription(
      id: 'new',
      startsAt: now,
      endsAt: now.add(Duration(days: p.durationDays)),
      packageName: p.name,
    );
  }

  @override
  Future<List<Package>> packages() async {
    await behaviour.gate();
    return List.of(packageRows);
  }

  @override
  Future<Package> savePackage(Package p) async {
    calls.add('save:${p.name}:${p.durationDays}:${p.active}');
    final saved = Package(
      id: p.id ?? 'p${packageRows.length + 1}',
      name: p.name,
      durationDays: p.durationDays,
      price: p.price,
      currency: p.currency,
      active: p.active,
    );
    packageRows.removeWhere((x) => x.id == saved.id);
    packageRows.add(saved);
    return saved;
  }

  @override
  Future<void> deletePackage(String id) async {
    if (usedPackages.contains(id)) {
      throw const AdminFailure(AdminFailureCode.packageInUse);
    }
    calls.add('delete-package:$id');
    packageRows.removeWhere((p) => p.id == id);
  }

  @override
  Future<ListPage<SharedFood>> sharedFoods({
    String query = '',
    int page = 0,
    int pageSize = 100,
  }) async {
    await behaviour.gate();
    final matches = [
      for (final f in foods)
        if (query.isEmpty || f.name.contains(query)) f,
    ];
    return ListPage(
      matches.skip(page * pageSize).take(pageSize).toList(),
      matches.length,
    );
  }

  @override
  Future<void> setFoodHidden(String id, {required bool hidden}) async =>
      calls.add('${hidden ? 'hide' : 'show'}:$id');

  @override
  Future<void> deleteFood(String id) async {
    calls.add('delete-food:$id');
    foods.removeWhere((f) => f.id == id);
  }

  @override
  Future<DietitianProfile?> profile(String dietitianId) async {
    await behaviour.gate();
    return profiles[dietitianId];
  }

  @override
  Future<DietitianProfile> saveProfile(DietitianProfile profile) async {
    if (failProfileSave case final code?) throw AdminFailure(code);
    // The failing fakes: the server refuses the save (its longest text).
    if (behaviour.fail) throw const AdminFailure(AdminFailureCode.forbidden);
    final owner = profile.ownerId!;
    final stored = DietitianProfile(
      id: profiles[owner]?.id ?? 'pr-$owner',
      ownerId: owner,
      name: profile.name,
      clinicName: profile.clinicName,
      logoUrl: profile.logoUrl,
      photoUrl: profile.photoUrl,
      phone: profile.phone,
      email: profile.email,
      address: profile.address,
    );
    savedProfiles.add(stored);
    calls.add('save-profile:$owner');
    return profiles[owner] = stored;
  }

  /// The same checks as the real upload (type from the bytes, at most
  /// 2 MB), before anything is "uploaded".
  @override
  Future<String> uploadProfileImage(
    String dietitianId,
    Uint8List bytes,
    ProfileImageKind kind,
  ) async {
    final image = checkImageUpload(bytes);
    profileUploads.add((
      dietitianId: dietitianId,
      kind: kind,
      bytes: image.bytes,
    ));
    return 'https://example.test/storage/v1/object/public/dietitian-logo/'
        '$dietitianId/${kind.name}-${profileUploads.length}.png';
  }

  @override
  Future<AppSettings> appSettings() async {
    await behaviour.gate();
    return settings;
  }

  /// Refuses what the database's checks refuse (23514, invalidRequest).
  @override
  Future<AppSettings> saveAppSettings(AppSettings next) async {
    if (failSettingsSave case final code?) throw AdminFailure(code);
    // The failing fakes: the server refuses the save.
    if (behaviour.fail) throw const AdminFailure(AdminFailureCode.forbidden);
    final stored = AppSettings.fromMap(next.toMap());
    if (!AppSettings.phoneIsValid(stored.supportPhone) ||
        !AppSettings.emailIsValid(stored.supportEmail) ||
        !AppSettings.websiteIsValid(stored.supportWebsite)) {
      throw const AdminFailure(AdminFailureCode.invalidRequest);
    }
    calls.add('save-settings');
    savedSettings.add(stored);
    return settings = stored;
  }
}
