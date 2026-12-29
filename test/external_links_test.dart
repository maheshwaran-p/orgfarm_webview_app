import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orgfarm/utils_service.dart';

void main() {
  test('WhatsApp, phone, email, SMS and UPI links open outside the app', () {
    for (final url in [
      'https://wa.me/917200497432', // the chat icon on orgfarm.store
      'https://api.whatsapp.com/send?phone=917200497432',
      'whatsapp://send?phone=917200497432',
      // the address from the ERR_UNKNOWN_URL_SCHEME screen
      'whatsapp://send/?phone=917200497432&text&type=phone_number',
      'intent://send?phone=91#Intent;scheme=whatsapp;package=com.whatsapp;end',
      'tel:+917200497432',
      'mailto:support@orgfarm.store',
      'sms:+917200497432',
      'upi://pay?pa=shop@bank&am=10',
      'gpay://upi/pay?pa=shop@bank',
      'tez://upi/pay?pa=shop@bank',
      'phonepe://pay?pa=shop@bank',
      'paytmmp://pay?pa=shop@bank',
      'credpay://upi/pay?pa=shop@bank',
      'amazonpay://upi/pay?pa=shop@bank',
      'navipay://upi/pay?pa=shop@bank',
      'intent://pay?pa=shop@bank#Intent;scheme=upi;package=com.phonepe.app;end',
    ]) {
      expect(Utils.shouldOpenExternally(url), isTrue, reason: url);
    }
  });

  test('website pages stay inside the app', () {
    for (final url in [
      'https://orgfarm.store',
      'https://orgfarm.store/cart',
      'https://orgfarm.store/search?q=wa.me',
      'https://notwhatsapp.com',
      'about:blank',
    ]) {
      expect(Utils.shouldOpenExternally(url), isFalse, reason: url);
    }
  });

  test('WhatsApp links fall back to the browser', () {
    const expected = [
      'whatsapp://send?phone=91&text=Hi%20there',
      'https://api.whatsapp.com/send?phone=91&text=Hi%20there',
    ];
    expect(Utils.externalCandidates(expected.first), expected);
    expect(
      Utils.externalCandidates('intent://send?phone=91&text=Hi%20there'
          '#Intent;scheme=whatsapp;package=com.whatsapp;end'),
      expected,
    );
  });

  test('UPI links are passed on unchanged', () {
    const upi = 'upi://pay?pa=shop@bank&am=10.00&sign=a%2fb%2B';
    expect(Utils.externalCandidates(upi), [upi]);
    expect(
      Utils.externalCandidates('intent:${upi.substring(4)}'
          '#Intent;scheme=upi;package=com.phonepe.app;end'),
      [upi],
    );
  });

  test('intent links try the app they name first, then any app', () async {
    final tried = <(String, String?)>[];
    final opened = await Utils.openExternally(
      'intent://pay?pa=shop@bank#Intent;scheme=upi;package=com.phonepe.app;end',
      launcher: (url, package) async {
        tried.add((url, package));
        return package == null;
      },
    );
    expect(opened, isTrue);
    expect(tried, [
      ('upi://pay?pa=shop@bank', 'com.phonepe.app'),
      ('upi://pay?pa=shop@bank', null),
    ]);
  });

  test('a missing app does not stop the browser fallback', () async {
    final opened = await Utils.openExternally(
      'whatsapp://send?phone=91',
      launcher: (url, package) async {
        if (url.startsWith('whatsapp:')) {
          throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
        }
        return url == 'https://api.whatsapp.com/send?phone=91';
      },
    );
    expect(opened, isTrue);
  });

  test('reports failure when no app can open the link', () async {
    expect(
      await Utils.openExternally('upi://pay?pa=shop@bank',
          launcher: (url, package) async =>
              throw PlatformException(code: 'ACTIVITY_NOT_FOUND')),
      isFalse,
    );
  });

  test('intent links use their web fallback and block unexpected types', () {
    expect(
      Utils.externalCandidates('intent://x#Intent;scheme=file;'
          'S.browser_fallback_url=https%3A%2F%2Fexample.com%2Fpay;end'),
      ['https://example.com/pay'],
    );
    expect(Utils.externalCandidates('intent://x#Intent;scheme=file;end'),
        isEmpty);
    expect(Utils.externalCandidates('intent:'), isEmpty);
  });
}
