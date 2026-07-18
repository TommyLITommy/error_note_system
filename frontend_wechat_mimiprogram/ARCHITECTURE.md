# 微信小程序架构入门指南（frontend_wechat_mimiprogram）

本文只讲 **微信小程序端**。后端见 [`../backend/ARCHITECTURE.md`](../backend/ARCHITECTURE.md)；Web 见 [`../frontend/ARCHITECTURE.md`](../frontend/ARCHITECTURE.md)。总览索引见 [`../PROJECT_ARCHITECTURE_GUIDE.md`](../PROJECT_ARCHITECTURE_GUIDE.md)。

> **先读代码？** 直接跳到 [§11 如何阅读工程代码](#11-如何阅读工程代码)。

## 1. 一句话说明

小程序是错题管理系统的微信端界面：筛选/账号 + 错题库 + 复习。通过 `wx.request` 调用后端 `/api`，用固定 Token 切换用户，**无本地离线库**（与 Web 相同，与 Android/iOS 不同）。

## 2. 技术栈

- 微信小程序原生（WXML / WXSS / JS）
- 无 npm 依赖、无 UI 框架
- HTTP：`wx.request`
- 全局状态：自研 `store/appStore.js`（订阅/通知，对应 Web Context）

## 3. 目录结构

```text
frontend_wechat_mimiprogram/
├── app.js / app.json / app.wxss   # 入口与全局样式
├── project.config.json           # 开发者工具工程配置
├── assets/                       # Tab 图标
├── api/                          # API 封装（对齐 frontend/src/api）
├── utils/                        # request、常量、HTML/批量解析
├── store/                        # Auth + Filter 全局状态
├── components/                   # wrong-card、html-content
└── pages/
    ├── bank/                     # 错题库（Tab）
    ├── review/                   # 错题复习（Tab）
    ├── filter/                   # 筛选与账号（侧栏等价）
    ├── add/                      # 添加错题
    ├── export/                   # 导出 PDF
    └── detail/                   # 错题详情
```

## 4. 启动链

```text
app.js onLaunch
    ↓
createAppStore() + bootstrap()
    ↓
refreshUser (/auth/me) + loadSubjects
    ↓
Tab：bank / review
```

| 路径 | 对应 Web | 说明 |
|---|---|---|
| `pages/bank` | `WrongQuestionBank` | 列表、Tab、CRUD |
| `pages/review` | `ReviewSession` | 复习、显隐答案、计时 |
| `pages/filter` | `Sidebar` + `UserSwitcher` | 科目/题型/切 Token |
| `pages/add` | `AddQuestionModal` | 单题 / 批量 |
| `pages/export` | `ExportPdfModal` | PDF |
| `pages/detail` | `QuestionDetailModal` | 详情（eventChannel 传数据） |

## 5. 状态管理

`store/appStore.js` 合并了 Web 的 AuthContext + QuestionFilterContext：

- `user` / `authLoading` / `isAdmin` / `sessionKey`
- `selectedSubject` / `selectedQuestionType` / `subjects` / `questionTypes`
- `switchToken` / `onSubjectChange` / `refreshTypeCounts`
- Token 存 `wx.setStorageSync`

页面通过 `getApp().getStore().subscribe(...)` 在 `onShow` 订阅、在 `onHide`/`onUnload` 取消。

## 6. HTTP 层

文件：`utils/request.js`

- `baseURL`：`utils/constants.js` 的 `API_BASE_URL`
- 每个请求带 `Authorization`（完整 `Bearer …`）
- 处理 403 / 429 / 业务 `code`

API 封装：

| 文件 | 对应后端 |
|---|---|
| `api/auth.js` | `/api/auth/*` |
| `api/questions.js` | `/api/questions/*` |
| `api/export.js` | PDF：`arraybuffer` → 写文件 → `wx.openDocument` |

## 7. 页面逻辑（摘要）

### 错题库 `pages/bank`

admin 强制公共 Tab；guest 可切私有/公共。分页、贡献、划归、删除后刷新列表与题型计数。

### 复习 `pages/review`

按筛选最多拉 500 题；显隐答案；上下题重置计时。

### 筛选 `pages/filter`

切账号、选科目、选题型；可新增/重命名/删除本人自定义题型；导航回 Tab。

## 8. 与 Web 的业务流对照

| 操作 | Web | 小程序 |
|---|---|---|
| 切用户 | AuthContext + localStorage | `store.switchToken` + Storage |
| 加载列表 | axios GET | `api/questions` + `wx.request` |
| 添加/贡献/划归 | 直连 REST | 同左 |
| 导出 PDF | 浏览器下载 | 本地文件 + 打开文档 |

两端都是 **纯在线**，不做「先写本地再同步」。

## 9. 运行

见 [README.md](./README.md)。需同时启动后端，并关闭合法域名校验（开发期）。

## 10. 与其它端差异

| 对比 | 说明 |
|---|---|
| vs Web | 同一套在线心智；弹窗变独立页；无 React/Ant |
| vs Android/iOS | **无** Room/SQLite；读/写都直连 API |

## 11. 如何阅读工程代码

### 11.1 阅读方法

1. 后端 + 开发者工具打开本目录，切 guest、点添加/贡献/复习。
2. 认壳：`app.js` → `app.json` 页面与 Tab。
3. 认状态：`store/appStore.js`。
4. 跟操作：按钮 → `api/*.js` → 刷新。

### 11.2 推荐阅读顺序

| 顺序 | 文件 | 搞清什么 |
|---|---|---|
| 1 | `app.js` / `app.json` | 启动与页面注册 |
| 2 | `store/appStore.js` | Token、筛选、订阅 |
| 3 | `utils/request.js` + `constants.js` | 基址与鉴权 |
| 4 | `api/questions.js` | 接口映射 |
| 5 | `pages/bank/*` | **主业务页** |
| 6 | `pages/review/*` | 复习流 |
| 7 | `pages/filter/*` | 侧栏等价 |
| 8 | `components/wrong-card/*` | 卡片事件 |

### 11.3 两条必跟交互线

1. 改科目 → store 通知 → bank `onStoreChange` → 重拉列表  
2. 贡献 → `contributeToPublic` → 刷新列表与 `refreshTypeCounts`

### 11.4 核心点

1. 壳：`appStore` + 两 Tab + 筛选/添加/导出页  
2. 状态：全局 store，列表在页面 data  
3. 网络：`wx.request` + Bearer Token  
4. 主页：`pages/bank`  
5. 与 Web 一样：**纯在线**

## 12. 常见坑

1. Token 必须带 `Bearer ` 前缀。  
2. 真机不能用 `127.0.0.1`，改局域网 IP。  
3. 开发期需关闭「校验合法域名」。  
4. PDF 用 `responseType: 'arraybuffer'`，不要当 JSON 解析。  
5. 批量导入字段名是 `items`，不是 `questions`。  
6. admin 与 guest 表现不同，排查前先确认当前账号。
