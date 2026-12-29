import 'dart:async';
import 'dart:io';

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:orgfarm/back_handler.dart';
import 'package:orgfarm/fcm_service.dart';
import 'package:orgfarm/firebase_options.dart';
import 'package:orgfarm/services/constant.dart';
import 'package:orgfarm/services/remote_config_service.dart';
import 'package:orgfarm/utils_service.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';
import 'loading_state.dart'; 

void showUpdateAlert(BuildContext context) {

    showCupertinoDialog(
      context: context,
      builder: (BuildContext context) {
        return CupertinoAlertDialog(
          title: Text('Update Available'),
          content: Padding(
            padding: const EdgeInsets.all(15.0),
            child: Text('A new version of the app is available. Please update to the latest version.'),
          ),
          actions: <Widget>[
            
            CupertinoDialogAction(
              child: Text('Cancel'),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            CupertinoDialogAction(
              child: Text('Update'),
              onPressed: () {
              if(Platform.isAndroid){
              Utils.openLink(url: 'https://play.google.com/store/apps/details?id=com.orgfarm.customer');
                FirebaseAnalytics.instance.logEvent(
                  name: 'update_popup_shown_in_android',
                  parameters: {'status':'success'},
                );

              }else{
                Utils.openLink(url: 'https://apps.apple.com/us/app/orgfarm/id1515008376?platform=iphone');
                FirebaseAnalytics.instance.logEvent(
                  name: 'update_popup_shown_in_ios',
                  parameters: {'status':'success'},
                );
              }   
              },
            ),
          ],
        );
      },
    );
  
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase.initializeApp is fast and required before any Firebase API is
  // touched, so it's the only thing worth blocking the first frame on.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(
    ChangeNotifierProvider(
      create: (context) => LoadingState(),
      child: const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: WebViewExample(),
      ),
    ),
  );

  // Everything below involves permission prompts / network calls (FCM token
  // fetch, topic subscription, analytics setup) that used to block runApp,
  // delaying the first frame and the WebView load by seconds. Run them after
  // the first frame instead so the app is interactive immediately.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(_initDeferredServices());
  });
}

Future<void> _initDeferredServices() async {
  await Future.wait([
    FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(Constants.isRelease),
    FCMService.initialize(),
  ]);
}

class WebViewExample extends StatefulWidget {
  const WebViewExample({Key? key}) : super(key: key);

  @override
  _WebViewExampleState createState() => _WebViewExampleState();
}

class _WebViewExampleState extends State<WebViewExample> {
  final _webViewController = WebViewController();
  final _redirectSkipper = RedirectSkipper();
  // String _authStatus = 'Unknown';


  @override
  void initState() {
    super.initState();
    if(Platform.isIOS){
        WidgetsFlutterBinding.ensureInitialized().addPostFrameCallback((_) => initPlugin());
    }
    _checkForUpdates(); 
  }


    Future<void> initPlugin() async {
    final TrackingStatus status =
        await AppTrackingTransparency.trackingAuthorizationStatus;
    // setState(() => _authStatus = '$status');
    // If the system can show an authorization request dialog
    if (status == TrackingStatus.notDetermined) {
      // Show a custom explainer dialog before the system dialog
      await showCustomTrackingDialog(context);
      // Wait for dialog popping animation
      await Future.delayed(const Duration(milliseconds: 200));
      // Request system's tracking authorization dialog
      final TrackingStatus status =
          await AppTrackingTransparency.requestTrackingAuthorization();
      // setState(() => _authStatus = '$status');
    }

    final uuid = await AppTrackingTransparency.getAdvertisingIdentifier();
    print("UUID: $uuid");
  }

  Future<void> showCustomTrackingDialog(BuildContext context) async =>
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Dear User'),
          content: const Text(
            'We care about your privacy and data security. We keep this app free by showing ads. '
            'Can we continue to use your data to tailor ads for you?\n\nYou can change your choice anytime in the app settings. '
            'Our partners will collect data and use a unique identifier on your device to show you ads.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Continue'),
            ),
          ],
        ),
      );


  Future<void> _checkForUpdates() async {
    final remoteConfig = RemoteConfigService();
    await remoteConfig.setup();
    final info = await PackageInfo.fromPlatform();

    final localVersion = int.parse(info.version.replaceAll('.', ''));
  
    final remoteVersion = Platform.isAndroid? int.parse(remoteConfig.newAndriodAppVersion.replaceAll('.', '')):int.parse(remoteConfig.newIosAppVersion.replaceAll('.', ''));
   
    debugPrint('localVersion::::$localVersion');
    debugPrint('remoteVersion:::::$remoteVersion' );



    if (localVersion < remoteVersion) {
      // Show update alert based on the platform
      showUpdateAlert(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    // read (not watch): this widget doesn't need to rebuild every time the
    // loading flag flips — only the indicator below does. Watching here used
    // to rebuild the whole tree (including recreating the _WebViewWidget
    // instance) on every page navigation.
    final loadingState = context.read<LoadingState>();

    return BackHandler(
      canGoBack: _webViewController.canGoBack,
      goBack: () {
        _redirectSkipper.wentBack();
        return _webViewController.goBack();
      },
      child: SafeArea(
        child: Scaffold(
          body: Stack(
            children: [
              _WebViewWidget(
                loadingState: loadingState,
                controller: _webViewController,
                redirectSkipper: _redirectSkipper,
              ),
              Selector<LoadingState, bool>(
                selector: (_, state) => state.isLoading,
                builder: (context, isLoading, _) => isLoading
                    ? const Center(
                        child: CupertinoActivityIndicator(radius: 10), // Cupertino loading indicator
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WebViewWidget extends StatefulWidget {
  final LoadingState loadingState;
  final WebViewController controller;
  final RedirectSkipper redirectSkipper;

  const _WebViewWidget({
    required this.loadingState,
    required this.controller,
    required this.redirectSkipper,
  });

  @override
  State<_WebViewWidget> createState() => __WebViewWidgetState();
}

class __WebViewWidgetState extends State<_WebViewWidget> {
  @override
  void initState() {
    super.initState();

    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
    ));

    widget.controller
     ..setJavaScriptMode(JavaScriptMode.unrestricted)
     ..setBackgroundColor(const Color(0x00000000))
     ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            debugPrint('Page started loading: $url');
            widget.loadingState.startLoading(); // Start loading in provider
            if (widget.redirectSkipper.pageStarted(url)) {
              unawaited(widget.controller.goBack());
            }
          },
          onPageFinished: (String url) {
            debugPrint('Page finished loading: $url');
            widget.loadingState.stopLoading(); // Stop loading in provider
          },
          onWebResourceError: (WebResourceError error) {
            debugPrint('Page resource error: ${error.description}');
            widget.loadingState.stopLoading(); // Stop loading in provider
          },
          onNavigationRequest: (NavigationRequest request) {
            debugPrint('Navigating to ${request.url}');
            if (widget.redirectSkipper.redirecting(request.url)) {
              unawaited(widget.controller.goBack());
              return NavigationDecision.prevent;
            }
            if (Utils.shouldOpenExternally(request.url)) {
              unawaited(_openExternally(request.url));
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );
    unawaited(_openSite());
  }

  Future<void> _openSite() async {
    var userAgent = 'orgfarm-mobile-app';
    // Cashfree only offers UPI apps when it can tell this is an Android phone.
    // Without the connection it would offer just a QR code, so in that case
    // keep the short name, which still lets customers type a UPI ID.
    if (Platform.isAndroid && await _connectCashfree()) {
      final androidName = await widget.controller.getUserAgent();
      if (androidName != null) userAgent = '$androidName $userAgent';
    }
    await widget.controller.setUserAgent(userAgent);
    await widget.controller.loadRequest(Uri.parse('https://orgfarm.store'));
  }

  /// Lets Cashfree's checkout list and open UPI apps. See CashfreeBridge.kt.
  Future<bool> _connectCashfree() async {
    try {
      final webView = widget.controller.platform as AndroidWebViewController;
      return await const MethodChannel('orgfarm/cashfree').invokeMethod<bool>(
            'connect',
            {'webViewId': webView.webViewIdentifier},
          ) ??
          false;
    } catch (e) {
      debugPrint('Could not connect Cashfree: $e');
      return false;
    }
  }

  Future<void> _openExternally(String url) async {
    final opened = await Utils.openExternally(url);
    if (!opened && mounted) {
      SnackBarUtils.showCustomSnackBar(context, 'Could not open this link.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return WebViewWidget(controller: widget.controller);
  }
}