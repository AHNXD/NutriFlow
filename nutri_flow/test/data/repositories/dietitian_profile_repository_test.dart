import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/data/repositories/admin_profile_repository.dart';
import 'package:nutri_flow/data/repositories/dietitian_profile_repository.dart';
import 'package:nutri_flow/data/repositories/image_upload.dart';

import 'fake_supabase.dart';
import 'image_bytes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group("the dietitian's own profile", () {
    test('is read by owner: an admin may read every row', () async {
      final fake = fakeSupabase(
        (_) => json([
          {'id': 'p1', 'owner_id': 'u1', 'name': 'د. لينا'},
        ]),
      );
      await signInAs(fake.client, 'u1');

      final p = await DietitianProfileRepository(fake.client).fetch();

      expect(p?.name, 'د. لينا');
      final get = fake.requests.single;
      expect(get.method, 'GET');
      expect(get.url.path, '/rest/v1/dietitian_profile');
      expect(get.url.queryParameters['owner_id'], 'eq.u1');
    });

    test('signed out reads nothing', () async {
      final fake = fakeSupabase((_) => json(<Object>[]));
      expect(await DietitianProfileRepository(fake.client).fetch(), isNull);
      expect(fake.requests, isEmpty);
    });
  });

  group('the admin', () {
    test("saves a dietitian's profile as an upsert on the owner, with the "
        'owner and every field sent', () async {
      final fake = fakeSupabase(
        (r) => r.url.path.startsWith('/storage')
            ? json(<Object>[])
            : json({'id': 'p9', ...jsonDecode(r.body) as Map<String, Object?>}),
      );
      await signInAs(fake.client, 'admin');

      final saved = await AdminProfileRepository(fake.client).save(
        const DietitianProfile(
          id: '',
          ownerId: 'd1',
          name: 'د. لينا',
          clinicName: 'عيادة النخيل',
          logoUrl: 'https://x/dietitian-logo/d1/logo.png',
          photoUrl: 'https://x/dietitian-logo/d1/photo.png',
          phone: '+961 1',
          email: 'info@nakheel.clinic',
          address: 'بيروت',
        ),
      );

      final post = fake.requests.firstWhere(
        (r) => r.url.path == '/rest/v1/dietitian_profile',
      );
      expect(post.method, 'POST');
      expect(post.url.queryParameters['on_conflict'], 'owner_id');
      expect(post.headers['Prefer'], contains('resolution=merge-duplicates'));
      expect(jsonDecode(post.body), {
        'owner_id': 'd1',
        'name': 'د. لينا',
        'clinic_name': 'عيادة النخيل',
        'logo_url': 'https://x/dietitian-logo/d1/logo.png',
        'photo_url': 'https://x/dietitian-logo/d1/photo.png',
        'phone': '+961 1',
        'email': 'info@nakheel.clinic',
        'address': 'بيروت',
      });
      expect(saved.id, 'p9');
      expect(saved.clinicName, 'عيادة النخيل');
    });

    group('after a save, the images the row no longer points at', () {
      const base =
          'http://supabase.test/storage/v1/object/public/dietitian-logo';
      final listed = [
        for (final n in [
          'logo-new.png',
          'logo-old.png',
          'photo-gone.png',
          'logo.jpg',
          'logo-abandoned.png',
        ])
          {'id': n, 'name': n},
        // A folder entry: never removed.
        {'id': null, 'name': 'sub'},
      ];

      Future<List<http.Request>> saveWith({
        String? logoUrl,
        String? photoUrl,
        bool listFails = false,
      }) async {
        final fake = fakeSupabase((r) {
          if (r.url.path == '/storage/v1/object/list/dietitian-logo') {
            return listFails
                ? json({'message': 'boom'}, status: 500)
                : json(listed);
          }
          if (r.method == 'DELETE') return json(<Object>[]);
          return json({
            'id': 'p9',
            ...jsonDecode(r.body) as Map<String, Object?>,
          });
        });
        await signInAs(fake.client, 'admin');
        final saved = await AdminProfileRepository(fake.client).save(
          DietitianProfile(
            id: '',
            ownerId: 'd1',
            logoUrl: logoUrl,
            photoUrl: photoUrl,
          ),
        );
        expect(saved.logoUrl, logoUrl);
        return fake.requests;
      }

      test('are deleted: a removed photo is not left public', () async {
        final requests = await saveWith(logoUrl: '$base/d1/logo-new.png');

        final list = requests.singleWhere(
          (r) => r.url.path == '/storage/v1/object/list/dietitian-logo',
        );
        expect((jsonDecode(list.body) as Map)['prefix'], 'd1');
        final delete = requests.singleWhere((r) => r.method == 'DELETE');
        expect(delete.url.path, '/storage/v1/object/dietitian-logo');
        expect((jsonDecode(delete.body) as Map)['prefixes'], [
          'd1/logo-old.png',
          'd1/photo-gone.png',
          'd1/logo.jpg',
          'd1/logo-abandoned.png',
        ]);
      });

      test('in use are kept, a cache-buster or not', () async {
        final requests = await saveWith(
          logoUrl: '$base/d1/logo-new.png?v=2',
          photoUrl: '$base/d1/photo-gone.png',
        );
        final delete = requests.singleWhere((r) => r.method == 'DELETE');
        expect((jsonDecode(delete.body) as Map)['prefixes'], [
          'd1/logo-old.png',
          'd1/logo.jpg',
          'd1/logo-abandoned.png',
        ]);
      });

      test('are left when they cannot be listed: the save still '
          'succeeds', () async {
        final requests = await saveWith(listFails: true);
        expect(requests.where((r) => r.method == 'DELETE'), isEmpty);
      });
    });

    test('reads a profile by the dietitian it belongs to', () async {
      final fake = fakeSupabase(
        (_) => json({'id': 'p1', 'owner_id': 'd1', 'clinic_name': 'ع'}),
      );
      final p = await AdminProfileRepository(fake.client).fetchFor('d1');
      expect(p?.clinicName, 'ع');
      expect(fake.requests.single.url.queryParameters['owner_id'], 'eq.d1');
    });
  });

  group('uploadImage', () {
    List<http.Request> uploads(List<http.Request> requests) => [
      for (final r in requests)
        if (r.method == 'POST' && r.url.path.startsWith('/storage')) r,
    ];

    Future<({AdminProfileRepository repo, List<http.Request> requests})>
    signedIn({ImageCompressor? compress}) async {
      // An upload answers with its key, a removal with what it removed.
      final fake = fakeSupabase(
        (r) => r.method == 'DELETE' ? json(<Object>[]) : json({'Key': 'k'}),
      );
      await signInAs(fake.client, 'admin');
      return (
        repo: AdminProfileRepository(fake.client, compress: compress),
        requests: fake.requests,
      );
    }

    Matcher failure(ImageUploadFailureCode code) =>
        throwsA(isA<ImageUploadFailure>().having((f) => f.code, 'code', code));

    test("the compressed logo goes to the dietitian's folder as a PNG, not "
        "the admin's", () async {
      final s = await signedIn(compress: (_) async => png());

      final url = await s.repo.uploadImage('d1', jpeg(), ProfileImageKind.logo);

      final up = uploads(s.requests).single;
      expect(up.url.path, matches(_newObject('d1', 'logo', 'png')));
      expect(uploadedContentType(up.bodyBytes), 'image/png');
      expect(
        url,
        endsWith(up.url.path.replaceFirst('/object/', '/object/public/')),
      );
      // A new object, never an overwrite: an upload whose save fails or is
      // abandoned changes nothing anybody prints.
      expect(up.headers['x-upsert'], isNot('true'));
      final again = await s.repo.uploadImage(
        'd1',
        jpeg(),
        ProfileImageKind.logo,
      );
      expect(again, isNot(url));
    });

    test('the photo goes next to it, as photo-<id>.png', () async {
      final s = await signedIn(compress: (_) async => png());

      final url = await s.repo.uploadImage(
        'd1',
        jpeg(),
        ProfileImageKind.photo,
      );

      expect(
        uploads(s.requests).single.url.path,
        matches(_newObject('d1', 'photo', 'png')),
      );
      expect(url, contains('/object/public/dietitian-logo/d1/photo-'));
    });

    test('an image over 2 MB after compression is refused, '
        'and nothing is uploaded', () async {
      final s = await signedIn(
        compress: (_) async => png(size: maxImageUploadBytes + 1),
      );

      await expectLater(
        s.repo.uploadImage('d1', png(), ProfileImageKind.logo),
        failure(ImageUploadFailureCode.tooLarge),
      );
      expect(uploads(s.requests), isEmpty);
    });

    test('an original that is not an image or over 2 MB is refused when it '
        'cannot be compressed', () async {
      final s = await signedIn(compress: (_) async => throw Exception('codec'));

      await expectLater(
        s.repo.uploadImage('d1', html(), ProfileImageKind.photo),
        failure(ImageUploadFailureCode.notAnImage),
      );
      await expectLater(
        s.repo.uploadImage(
          'd1',
          png(size: maxImageUploadBytes + 1),
          ProfileImageKind.logo,
        ),
        failure(ImageUploadFailureCode.tooLarge),
      );
      expect(uploads(s.requests), isEmpty);
    });

    test('an original JPEG is sent as a JPEG, not labelled PNG', () async {
      final s = await signedIn(compress: (_) async => throw Exception('codec'));

      await s.repo.uploadImage('d1', jpeg(), ProfileImageKind.logo);

      final up = uploads(s.requests).single;
      expect(uploadedContentType(up.bodyBytes), 'image/jpeg');
      expect(up.url.path, matches(_newObject('d1', 'logo', 'jpg')));
    });
  });
}

/// The path of a new object for [kind] in [folder]: `<kind>-<uuid>.<ext>`.
RegExp _newObject(String folder, String kind, String ext) => RegExp(
  '^/storage/v1/object/dietitian-logo/$folder/$kind-'
  r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.'
  '$ext\$',
);
