package com.errornote.app.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

/** 主题色，与 Web 端 Tailwind/Ant Design 蓝色系保持一致 */
private val PrimaryBlue = Color(0xFF1677FF)
private val BackgroundGray = Color(0xFFF5F5F5)

private val LightColors = lightColorScheme(
    primary = PrimaryBlue,
    background = BackgroundGray,
    surface = Color.White,
)

/**
 * 应用 Material3 主题包装。
 * 对应 Web 端 ConfigProvider + index.css 的全局样式。
 */
@Composable
fun ErrorNoteTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = LightColors,
        content = content
    )
}
