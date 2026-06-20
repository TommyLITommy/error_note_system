# 错题管理系统 - Android 客户端

Kotlin + Jetpack Compose 原生实现，功能与 `frontend/` Web 端一致。

## 功能对照

| Web 模块 | Android 对应 |
|---------|-------------|
| AuthContext | `AppViewModel` + `TokenStore` |
| QuestionFilterContext | `AppViewModel` 筛选状态 |
| WrongQuestionBank | `WrongQuestionBankScreen` |
| ReviewSession | `ReviewSessionScreen` |
| Sidebar | `ModalNavigationDrawer` |
| AddQuestionModal | `AddQuestionDialog` |
| ExportPdfModal | `ExportPdfDialog` |
| HtmlContent | `HtmlContent` (WebView) |

## 环境要求

- Android Studio Hedgehog (2023.1.1) 或更高
- JDK 17
- Android SDK 34
- 后端 API 运行在 `http://localhost:8000`

## 启动步骤

1. 启动后端：
   ```bash
   cd backend
   python -m app.main
   ```

2. 用 Android Studio 打开 `frontend_android` 目录

3. 配置 API 地址（`app/build.gradle.kts`）：
   - **模拟器**：默认 `http://10.0.2.2:8000/api/`（已配置）
   - **真机**：改为电脑局域网 IP，如 `http://192.168.1.100:8000/api/`

4. Run ▶ 运行到模拟器或真机

## 项目结构

```
app/src/main/java/com/errornote/app/
├── data/           # 数据层：模型、API、Repository、常量
├── ui/
│   ├── components/ # 可复用 UI 组件
│   ├── navigation/ # 导航与主布局
│   ├── screens/    # 页面屏幕
│   ├── theme/      # Material3 主题
│   └── viewmodel/  # ViewModel 状态管理
└── util/           # HTML 解析、计时格式化等工具
```

## 鉴权说明

与 Web 端相同，通过切换 Token 模拟不同用户，无需登录表单。默认使用管理员 Token。
