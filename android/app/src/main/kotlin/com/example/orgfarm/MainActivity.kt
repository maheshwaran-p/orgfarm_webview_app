package com.orgfarm.customer

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.webviewflutter.WebViewFlutterAndroidExternalApi

class MainActivity: FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Called from Utils.openExternally in lib/utils_service.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "orgfarm/external_links")
            .setMethodCallHandler { call, result ->
                val url = call.argument<String>("url")
                val app = call.argument<String>("package")
                if (call.method != "openInApp") {
                    result.notImplemented()
                } else if (url == null || app == null) {
                    result.success(false)
                } else {
                    result.success(openInApp(url, app))
                }
            }
        // Called from _openSite in lib/main.dart, before the website loads.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "orgfarm/cashfree")
            .setMethodCallHandler { call, result ->
                val id = call.argument<Number>("webViewId")?.toLong()
                val webView = id?.let {
                    WebViewFlutterAndroidExternalApi.getWebView(flutterEngine, it)
                }
                if (call.method != "connect") {
                    result.notImplemented()
                } else {
                    webView?.addJavascriptInterface(CashfreeBridge(this), "Android")
                    result.success(webView != null)
                }
            }
    }

    /** Opens [url] in one specific app. Returns false if that app can't open it. */
    private fun openInApp(url: String, app: String): Boolean {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
            .addCategory(Intent.CATEGORY_BROWSABLE)
            .setPackage(app)
        return try {
            startActivity(intent)
            true
        } catch (e: ActivityNotFoundException) {
            false
        } catch (e: SecurityException) {
            false
        }
    }
}
