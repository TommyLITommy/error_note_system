# Android App 架构入门指南（frontend_android）

本文只讲 **Android 原生客户端**。后端见 [`../backend/ARCHITECTURE.md`](../backend/ARCHITECTURE.md)；Web / iOS 见各自目录。总览索引见 [`../PROJECT_ARCHITECTURE_GUIDE.md`](../PROJECT_ARCHITECTURE_GUIDE.md)。

> **先读代码？** 直接跳到 [§10 如何阅读工程代码](#10-如何阅读工程代码)：含阅读方法、顺序表、必跟数据线、重要关注点与核心点。

## 1. 一句话说明

Kotlin + Jetpack Compose 单 Activity App，功能对齐 Web 端。采用 **离线优先**：Room 本地库 + 可选同步 FastAPI；无后端也能浏览种子数据、添加错题、复习、本地导出 PDF。

## 2. 技术栈

| 类别 | 技术 |
|---|---|
| UI | Jetpack Compose、Material 3 |
| 导航 | Navigation Compose |
| 状态 | ViewModel + StateFlow |
| 网络 | Retrofit + OkHttp + Gson |
| 本地库 | Room 2.6 |
| Token | DataStore Preferences |
| HTML | Accompanist WebView |
| 其他 | ExifInterface（照片方向） |

- minSdk 26 / targetSdk 34 / JDK 17
- **无 Hilt/Koin**：手写单例（`Repository.getInstance`、`ApiClient` object）

## 3. 目录结构

```text
app/src/main/java/com/errornote/app/
├── MainActivity.kt              # 唯一 Activity
├── data/
│   ├── api/                     # Retrofit ApiClient + ErrorNoteApi
│   ├── local/                   # Room、种子、PDF、Token、NetworkHelper
│   ├── model/                   # DTO
│   ├── repository/              # ErrorNoteRepository
│   └── Constants.kt
├── ui/
│   ├── navigation/              # AppNavigation（抽屉 + NavHost）
│   ├── screens/                 # 错题库 / 复习 / 图片调整
│   ├── components/              # 卡片、HtmlContent、UserSwitcher…
│   ├── viewmodel/               # App / WrongBank / Review ViewModel
│   └── theme/
└── util/                        # ContentHtml、ImageStorage…
```

## 4. 启动链

```text
MainActivity.onCreate
    ↓
enableEdgeToEdge()
    ↓
setContent { ErrorNoteTheme { AppNavigation() } }
```

`AppNavigation.kt`：

- `ModalNavigationDrawer`：用户切换、科目、题型 Badge；可管理本人自定义题型（需联网）
- `NavHost`：`bank`（错题库）、`review`（复习）

## 5. 状态层（ViewModel）

文件：`ui/viewmodel/ViewModels.kt`

| ViewModel | 对应 Web | 职责 |
|---|---|---|
| `AppViewModel` | AuthContext + QuestionFilterContext | 用户、Token、科目/题型、sessionKey、Toast |
| `WrongBankViewModel` | WrongQuestionBank.tsx | Tab、分页、贡献/划归/删除 |
| `ReviewViewModel` | ReviewSession.tsx | 题目集、翻题、显答案、计时 |

`AppViewModel.init`：`repo.initToken()` → `refreshUser()` → `loadSubjects()`。

## 6. 数据层：离线优先

核心：`data/repository/ErrorNoteRepository.kt`

```text
读：若后端可用 → 同步远端写入 Room → 始终从 Room 读出返回 UI
写：先写 Room → 若后端可用再 best-effort 调 API（失败可忽略）
PDF：优先后端 PDF → 失败则 LocalPdfExporter
```

### Retrofit

- `ErrorNoteApi.kt`：接口与 Web `api/*.ts` 对齐
- 基址：`app/build.gradle.kts` 的 `API_BASE_URL`
  - 模拟器默认：`http://10.0.2.2:8000/api/`
  - 真机：改电脑局域网 IP

### Room

| 文件 | 说明 |
|---|---|
| `ErrorNoteDatabase.kt` | `error_note.db`，首次 `LocalSeedData.seedIfEmpty` |
| `ErrorNoteDao.kt` | 查询/插入/删除 |
| `entity/LocalEntities.kt` | 扁平 Entity |
| `LocalDataSource.kt` | DAO 封装 + 贡献/划归本地逻辑 |

本地表：`subjects`、`question_types`、`public_wrongs`、`private_wrongs`（不是完整后端关系模型）。

### Token 与离线用户

- `TokenStore`（DataStore）持久化 Token
- `ApiClient` 拦截器注入 `Authorization`
- `UserTokenMapper`：离线时从 Token 推断 userId / 角色（与后端种子一致）
- `NetworkHelper`：短超时请求 `/auth/me` 探测后端是否可达

## 7. UI 页面

| 文件 | 说明 |
|---|---|
| `WrongQuestionBankScreen.kt` | 列表、导入、导出弹窗 |
| `ReviewSessionScreen.kt` | 复习 |
| `ImageAdjustScreen.kt` | 图片裁剪（Android 相对 Web/iOS 的增强能力） |

组件：`WrongQuestionCard`、`HtmlContent`（WebView）、`UserSwitcher`、`ImagePicker` 等。

图片存在 `filesDir/local-images/`，HTML 引用文件名；见 `util/ImageStorage.kt`。

## 8. 与后端 API 映射

| 后端 | Android |
|---|---|
| `/api/auth/me` | `ErrorNoteApi.getMe` |
| `/api/questions/subjects` | `getSubjects` |
| `/api/questions/subjects/{id}/types` | `getSubjectQuestionTypes` |
| `/api/questions/public-wrong` | `getPublicWrongList` |
| `/api/questions/private-wrong` | `getPrivateWrongList` |
| contribute / collect / add / batch / delete / export | 同名方法 |

后端 **没有** 专用 sync 协议；同步靠客户端拉全量列表后 upsert。

## 9. 运行

1. （可选）启动 `backend`
2. Android Studio 打开 `frontend_android`
3. 确认 `API_BASE_URL`
4. Run 到模拟器/真机

离线自测：不启后端 → 侧栏切 guest1 → 浏览/添加/复习/导出 PDF。

Manifest 已开 cleartext HTTP；真机需同网段可达后端。

## 10. 如何阅读工程代码

Android 端适合用「**UI → ViewModel → Repository →（可选）API / Room**」四层往下钻。

### 10.1 阅读方法

1. **先分清三层状态**：全局用 `AppViewModel`，错题库用 `WrongBankViewModel`，复习用 `ReviewViewModel`。
2. **永远盯住 Repository**：所有数据进出都经过 `ErrorNoteRepository`；离线策略写在这里，不在 Screen 里。
3. **读操作时问一句**：「这次最终是不是从 Room 返回的？」答案几乎总是 **是**。
4. **对照 Web**：文件注释里写了对应的 `.tsx`，两边业务动作同名，差在离线。

### 10.2 推荐阅读顺序

| 顺序 | 文件 | 你要搞清什么 |
|---|---|---|
| 1 | `README.md` + `app/build.gradle.kts` | 怎么跑、`API_BASE_URL` 在哪改 |
| 2 | `MainActivity.kt` | 单 Activity 入口 |
| 3 | `ui/navigation/AppNavigation.kt` | 抽屉侧栏 + 两个 Screen 路由 |
| 4 | `ui/viewmodel/ViewModels.kt` 里的 `AppViewModel` | Token、科目、题型、sessionKey |
| 5 | `data/repository/ErrorNoteRepository.kt` | **离线优先核心**（最重要） |
| 6 | `data/local/NetworkHelper.kt` | 如何判断后端可达 |
| 7 | `data/api/ErrorNoteApi.kt` + `ApiClient.kt` | 远端契约与 Token 注入 |
| 8 | `data/local/ErrorNoteDatabase.kt` → `ErrorNoteDao.kt` → `LocalDataSource.kt` | Room 表与本地写逻辑 |
| 9 | `data/local/LocalSeedData.kt` | 无后端时为什么还有数据 |
| 10 | `WrongBankViewModel` + `WrongQuestionBankScreen.kt` | 列表页如何消费 Repository |
| 11 | `ReviewViewModel` + `ReviewSessionScreen.kt` | 复习流 |
| 12 | （可选）`ImageAdjustScreen.kt` / `ImagePicker` | Android 独有的图片能力 |

### 10.3 两条必跟的数据线（核心练习）

1. **读科目列表**：Screen/VM 调 `repo.getSubjects()` → `syncSubjectsFromRemoteIfAvailable` → `local.getSubjects()` → 返回 UI
2. **离线添加错题**：`addPrivateWrong` → **先** `local.addPrivateWrong` → 若联网再 `api.addPrivateWrong`（`runCatching`）

可选：`exportPdf` 走「远端 PDF 失败 → `LocalPdfExporter`」分支。

### 10.4 重要关注点

- **没有 Hilt**：别找 `@Inject`；单例是 `getInstance` / `object`。
- **探测后端有成本**：`NetworkHelper.isBackendAvailable()` 可能在多次调用中触发，注意超时。
- **本地 ID ≠ 远端 ID**：离线 `max(id)+1` 只保证本机可用，不是强一致同步。
- **admin / guest 分支很多**：列表 Tab、导出 source、侧栏计数都要带 `isAdmin` 一起看。
- **本地表是扁平缓存**：不是后端 `questions` 关系模型的完整拷贝。
- **写失败策略**：本地已成功、远端失败时，UI 仍当成功；这是「尽力同步」。

### 10.5 核心点（背下来）

1. 架构：`Screen → ViewModel → Repository → API / Room`
2. 读：可同步远端，**最终读本地**
3. 写：**先本地**，再尽力同步远端
4. 全局状态：`AppViewModel` ≈ Web 的两个 Context
5. 离线可用：种子数据 + Room + 本地 PDF

## 11. 常见坑

1. 模拟器用 `10.0.2.2`，不是 `127.0.0.1`。
2. 读路径总是最终读 Room：远端同步失败时 UI 仍显示旧本地数据。
3. 离线写入用本地 `max(id)+1`，与远端主键可能不一致（demo 级同步）。
4. admin 主要看公共库；guest 看个人库并可划归。
5. 无 DI 框架，不要找 Hilt 配置。
6. `NetworkHelper` 每次 Repository 调用可能探测后端（有超时成本）。
