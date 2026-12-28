// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:url_launcher/url_launcher_string.dart';

class Utils {
  static Future openLink({
    required String url,
  }) =>
      _launchUrl(url);

  static Future openEmail({
    required String toEmail,
    required String subject,
    required String body,
  }) async {
    final url =
        'mailto:$toEmail?subject=${Uri.encodeFull(subject)}&body=${Uri.encodeFull(body)}';

    await _launchUrl(url);
  }

  static Future openPhoneCall({required String phoneNumber}) async {
    final url = 'tel:$phoneNumber';

    await _launchUrl(url);
  }

  static Future openSMS({required String phoneNumber}) async {
    final url = 'sms:$phoneNumber';

    await _launchUrl(url);
  }

  /// Link types that belong to other apps. The web page cannot load these.
  static const _externalSchemes = {
    'whatsapp', 'tel', 'mailto', 'sms', //
    // UPI payment apps
    'upi', 'gpay', 'tez', 'phonepe', 'paytm', 'paytmmp', 'bhim', 'credpay',
  };

  static bool _isWeb(Uri uri) => uri.scheme == 'https' || uri.scheme == 'http';

  /// Whether [url] belongs in another app (WhatsApp, dialer, email, UPI)
  /// instead of the in-app web page.
  static bool shouldOpenExternally(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;

    if (uri.scheme == 'intent' || _externalSchemes.contains(uri.scheme)) {
      return true;
    }

    return _isWeb(uri) &&
        (uri.host == 'wa.me' ||
            uri.host == 'whatsapp.com' ||
            uri.host.endsWith('.whatsapp.com'));
  }

  /// The addresses to try for [url], in order: the app first, then a web page
  /// to open in the browser if that app is not installed.
  static List<String> externalCandidates(String url) {
    var target = url;
    String? fallback;

    // Android intent links look like:
    // intent://send?phone=91#Intent;scheme=whatsapp;package=com.whatsapp;end
    if (url.startsWith('intent:')) {
      final parts = url.substring('intent:'.length).split('#Intent;');
      final extras = <String, String>{};
      if (parts.length > 1) {
        for (final item in parts[1].split(';')) {
          final equals = item.indexOf('=');
          if (equals > 0) {
            extras[item.substring(0, equals)] = item.substring(equals + 1);
          }
        }
      }
      final scheme = extras['scheme'];
      target = scheme == null ? parts[0] : '$scheme:${parts[0]}';
      fallback = Uri.decodeComponent(extras['S.browser_fallback_url'] ?? '');
    }

    if (target.startsWith('whatsapp://')) {
      fallback = target.replaceFirst('whatsapp://', 'https://api.whatsapp.com/');
    }

    // A web page chooses intent links, so only open the types we expect.
    final targetUri = Uri.tryParse(target);
    final fallbackUri = Uri.tryParse(fallback ?? '');
    return [
      if (targetUri != null &&
          (_isWeb(targetUri) || _externalSchemes.contains(targetUri.scheme)))
        target,
      if (fallbackUri != null && _isWeb(fallbackUri)) fallback!,
    ];
  }

  /// Opens [url] outside this app. Returns false if nothing could open it.
  static Future<bool> openExternally(String url) async {
    try {
      for (final candidate in externalCandidates(url)) {
        // The string version keeps signed UPI links exactly as they were sent.
        if (await launchUrlString(
          candidate,
          mode: LaunchMode.externalApplication,
        )) {
          return true;
        }
      }
    } catch (e) {
      debugPrint('Could not open external link: $e');
    }
    return false;
  }

  static Future _launchUrl(String url) async {
    if (await canLaunch(url)) {
      await launch(url);
    }
  }
}

class SnackBarUtils {
  static void showCustomSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        elevation: 6.0,
        margin: const EdgeInsets.all(20),
        behavior: SnackBarBehavior.floating,
        content: Text(
          message,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
