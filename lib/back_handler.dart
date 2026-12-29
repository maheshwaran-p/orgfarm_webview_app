import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

/// Makes the phone's back button go to the previous web page. On the first
/// page, it asks before closing the app.
class BackHandler extends StatelessWidget {
  final Future<bool> Function() canGoBack;
  final Future<void> Function() goBack;
  final Widget child;

  const BackHandler({
    super.key,
    required this.canGoBack,
    required this.goBack,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Never close straight away: _onBack decides what to do. Android 16
      // needs to know this before the back button is pressed.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack(context);
      },
      child: child,
    );
  }

  Future<void> _onBack(BuildContext context) async {
    if (await canGoBack()) {
      await goBack();
      return;
    }
    if (!context.mounted) return;

    final exit = await showCupertinoDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Exit App'),
        content: const Text('Are you sure you want to exit the app?'),
        actions: [
          CupertinoDialogAction(
            child: const Text('No'),
            onPressed: () => Navigator.of(context).pop(false),
          ),
          CupertinoDialogAction(
            child: const Text('Yes'),
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (exit == true) await SystemNavigator.pop();
  }
}

/// Some checkout pages immediately send the customer forward again, so Back
/// would never get past them. This spots them while going back, so the app can
/// skip them. Going forward to pay is never affected.
///
/// - Cashfree opens its payment page through a hidden page.
/// - Shopify replaces a checkout that was already used for a payment attempt.
class RedirectSkipper {
  DateTime? _wentBackAt;
  DateTime? _landedAt;

  /// Call when the customer goes back.
  void wentBack({DateTime? now}) => _wentBackAt = now ?? DateTime.now();

  /// Call when a page starts loading. Returns true to go back once more.
  bool pageStarted(String url, {DateTime? now}) {
    now ??= DateTime.now();
    final goingBack = _within(_wentBackAt, now, const Duration(seconds: 10));
    if (goingBack && _isCashfreeRedirect(url)) {
      _wentBackAt = now;
      return true;
    }
    _wentBackAt = null;
    _landedAt = goingBack ? now : null;
    return false;
  }

  /// Call before the page moves to [url]. Returns true to stop that and go
  /// back once more. Only counts just after going back, because customers can
  /// also be sent here when they tap Pay now.
  bool redirecting(String url, {DateTime? now}) {
    now ??= DateTime.now();
    if (!_isUsedCheckout(url) ||
        !_within(_landedAt, now, const Duration(seconds: 4))) {
      return false;
    }
    _landedAt = null;
    _wentBackAt = now;
    return true;
  }

  static bool _within(DateTime? start, DateTime now, Duration limit) =>
      start != null && now.difference(start) < limit;

  static bool _isCashfreeRedirect(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.host.endsWith('.cashfree.com') &&
        uri.path == '/pg/view/sessions/checkout';
  }

  static bool _isUsedCheckout(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.host == 'orgfarm.store' &&
        uri.path == '/checkouts/sessions/clone';
  }
}
