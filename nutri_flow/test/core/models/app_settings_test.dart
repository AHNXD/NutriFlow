import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/app_settings.dart';

void main() {
  test('blank values read and write as null', () {
    final s = AppSettings.fromMap({
      'support_phone': '  ',
      'support_email': '',
      'support_website': null,
    });
    expect(s.supportPhone, isNull);
    expect(s.supportEmail, isNull);
    expect(s.supportWebsite, isNull);
    expect(s.isEmpty, isTrue);
    expect(s.toMap(), {
      'support_phone': null,
      'support_email': null,
      'support_website': null,
    });
    expect(AppSettings.fromMap(const {}).isEmpty, isTrue);
  });

  test('a stored row reads back trimmed', () {
    final s = AppSettings.fromMap({
      'support_phone': ' +961 1 234 567 ',
      'support_email': 'support@nutriflow.app',
      'support_website': 'https://nutriflow.app',
    });
    expect(s.supportPhone, '+961 1 234 567');
    expect(s.isEmpty, isFalse);
    expect(s.toMap(), {
      'support_phone': '+961 1 234 567',
      'support_email': 'support@nutriflow.app',
      'support_website': 'https://nutriflow.app',
    });
  });

  test('what the admin typed is stored as the database keeps it', () {
    final s = AppSettings.fromForm(
      phone: ' ٠٩٦١ ١ ٢٣٤ ٥٦٧ ',
      email: ' support@nutriflow.app ',
      website: 'HTTPS://NutriFlow.app/Help',
    );
    expect(s.supportPhone, '0961 1 234 567');
    expect(s.supportEmail, 'support@nutriflow.app');
    // Only the scheme changes case: the path is the site's.
    expect(s.supportWebsite, 'https://NutriFlow.app/Help');
    final blank = AppSettings.fromForm(phone: ' ', email: '', website: '  ');
    expect(blank.isEmpty, isTrue);
  });

  test('a number pasted with invisible characters is saved clean', () {
    // From a contact card or a chat: no-break and narrow spaces, direction
    // marks and isolates around the digits.
    const pasted = '\u2066+966\u00A011\u202F234\u00A05678\u2069\u200E';
    final s = AppSettings.fromForm(phone: pasted, email: '', website: '');
    expect(s.supportPhone, '+966 11 234 5678');
    expect(AppSettings.phoneIsValid(s.supportPhone), isTrue);
    expect(AppSettings.normalPhone('\u200F\u200E'), isNull);
  });

  test('a phone needs three digits', () {
    for (final bad in ['---', '( )', '+ - .', '1-2']) {
      expect(AppSettings.phoneIsValid(bad), isFalse, reason: bad);
    }
  });

  test('the rules are the database checks', () {
    for (final ok in [null, '+961 1 234 567', '(01) 234-567', '123', '1.2.3']) {
      expect(AppSettings.phoneIsValid(ok), isTrue, reason: '$ok');
    }
    for (final bad in ['12', 'call us', '+961#1', '1' * 41, '١٢٣']) {
      expect(AppSettings.phoneIsValid(bad), isFalse, reason: bad);
    }
    expect(AppSettings.emailIsValid(null), isTrue);
    expect(AppSettings.emailIsValid('a@b.io'), isTrue);
    expect(AppSettings.emailIsValid('not-an-email'), isFalse);
    expect(AppSettings.emailIsValid('a b@c.io'), isFalse);
    expect(
      AppSettings.emailIsValid('${'a' * 116}@b.io'),
      isFalse,
      reason: 'over 120 characters',
    );
    expect(AppSettings.websiteIsValid(null), isTrue);
    expect(AppSettings.websiteIsValid('https://nutriflow.app'), isTrue);
    expect(AppSettings.websiteIsValid('http://x'), isTrue);
    expect(AppSettings.websiteIsValid('nutriflow.app'), isFalse);
    expect(AppSettings.websiteIsValid('https://'), isFalse);
    expect(AppSettings.websiteIsValid('https://my site.app'), isFalse);
    expect(AppSettings.websiteIsValid('ftp://nutriflow.app'), isFalse);
    expect(
      AppSettings.websiteIsValid('https://${'a' * 113}'),
      isFalse,
      reason: 'over 120 characters',
    );
  });
}
