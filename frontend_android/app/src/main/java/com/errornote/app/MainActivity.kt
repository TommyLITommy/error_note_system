package com.errornote.app

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import com.errornote.app.ui.navigation.AppNavigation
import com.errornote.app.ui.theme.ErrorNoteTheme

/**
 * 应用入口 Activity，对应 Web 端 main.tsx。
 * 启用 Edge-to-Edge 并挂载 Compose 导航根组件。
 */
class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            ErrorNoteTheme {
                AppNavigation()
            }
        }
    }
}
