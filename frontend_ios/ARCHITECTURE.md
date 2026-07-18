# iOS App 架构入门指南（frontend_ios）

本文只讲 **iOS 原生客户端（UIKit）**。后端见 [`../backend/ARCHITECTURE.md`](../backend/ARCHITECTURE.md)；Web / Android 见各自目录。总览索引见 [`../PROJECT_ARCHITECTURE_GUIDE.md`](../PROJECT_ARCHITECTURE_GUIDE.md)。

> **先读代码？** 直接跳到 [§11 如何阅读工程代码](#11-如何阅读工程代码)：含阅读方法、顺序表、必跟数据线、重要关注点与核心点。

## 1. 一句话说明

Swift + **UIKit** App，功能对齐 Web / Android。采用 **离线优先**：SQLite 本地库 + 可选同步 FastAPI；无后端也能用种子数据完成浏览、添加、复习、本地 PDF。

> 工程真相以 `ErrorNote.xcodeproj` 的 Sources 为准。磁盘上若仍有旧 SwiftUI 文件（`ErrorNoteApp.swift`、`ContentView.swift` 等），**未加入 Target 则不会编译**。真正的 `@main` 是 `AppDelegate`。

## 2. 技术栈

| 类别 | 技术 |
|---|---|
| UI | UIKit（Split + Tab + TableView） |
| 状态 | ObservableObject + Combine（`@Published`） |
| 网络 | URLSession（`APIClient`） |
| 本地库 | SQLite3 C API（非 CoreData） |
| Token | UserDefaults |
| HTML | WKWebView |
| PDF | 本地 `LocalPdfExporter` / 远端下载 |

部署目标：iOS 16.0+；Bundle ID 默认 `com.errornote.app`。

## 3. 打开工程

```text
frontend_ios/ErrorNote.xcodeproj
```

Signing 选 Team 后 Cmd+R。详细步骤见本目录 `README.md`。

## 4. 启动链与主界面

```text
AppDelegate (@main)
    ↓
SceneDelegate
    ↓
UIWindow.rootViewController = MainSplitViewController()
    ↓
UISplitViewController (.doubleColumn)
    ├─ primary: SidebarViewController
    └─ secondary: UITabBarController
         ├─ WrongQuestionBankViewController
         └─ ReviewSessionViewController
共享 AppViewModel
```

入口文件：

- `ErrorNote/AppDelegate.swift`
- `ErrorNote/SceneDelegate.swift`
- `ErrorNote/Views/MainSplitViewController.swift`

## 5. 目录结构（编译相关）

```text
ErrorNote/
├── AppDelegate.swift / SceneDelegate.swift / Info.plist
├── Models/Models.swift
├── Services/
│   ├── APIClient.swift
│   └── ErrorNoteRepository.swift
├── Local/
│   ├── LocalDatabase.swift      # Application Support/error_note.db
│   ├── LocalDataSource.swift
│   ├── LocalSeedData.swift
│   ├── NetworkHelper.swift
│   ├── UserTokenMapper.swift
│   ├── LocalPdfExporter.swift
│   └── AddQuestionPrefStore.swift
├── ViewModels/ViewModels.swift
├── Views/
│   ├── MainSplitViewController.swift
│   ├── SidebarViewController.swift
│   ├── WrongQuestionBankViewController.swift
│   ├── ReviewSessionViewController.swift
│   ├── WrongQuestionCardCell.swift
│   ├── SheetsViewControllers.swift
│   └── UIHelpers.swift            # HtmlContentWebView 等
└── Utils/
    ├── Constants.swift            # apiBaseURL、Token 列表
    ├── ContentHtml.swift
    └── ImageStorage.swift
```

## 6. ViewModel

文件：`ViewModels/ViewModels.swift`

| 类 | 说明 |
|---|---|
| `AppViewModel` | 用户、筛选、sessionKey、toast（≈ Web Auth+Filter） |
| `WrongBankViewModel` | 列表、分页、贡献/划归/删除 |
| `ReviewViewModel` | 复习题、翻题、显答案、计时 Task |

UIKit VC 用 Combine `sink` 订阅 `@Published` 后刷新界面。

## 7. 数据层：离线优先

核心：`Services/ErrorNoteRepository.swift`

```text
读：可选远程同步 → 始终读本地 SQLite
写：先写本地 → 联网时再同步远程（try? 吞失败）
认证：远端 /auth/me 失败 → UserTokenMapper 从 Token 推断用户
PDF：优先 downloadPdf → 失败 LocalPdfExporter
```

初始化：`Repository.shared` → `local.ensureSeeded()` → 空库写入数/理/化种子题。

### APIClient

- 基址：`Utils/Constants.swift` → `http://127.0.0.1:8000/api/`（模拟器）
- 真机改为电脑局域网 IP
- 自动加 `Authorization`；处理 403/429；PDF 校验 `%PDF`

### 本地 SQLite

路径：`Application Support/error_note.db`

表：`subjects`、`question_types`、`public_wrongs`、`private_wrongs`（扁平结构，对齐 Android Room）。

`NetworkHelper`：短超时请求 `auth/me` 探测后端。

## 8. UI 要点

| 文件 | 说明 |
|---|---|
| `SidebarViewController` | 账号、科目、导航、题型；新增自定义题型；左滑重命名/删除（需联网） |
| `WrongQuestionBankViewController` | 错题库 + 分页 |
| `ReviewSessionViewController` | 复习 |
| `SheetsViewControllers` | 添加错题、导出 PDF、详情 |
| `WrongQuestionCardCell` | 卡片 Cell |
| `UIHelpers.HtmlContentWebView` | WKWebView 渲染 HTML，baseURL 指向 `ImageStorage` |

`Info.plist` 已开 ATS 本地 HTTP（`NSAllowsLocalNetworking` / `NSAllowsArbitraryLoads`）。

## 9. 与后端 / Android 对照

| 能力 | iOS | Android |
|---|---|---|
| 离线库 | SQLite3 | Room |
| Token 存储 | UserDefaults | DataStore |
| 网络 | URLSession | Retrofit |
| UI | UIKit | Compose |
| Repository 策略 | 同：读本地、写先本地 | 同 |

后端无专用 sync 协议；两端都是 REST + 本地 upsert。

相册裁剪导图：README 注明 iOS 暂未实现（Android 有 `ImageAdjustScreen`）。

## 10. 运行

1. （可选）启动后端
2. Xcode 打开 `ErrorNote.xcodeproj`
3. Signing → Team
4. 模拟器 Cmd+R；真机改 `apiBaseURL`

离线自测：不启后端 → 侧栏 guest1 → 浏览/添加/复习/导出。

## 11. 如何阅读工程代码

iOS 端适合用「**启动壳 → 主 VC → ViewModel → Repository → SQLite/API**」往下钻。先确认你看的是 **UIKit 文件**，不是磁盘上未进 Target 的旧 SwiftUI。

### 11.1 阅读方法

1. **以 Xcode Target 为准**：打开 `ErrorNote.xcodeproj`，在工程导航里看实际编译的 Sources，忽略未勾选的旧文件。
2. **先画清界面树**：`MainSplitViewController` 如何挂侧栏与两个 Tab。
3. **状态在 ViewModel，界面在 VC**：VC 里搜 `sink` / `cancellables`，看它订阅了哪些 `@Published`。
4. **数据问题先打开 Repository**：离线策略与 Android 同构，读/写口诀一样。

### 11.2 推荐阅读顺序

| 顺序 | 文件 | 你要搞清什么 |
|---|---|---|
| 1 | `README.md` + `Info.plist` | 怎么跑、ATS、Scene |
| 2 | `AppDelegate.swift` → `SceneDelegate.swift` | 窗口如何挂上主 VC |
| 3 | `Views/MainSplitViewController.swift` | 侧栏 + Tab 壳，共享 `appVM` |
| 4 | `Views/SidebarViewController.swift` | 用户/科目/题型如何改 `AppViewModel` |
| 5 | `ViewModels/ViewModels.swift`（先 `AppViewModel`） | 全局状态与 bootstrap |
| 6 | `Services/ErrorNoteRepository.swift` | **离线优先核心**（最重要） |
| 7 | `Services/APIClient.swift` | URLSession、Token、错误码、PDF 下载 |
| 8 | `Local/NetworkHelper.swift` + `UserTokenMapper.swift` | 可达性探测与离线身份 |
| 9 | `Local/LocalDatabase.swift` → `LocalDataSource.swift` → `LocalSeedData.swift` | SQLite 表与种子 |
| 10 | `WrongQuestionBankViewController.swift` + `WrongBankViewModel` | 列表页如何绑数据 |
| 11 | `ReviewSessionViewController.swift` + `ReviewViewModel` | 复习与计时 |
| 12 | `UIHelpers.swift`（`HtmlContentWebView`）+ `ContentHtml.swift` | HTML 如何渲染 |
| 13 | `SheetsViewControllers.swift` + `LocalPdfExporter.swift` | 添加 / 导出 |

### 11.3 两条必跟的数据线（核心练习）

1. **启动加载科目**：`AppViewModel.bootstrap` → `repo.getSubjects()` → 同步远端（可选）→ `local.getSubjects()` → 默认选中第一科
2. **贡献公共库**：列表按钮 → `WrongBankViewModel.contribute` → `repo.contributeToPublic` → **先**本地改 `public_wrongs` → 再 `client.post`

可选：打开添加错题 Sheet → `addPrivateWrong` 的本地插入路径。

### 11.4 重要关注点

- **当前是 UIKit，不是 SwiftUI**：旧 `ErrorNoteApp` / `ContentView` 若还在磁盘上，不要当入口读。
- **Combine 订阅生命周期**：注意 `cancellables` 是否持有；避免重复 present Alert。
- **WKWebView 高度**：`HtmlContentWebView` 在 `didFinish` 里量高，列表 Cell 高度依赖此逻辑。
- **apiBaseURL**：模拟器 `127.0.0.1`；真机必须改局域网 IP（`Constants.swift`）。
- **与 Android 对齐的命名**：`Local*`、`ErrorNoteRepository`、`UserTokenMapper`，两边对照读很快。
- **功能缺口**：相册裁剪导入图片 Android 有、iOS 暂无。

### 11.5 核心点（背下来）

1. 启动：`AppDelegate → SceneDelegate → MainSplitViewController`
2. 架构：`UIViewController → ViewModel → Repository → API / SQLite`
3. 读：可同步远端，**最终读本地**
4. 写：**先本地**，再尽力同步远端
5. 工程真相：以 `project.pbxproj` Sources 为准（UIKit）

## 12. 常见坑

1. 不要把磁盘上的旧 SwiftUI 文件当成当前入口。
2. 模拟器用 `127.0.0.1`；真机必须用局域网 IP。
3. Token 含 `Bearer `，与后端种子一致。
4. UI 读的是本地库：远端同步失败时仍显示本地数据。
5. 离线 `max(id)+1` 与远端 ID 可能不一致。
6. admin 强制公共库视角；guest 用个人库。
7. 两个 `@main` 若同时在磁盘上，以 Target 编译列表为准（当前是 AppDelegate）。
