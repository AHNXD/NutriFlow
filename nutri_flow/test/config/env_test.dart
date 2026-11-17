import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/config/env.dart';

void main() {
  test('a service URL without a host is not configured', () {
    // `PDF_SERVICE_URL=https://` (a half-filled build setting) used to
    // count as configured and send tokens nowhere.
    expect(Env.isServiceUrlSecure('https://'), isFalse);
    expect(Env.isServiceUrlSecure('https:'), isFalse);
    expect(Env.isServiceUrlSecure('pdf.example.com'), isFalse);
    expect(Env.isServiceUrlSecure('https://pdf.example.com/'), isTrue);
  });
}
