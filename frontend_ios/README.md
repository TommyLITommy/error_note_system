# 错题管理系统 - iOS 客户端

**Swift + SwiftUI** 原生实现（不是 UIKit 工程）。界面用 SwiftUI；题目 HTML 渲染通过 `WKWebView` 包在 `UIViewRepresentable` 里。

## 为什么之前打不开？

仓库里原先**只有源代码**（`ErrorNote/*.swift`），**没有** `.xcodeproj`，所以不能像普通 iOS 项目那样双击即用。

现已补充 **`ErrorNote.xcodeproj`**，在 Mac 上可直接打开。

## 环境要求

- macOS + **Xcode 15+**
- **iOS 16.0+** 模拟器或真机
- 后端 API（**可选**；离线时使用本地 SQLite）

## 在 Mac 上打开并运行

1. 将整个仓库拷到 Mac（或 git clone）
2. 用 Finder 打开：
   ```
   frontend_ios/ErrorNote.xcodeproj
   ```
3. Xcode 左侧选中 **ErrorNote** target → **Signing & Capabilities**
   - 勾选 **Automatically manage signing**
   - **Team** 选你的 Apple ID（Personal Team 即可）
4. 顶部设备选 **iPhone 模拟器**（如 iPhone 15）
5. **Cmd + R** 运行（离线测试可不启动后端）

### 启动后端

```bash
cd backend
python -m app.main
# 默认 http://127.0.0.1:8000
```

### API 地址

编辑 `ErrorNote/Utils/Constants.swift` 里的 `apiBaseURL`：

| 场景 | 地址 |
|------|------|
| 模拟器 | `http://127.0.0.1:8000/api/`（默认） |
| 真机 | `http://<你电脑的局域网IP>:8000/api/` |

`Info.plist` 已配置 ATS，允许本地 HTTP 开发访问。

## 离线使用（与 Android 一致）

iOS 现已支持 **离线优先**：

| 能力 | 说明 |
|------|------|
| 内置种子数据 | 首次启动写入数学/物理/化学 + 示例错题 |
| 本地 SQLite | `Application Support/error_note.db` |
| 读 | 联网时同步后台，**始终从本地读** |
| 写 | **先写本地**，联网再同步后台 |
| 离线账号 | 无网络时从 Token 推断 admin/guest |
| 添加错题 | 离线可单题/批量添加 |
| 贡献/划归/删除 | 离线可用 |
| PDF 导出 | 离线用 PDFKit 本地生成 |
| 添加偏好 | 记住上次科目/题型/难度 |

**无需后端**即可浏览种子数据、切换 guest1 添加错题。联网后数据会与后台同步。

### 离线测试步骤

1. **不启动** backend，直接 Run App
2. 侧栏切换为 **访客 guest1**
3. 应能看到内置错题；可添加、复习、导出 PDF

### 仍依赖网络时

- 联网同步后台最新数据
- 服务器端 PDF（优先于本地导出）

## 项目结构

```
frontend_ios/
├── ErrorNote.xcodeproj/
└── ErrorNote/
    ├── ErrorNoteApp.swift
    ├── Local/              ← SQLite + 种子 + 离线 PDF
    ├── Models/
    ├── Services/
    ├── ViewModels/
    ├── Views/
    └── Utils/
```

## 功能对照（Web）

| Web | iOS |
|-----|-----|
| AuthContext | `AppViewModel` |
| WrongQuestionBank | `WrongQuestionBankView` |
| ReviewSession | `ReviewSessionView` |
| HtmlContent | `HtmlContentView` (WKWebView) |

## 常见问题

**Q: 双击 `.xcodeproj` 没反应？**  
用 Xcode → File → Open，选 `ErrorNote.xcodeproj`。

**Q: 编译报 Signing 错误？**  
在 Signing 里选 Personal Team；Bundle ID 可改成唯一的，如 `com.yourname.errornote`。

**Q: 运行后列表为空？**  
侧栏选科目；访客切换 **guest1**；离线时也会显示内置种子错题。

**Q: 和 Android 功能一样吗？**  
核心离线能力已对齐（本地库、添加、复习、PDF）。iOS 暂未实现相册裁剪导入图片。

## 手动创建工程（旧方式，一般不需要）

若 `.xcodeproj` 损坏，可按旧步骤：Xcode → New Project → App → SwiftUI，再把 `ErrorNote/` 源码拖入。详见 git 历史中的 README。
