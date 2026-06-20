# 错题管理系统 - iOS 客户端

Swift + SwiftUI 原生实现，功能与 `frontend/` Web 端一致。

## 功能对照

| Web 模块 | iOS 对应 |
|---------|---------|
| AuthContext | `AppViewModel` |
| QuestionFilterContext | `AppViewModel` 筛选状态 |
| WrongQuestionBank | `WrongQuestionBankView` |
| ReviewSession | `ReviewSessionView` |
| Sidebar | `ContentView` 侧栏 List |
| AddQuestionModal | `AddQuestionSheet` |
| ExportPdfModal | `ExportPdfSheet` |
| HtmlContent | `HtmlContentView` (WKWebView) |

## 环境要求

- Xcode 15+
- iOS 16.0+
- 后端 API 运行在 `http://localhost:8000`

## 创建 Xcode 项目

1. 打开 Xcode → **File → New → Project → App**
2. Product Name: `ErrorNote`，Interface: **SwiftUI**，Language: **Swift**
3. 保存到任意目录后，**删除** Xcode 自动生成的源文件
4. 将本目录 `ErrorNote/` 下所有 `.swift` 文件拖入 Xcode 项目
5. 在项目设置 → **Info** 中，将 Info.plist 替换为本目录的 `Info.plist`（或手动添加 ATS 例外）
6. 修改 `Utils/Constants.swift` 中的 `apiBaseURL`：
   - **模拟器**：`http://127.0.0.1:8000/api/`（默认）
   - **真机**：改为电脑局域网 IP

## 启动步骤

```bash
# 1. 启动后端
cd backend
python -m app.main

# 2. Xcode 中选择模拟器，Cmd+R 运行
```

## 项目结构

```
ErrorNote/
├── ErrorNoteApp.swift      # @main 入口
├── Models/                 # 数据模型（与后端 JSON 对应）
├── Services/               # APIClient + Repository
├── ViewModels/             # ObservableObject 状态管理
├── Views/                  # SwiftUI 界面
├── Utils/                  # 常量、HTML 解析工具
└── Info.plist              # ATS 配置（允许本地 HTTP）
```

## 鉴权说明

与 Web 端相同，通过 Picker 切换 Token 模拟管理员/访客，无需登录表单。

## 注意事项

- 富文本编辑器在移动端简化为纯文本输入（Web 端使用 TipTap 富文本编辑器）
- PDF 导出后通过系统分享面板保存或发送
- 批量导入支持文本分隔（`---`）和 JSON 两种模式
