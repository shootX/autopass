package ge.autopass.app.ui

import android.annotation.SuppressLint
import android.content.ActivityNotFoundException
import android.content.Intent
import android.graphics.Bitmap
import android.net.Uri
import android.os.Message
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import android.webkit.WebChromeClient
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.ui.theme.AppColors

/**
 * The Flitt hosted checkout in a full-screen WebView, like the iOS InAppCheckout. The server's /payment/return page
 * must load (it asks the bank and grants what was paid); only the result page it sends on to (/payment-success,
 * paid or not) or a geocar.ge page ends the checkout. `onFinish(true|false)` from the result's `status`, null when
 * closed by hand.
 */
@SuppressLint("SetJavaScriptEnabled")
@Composable
fun CheckoutDialog(url: String, onFinish: (Boolean?) -> Unit) {
    val finish by rememberUpdatedState(onFinish)
    val state = remember { object { var closed = false } }
    fun end(result: Uri?) {
        if (state.closed) return
        state.closed = true
        finish(paidFrom(result))
    }
    val start = remember(url) { Uri.parse(url) }
    fun leavesApp(uri: Uri): Boolean {
        if (uri == start) return false
        val host = uri.host?.lowercase() ?: ""
        if (host == "geocar.ge" || host.endsWith(".geocar.ge")) return true
        return (uri.path ?: "").endsWith("/payment-success")
    }
    Dialog(
        onDismissRequest = { end(null) },
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false),
    ) {
        BackHandler { end(null) }
        Column(Modifier.fillMaxSize().background(Color.White).safeDrawingPadding()) {
            Row(Modifier.fillMaxWidth().heightIn(min = 52.dp).padding(horizontal = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                IconButton(onClick = { end(null) }) {
                    Icon(Icons.Outlined.Close, contentDescription = words().key(CopyKey.cancel), tint = AppColors.Navy)
                }
            }
            AndroidView(
                modifier = Modifier.fillMaxWidth().weight(1f),
                factory = { context ->
                    WebView(context).apply {
                        settings.javaScriptEnabled = true
                        settings.domStorageEnabled = true
                        settings.javaScriptCanOpenWindowsAutomatically = true
                        settings.setSupportMultipleWindows(true)
                        webViewClient = object : WebViewClient() {
                            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                                val uri = request.url
                                if (leavesApp(uri)) { end(uri); return true }
                                val scheme = uri.scheme?.lowercase() ?: ""
                                if (scheme == "http" || scheme == "https" || scheme == "about") return false
                                // A bank app link ("intent://...#Intent;package=...;end"): open the app it names, as a
                                // browser would, or its fallback page when the app is not installed.
                                if (scheme == "intent") {
                                    val intent = try {
                                        Intent.parseUri(uri.toString(), Intent.URI_INTENT_SCHEME).apply {
                                            addCategory(Intent.CATEGORY_BROWSABLE)
                                            component = null
                                            selector = null
                                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                        }
                                    } catch (_: Exception) {
                                        null
                                    }
                                    if (intent != null) {
                                        try {
                                            context.startActivity(intent)
                                        } catch (_: ActivityNotFoundException) {
                                            val fallback = intent.getStringExtra("browser_fallback_url")
                                            if (fallback != null && (fallback.startsWith("https://") || fallback.startsWith("http://"))) {
                                                view.loadUrl(fallback)
                                            } else if (intent.`package` != null) {
                                                try {
                                                    context.startActivity(
                                                        Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=${intent.`package`}"))
                                                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                                                    )
                                                } catch (_: ActivityNotFoundException) {}
                                            }
                                        }
                                    }
                                    return true
                                }
                                // Bank apps, 3-D Secure and tel: links use their own schemes; hand them to Android.
                                if (scheme.isNotEmpty() && scheme != "javascript" && scheme != "file" && scheme != "data") {
                                    try {
                                        context.startActivity(Intent(Intent.ACTION_VIEW, uri).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                                    } catch (_: ActivityNotFoundException) {}
                                }
                                return true
                            }

                            // A server redirect to the result page arrives here without a click.
                            override fun onPageStarted(view: WebView, url: String?, favicon: Bitmap?) {
                                val uri = url?.let(Uri::parse) ?: return
                                if (leavesApp(uri)) { view.stopLoading(); end(uri) }
                            }
                        }
                        webChromeClient = object : WebChromeClient() {
                            // A page that opens a new window: load it here instead.
                            override fun onCreateWindow(view: WebView, isDialog: Boolean, isUserGesture: Boolean, resultMsg: Message): Boolean {
                                val probe = WebView(view.context)
                                probe.webViewClient = object : WebViewClient() {
                                    override fun shouldOverrideUrlLoading(v: WebView, request: WebResourceRequest): Boolean {
                                        val uri = request.url
                                        if (leavesApp(uri)) end(uri) else view.loadUrl(uri.toString())
                                        probe.destroy()
                                        return true
                                    }
                                }
                                val transport = resultMsg.obj as WebView.WebViewTransport
                                transport.webView = probe
                                resultMsg.sendToTarget()
                                return true
                            }
                        }
                        loadUrl(url)
                    }
                },
                onRelease = { it.destroy() },
            )
        }
    }
}

/** Reads `status` from the result page (`?status=success|failed`); null when closed by hand or no status. */
fun paidFrom(uri: Uri?): Boolean? {
    val status = uri?.getQueryParameter("status") ?: return null
    return status == "success"
}
