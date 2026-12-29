// ignore_for_file: deprecated_member_use

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    // UPI payment apps, from Cashfree's "UPI Intent in JS SDK" guide
    'upi', 'gpay', 'tez', 'phonepe', 'paytm', 'paytmmp', 'bhim', 'credpay',
    'amazonpay', 'navipay', 'mobikwik', 'myairtel', 'popclubapp', 'super',
    'kiwi', 'simplypayupi', 'whatsapp-consumer', 'tnupi', 'postpe', 'imobile',
    'payzapp', 'fpupi', 'snapmint',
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

  /// The settings after `#Intent;` in an Android intent link, such as
  /// `scheme` and `package`. Empty for any other link.
  static Map<String, String> _intentExtras(String url) {
    final parts = url.split('#Intent;');
    if (!url.startsWith('intent:') || parts.length < 2) return const {};
    return {
      for (final item in parts[1].split(';'))
        if (item.indexOf('=') > 0)
          item.substring(0, item.indexOf('=')):
              item.substring(item.indexOf('=') + 1),
    };
  }

  /// The addresses to try for [url], in order: the app first, then a web page
  /// to open in the browser if that app is not installed.
  static List<String> externalCandidates(String url) {
    var target = url;
    String? fallback;

    // Android intent links look like:
    // intent://send?phone=91#Intent;scheme=whatsapp;package=com.whatsapp;end
    if (url.startsWith('intent:')) {
      final address = url.substring('intent:'.length).split('#Intent;').first;
      final extras = _intentExtras(url);
      final scheme = extras['scheme'];
      target = scheme == null ? address : '$scheme:$address';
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
  /// Tests pass their own [launcher]; the app uses [_launchExternal].
  static Future<bool> openExternally(
    String url, {
    Future<bool> Function(String url, String? package) launcher =
        _launchExternal,
  }) async {
    final List<String> candidates;
    try {
      candidates = externalCandidates(url);
    } catch (e) {
      debugPrint('Could not read external link: $e');
      return false;
    }

    final package = _intentExtras(url)['package'];
    final attempts = [
      // The app the link asks for, then any app that can open it.
      if (package != null && candidates.isNotEmpty) (candidates.first, package),
      for (final candidate in candidates) (candidate, null),
    ];
    for (final (candidate, app) in attempts) {
      try {
        if (await launcher(candidate, app)) return true;
      } catch (e) {
        // A missing app is reported as an error, so carry on to the next one.
        debugPrint('Could not open external link: $e');
      }
    }
    return false;
  }

  /// Handled in MainActivity.kt.
  static const _linksChannel = MethodChannel('orgfarm/external_links');

  static Future<bool> _launchExternal(String url, String? package) async {
    if (package != null) {
      if (!Platform.isAndroid) return false;
      return await _linksChannel.invokeMethod<bool>(
            'openInApp',
            {'url': url, 'package': package},
          ) ??
          false;
    }
    // The string version keeps signed UPI links exactly as they were sent.
    return launchUrlString(url, mode: LaunchMode.externalApplication);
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
