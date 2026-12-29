import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orgfarm/back_handler.dart';

void main() {
  late int wentBack;
  late int closed;

  Future<void> pumpApp(WidgetTester tester, {required bool canGoBack}) async {
    wentBack = 0;
    closed = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') closed++;
        return null;
      },
    );
    await tester.pumpWidget(MaterialApp(
      home: BackHandler(
        canGoBack: () async => canGoBack,
        goBack: () async => wentBack++,
        child: const Text('page'),
      ),
    ));
  }

  Future<void> pressBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  group('RedirectSkipper', () {
    const cashfree = 'https://api.cashfree.com/pg/view/sessions/checkout';
    const checkout = 'https://orgfarm.store/checkouts/cn/abc/en-in';
    const used = 'https://orgfarm.store/checkouts/sessions/clone?x=1';
    final start = DateTime(2026);
    DateTime at(int seconds) => start.add(Duration(seconds: seconds));

    test('never interferes with going forward to pay', () {
      final skipper = RedirectSkipper();
      expect(skipper.pageStarted(checkout), isFalse);
      expect(skipper.redirecting(used), isFalse);
      expect(skipper.pageStarted(cashfree), isFalse);
    });

    test('skips the Cashfree page, then a used checkout', () {
      final skipper = RedirectSkipper()..wentBack(now: at(0));
      expect(skipper.pageStarted(cashfree, now: at(1)), isTrue);
      expect(skipper.pageStarted(checkout, now: at(2)), isFalse);
      expect(skipper.redirecting(used, now: at(3)), isTrue);
      expect(skipper.pageStarted('https://orgfarm.store/cart', now: at(4)),
          isFalse);
    });

    test('allows paying again after going back', () {
      final skipper = RedirectSkipper()..wentBack(now: at(0));
      expect(skipper.pageStarted(checkout, now: at(1)), isFalse);
      expect(skipper.redirecting(used, now: at(20)), isFalse);
      expect(skipper.pageStarted(cashfree, now: at(21)), isFalse);
    });

    test('ignores an old Back press', () {
      final skipper = RedirectSkipper()..wentBack(now: at(0));
      expect(skipper.pageStarted(cashfree, now: at(60)), isFalse);
    });
  });

  testWidgets('back goes to the previous web page', (tester) async {
    await pumpApp(tester, canGoBack: true);
    await pressBack(tester);
    expect(wentBack, 1);
    expect(closed, 0);
    expect(find.text('Exit App'), findsNothing);
  });

  testWidgets('back on the first page asks before closing', (tester) async {
    await pumpApp(tester, canGoBack: false);
    await pressBack(tester);
    expect(find.text('Exit App'), findsOneWidget);
    expect(closed, 0);

    await tester.tap(find.text('No'));
    await tester.pumpAndSettle();
    expect(find.text('Exit App'), findsNothing);
    expect(closed, 0);

    await pressBack(tester);
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();
    expect(closed, 1);
  });

  testWidgets('back closes the exit question without closing the app',
      (tester) async {
    await pumpApp(tester, canGoBack: false);
    await pressBack(tester);
    await pressBack(tester);
    expect(find.text('Exit App'), findsNothing);
    expect(closed, 0);
  });
}
