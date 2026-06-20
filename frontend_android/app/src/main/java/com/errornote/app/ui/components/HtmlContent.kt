package com.errornote.app.ui.components

import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import com.errornote.app.util.ImageStorage
import com.errornote.app.util.wrapHtmlForWebView

/**
 * HTML 内容渲染。本地图片使用 filesDir/local-images/ 下的文件，避免 Base64 OOM。
 */
@Composable
fun HtmlContent(
    content: String,
    modifier: Modifier = Modifier,
    minHeight: Int = 48
) {
    if (content.isBlank()) return

    // 兼容旧版 Base64 图片：过大时不再用 WebView 渲染，避免 OOM
    if (content.contains("data:image", ignoreCase = true) && content.length > 80_000) {
        androidx.compose.material3.Text(
            text = com.errornote.app.util.plainTextPreview(content).ifBlank { "[图片内容]" },
            modifier = modifier.fillMaxWidth()
        )
        return
    }

    val context = LocalContext.current
    val baseUrl = remember { ImageStorage.webViewBaseUrl(context) }
    val html = remember(content) { wrapHtmlForWebView(content) }

    AndroidView(
        modifier = modifier
            .fillMaxWidth()
            .heightIn(min = minHeight.dp),
        factory = { ctx ->
            WebView(ctx).apply {
                webViewClient = WebViewClient()
                settings.javaScriptEnabled = false
                settings.allowFileAccess = true
                settings.loadWithOverviewMode = true
                settings.useWideViewPort = true
                settings.cacheMode = WebSettings.LOAD_NO_CACHE
                loadDataWithBaseURL(baseUrl, html, "text/html", "UTF-8", null)
            }
        },
        update = { webView ->
            webView.loadDataWithBaseURL(baseUrl, html, "text/html", "UTF-8", null)
        }
    )
}
