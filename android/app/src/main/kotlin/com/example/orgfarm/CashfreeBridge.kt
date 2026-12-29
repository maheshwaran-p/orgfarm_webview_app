package com.orgfarm.customer

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.webkit.JavascriptInterface
import org.json.JSONArray
import org.json.JSONObject

/**
 * Lets Cashfree's checkout page list the installed UPI apps and open the one
 * the customer picks. The page sees it as `window.Android`, and Cashfree sets
 * the function names, so don't rename them:
 * https://www.cashfree.com/docs/payments/online/mobile/misc/upi_intent_support_js_sdk
 *
 * Every page in the app can call these, so they only accept UPI links.
 */
class CashfreeBridge(private val activity: Activity) {

    @JavascriptInterface
    fun getAppList(url: String?): String {
        val apps = JSONArray()
        val intent = upiIntent(url) ?: return apps.toString()
        val packages = activity.packageManager
        packages.queryIntentActivities(intent, 0)
            .map { it.activityInfo.applicationInfo }
            .distinctBy { it.packageName }
            .forEach {
                apps.put(
                    JSONObject()
                        .put("appName", packages.getApplicationLabel(it).toString())
                        .put("appPackage", it.packageName)
                )
            }
        return apps.toString()
    }

    @JavascriptInterface
    fun openApp(app: String?, url: String?): Boolean {
        val intent = upiIntent(url) ?: return false
        if (app.isNullOrEmpty()) return false
        return try {
            activity.startActivity(intent.setPackage(app))
            true
        } catch (e: ActivityNotFoundException) {
            false
        } catch (e: SecurityException) {
            false
        }
    }

    private fun upiIntent(url: String?): Intent? {
        val uri = Uri.parse(url ?: return null)
        if (uri.scheme?.lowercase() !in UPI_SCHEMES) return null
        return Intent(Intent.ACTION_VIEW, uri)
    }

    private companion object {
        // Keep in step with <queries> in AndroidManifest.xml.
        val UPI_SCHEMES = setOf("upi", "tez", "gpay", "phonepe", "paytmmp", "credpay", "bhim")
    }
}
