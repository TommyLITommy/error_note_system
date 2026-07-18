# 错题刷题管理系统 — 架构文档索引

本仓库已将详细架构说明按模块拆分。请按端阅读对应文档，本文只保留总览与导航。

## 分册文档

| 模块 | 文档 | 内容 |
|---|---|---|
| 后端 | [`backend/ARCHITECTURE.md`](backend/ARCHITECTURE.md) | 分层 / API / Service；**如何读代码、阅读顺序、关注点、核心点** |
| Web 前端 | [`frontend/ARCHITECTURE.md`](frontend/ARCHITECTURE.md) | Context / 页面 / axios；**如何读代码、阅读顺序、关注点、核心点** |
| 微信小程序 | [`frontend_wechat_mimiprogram/ARCHITECTURE.md`](frontend_wechat_mimiprogram/ARCHITECTURE.md) | store / 页面 / wx.request（对齐 Web 在线）；**如何读代码、阅读顺序、关注点、核心点** |
| Android App | [`frontend_android/ARCHITECTURE.md`](frontend_android/ARCHITECTURE.md) | Compose / Room 离线优先；**如何读代码、阅读顺序、关注点、核心点** |
| iOS App | [`frontend_ios/ARCHITECTURE.md`](frontend_ios/ARCHITECTURE.md) | UIKit / SQLite 离线优先；**如何读代码、阅读顺序、关注点、核心点** |

各端原有 `README.md` 仍保留，偏重“如何运行”；`ARCHITECTURE.md` 偏重“代码怎么组织、逻辑怎么走”。

## 项目一句话

多科目、多题型的错题管理系统：

- **个人私有错题库**：用户自己的错题资产
- **全局公共错题库**：可贡献 / 划归的共享错题

用固定 Token 模拟用户（1 admin + 10 guest），无传统登录。

## 仓库结构

```text
error_note_system-02/
├── backend/                      # FastAPI + SQLAlchemy
│   └── ARCHITECTURE.md
├── frontend/                     # React + TypeScript Web
│   └── ARCHITECTURE.md
├── frontend_wechat_mimiprogram/  # 微信小程序（对齐 Web 在线）
│   └── ARCHITECTURE.md
├── frontend_android/             # Kotlin + Compose
│   └── ARCHITECTURE.md
├── frontend_ios/                 # Swift + UIKit
│   └── ARCHITECTURE.md
└── PROJECT_ARCHITECTURE_GUIDE.md   # 本索引
```

## 技术栈一览

| 模块 | 技术 |
|---|---|
| 后端 | FastAPI、SQLAlchemy async、SQLite/MySQL、ReportLab PDF |
| Web | React 18、TS、Vite、Ant Design、Axios |
| 微信小程序 | 原生 WXML/WXSS/JS、`wx.request`、自研 store |
| Android | Compose、ViewModel、Retrofit、Room、DataStore |
| iOS | UIKit、Combine、URLSession、SQLite3、WKWebView |

## 总体数据流

```text
                        FastAPI (backend)
                               │
        ┌──────────────┬───────┼───────┬──────────────┐
        │              │       │       │              │
   React Web      微信小程序  Android App         iOS App
   axios /api     wx.request  Retrofit            URLSession
   Context        appStore    Room 离线库          SQLite 离线库
```

- **Web / 微信小程序**：在线直连 API，无本地库。
- **Android / iOS**：读时可选同步远端后读本地；写时先本地，再尽力同步远端。后端 **没有** 专用离线同步协议。

## 核心业务概念（共用）

| 概念 | 说明 |
|---|---|
| Token | Header `Authorization: Bearer …`，整串匹配 `users.api_token` |
| 科目 / 题型 | 筛选维度；种子含数/物/化（及后端脚本中的生物） |
| 自定义题型 | `question_types.user_id` 归属当前用户；仅本人可见/可增改删；基础题型只读 |
| `questions` | 题目内容主表 |
| `public_wrong_bank` | 公共归属 |
| `user_private_wrong` | 个人归属 |

管理员主要管公共库；访客用个人库，可贡献到公共库、从公共库划归。

## API 与各端入口对照

| 后端 API | Web | 微信小程序 | Android | iOS |
|---|---|---|---|---|
| `/api/auth/me` | `api/auth.ts` | `api/auth.js` | `ErrorNoteApi.getMe` | `Repository.getMe` |
| `/api/questions/subjects` | `getSubjects` | 同名 | 同名 | 同名 |
| `/api/questions/public-wrong` | `getPublicWrongList` | 同名 | 同名 | 同名 |
| `/api/questions/private-wrong` | `getPrivateWrongList` | 同名 | 同名 | 同名 |
| contribute / collect / add / export | `api/questions.ts` 等 | `api/*.js` | Repository | Repository |

完整列表见 [`backend/ARCHITECTURE.md`](backend/ARCHITECTURE.md)。

## 建议学习顺序

1. 读本索引，弄清各端各自职责
2. [`backend/ARCHITECTURE.md`](backend/ARCHITECTURE.md) —— 尤其「如何阅读工程代码 / 核心点」
3. [`frontend/ARCHITECTURE.md`](frontend/ARCHITECTURE.md) —— 先建立交互心智模型（纯在线）
4. 可选：[`frontend_wechat_mimiprogram/ARCHITECTURE.md`](frontend_wechat_mimiprogram/ARCHITECTURE.md) —— 同一套在线模型的小程序写法
5. 按兴趣选 Android 或 iOS 分册 —— 重点看 **Repository 离线优先**

## 各端「怎么读代码」速查

每份分册都有完整章节，这里只给口诀：

| 端 | 阅读口诀 | 最重要的一个文件 |
|---|---|---|
| 后端 | 跟一条 API：Router → Service → Model | `app/services/question_service.py` |
| Web | 跟一次点击：页面 → api → Context 刷新 | `pages/WrongQuestionBank.tsx` |
| 微信小程序 | 跟一次点击：页面 → api → store 刷新 | `pages/bank/bank.js` |
| Android | UI → VM → Repository → Room/API | `data/repository/ErrorNoteRepository.kt` |
| iOS | VC → VM → Repository → SQLite/API | `Services/ErrorNoteRepository.swift` |

### 跨端核心点（共用）

1. 业务中心是「个人库 ↔ 公共库」，题目内容在后端 `questions`。
2. 身份靠固定 Token，不是登录表单。
3. Web / 微信小程序纯在线；Android/iOS **读本地、写先本地**。
4. 后端不提供离线同步协议，只提供 REST。
5. 改字段/接口通常要动各端，先改后端契约再改客户端。

## 最小理解闭环

1. 启动后端，打开 `/docs`
2. admin Token 调 `/api/auth/me`
3. Web 用 guest1 添加一道个人错题并「贡献」
4. 另一 guest「划归」公共题
5. Android 或 iOS 不启后端，确认离线种子与本地操作

## 跨端常见坑（摘要）

| 坑 | 说明 |
|---|---|
| Token 前缀 | 必须带 `Bearer ` |
| localhost | Web=`localhost`；小程序开发工具=`127.0.0.1`（真机改局域网 IP）；Android 模拟器=`10.0.2.2`；iOS 模拟器=`127.0.0.1` |
| 移动端读本地 | UI 最终读 Room/SQLite，不是“直出远端响应” |
| iOS 工程真相 | 以 `project.pbxproj` 为准，当前是 UIKit |
| 后端无 sync 协议 | 离线同步是客户端策略，不是服务端协议 |

细节分别写在各分册「常见坑」章节。
