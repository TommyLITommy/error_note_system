# Web 前端架构入门指南（frontend）

本文只讲 **React Web 端**（`frontend/`）。后端见 [`../backend/ARCHITECTURE.md`](../backend/ARCHITECTURE.md)；Android / iOS 见各自目录。总览索引见 [`../PROJECT_ARCHITECTURE_GUIDE.md`](../PROJECT_ARCHITECTURE_GUIDE.md)。

> **先读代码？** 直接跳到 [§11 如何阅读工程代码](#11-如何阅读工程代码)：含阅读方法、顺序表、必跟交互线、重要关注点与核心点。

## 1. 一句话说明

Web 端是错题管理系统的浏览器界面：侧栏筛选 + 错题库 + 复习页。通过 axios 调用后端 `/api`，用固定 Token 切换用户，**无本地离线库**（与移动端不同）。

## 2. 技术栈

- React 18 + TypeScript
- Vite
- React Router
- Ant Design + TailwindCSS
- Axios

## 3. 目录结构

```text
frontend/src/
├── api/          # API 函数封装
├── components/   # 可复用组件
├── constants/    # Token、难度等常量
├── contexts/     # React Context
├── hooks/        # 自定义 Hook
├── layouts/      # 页面布局
├── pages/        # 页面
├── types/        # TypeScript 类型
├── utils/        # request、HTML、图片粘贴等
├── App.tsx
└── main.tsx
```

## 4. 启动链

入口：`src/main.tsx`

```text
ReactDOM.createRoot
    ↓
BrowserRouter
    ↓
Ant Design ConfigProvider
    ↓
AuthProvider
    ↓
App（Routes）
```

路由：`src/App.tsx`

| 路径 | 页面 | 说明 |
|---|---|---|
| `/` | `WrongQuestionBank` | 错题库 |
| `/review` | `ReviewSession` | 错题复习 |

布局：`layouts/AppLayout.tsx` = `QuestionFilterProvider` + `Sidebar` + `Outlet`。

## 5. 状态管理

没有 Redux，主要用 Context + 页面局部 state。

### AuthContext（`contexts/AuthContext.tsx`）

- `user` / `loading` / `isAdmin`
- `switchToken` / `refreshUser`
- `sessionKey`：切 Token 递增，触发列表刷新
- Token 存 `localStorage`

### QuestionFilterContext（`contexts/QuestionFilterContext.tsx`）

- `selectedSubject` / `selectedQuestionType`
- `collapsed` / `typeCountVersion`
- 切科目时重置题型筛选

## 6. HTTP 层

文件：`utils/request.ts`

- axios `baseURL = '/api'`
- 请求拦截器加 `Authorization`
- 响应拦截器看业务 `code`；处理 403 / 429

API 封装：

| 文件 | 对应后端 |
|---|---|
| `api/auth.ts` | `/api/auth/*` |
| `api/questions.ts` | `/api/questions/*` |
| `api/export.ts` | PDF 导出 |

Token 常量：`constants/users.ts`（需与后端种子一致，含 `Bearer ` 前缀）。

## 7. 页面逻辑

### 错题库 `pages/WrongQuestionBank.tsx`

状态：Tab（private/public）、列表、分页、Tab 数量、添加/导出/详情弹窗。

流程：

1. admin 强制公共 Tab；guest 可切换。
2. 按科目/题型/页码请求列表。
3. 额外拉两个 Tab 的 total。
4. 贡献 / 划归 / 删除后刷新列表、Tab 计数、侧栏题型计数。

### 复习 `pages/ReviewSession.tsx`

- 按筛选加载最多 500 题
- guest：个人/公共切换；admin：强制公共
- 显隐答案、上下题、空格/方向键、`useQuestionTimer`、导出 PDF

## 8. 组件

| 文件 | 说明 |
|---|---|
| `Sidebar.tsx` | 科目、题型、导航；支持新增/重命名/删除**本人自定义题型**（基础题型只读） |
| `UserSwitcher.tsx` | Token 用户切换 |
| `WrongQuestionCard.tsx` | 错题卡片 |
| `QuestionDetailModal.tsx` | 详情 |
| `AddQuestionModal.tsx` | 单题/批量导入 |
| `ExportPdfModal.tsx` | PDF 导出 |
| `HtmlContent.tsx` | HTML 题干渲染 |
| `RichTextEditor.tsx` | 富文本编辑 |

## 9. 与后端的业务流（Web 视角）

### 切换用户

```text
UserSwitcher → AuthContext.switchToken
→ localStorage + axios Token → sessionKey+1 → GET /auth/me
```

### 加载错题库

```text
筛选条件 → GET /private-wrong 或 /public-wrong
→ 渲染 WrongQuestionCard
```

### 添加 / 贡献 / 划归 / 删除

直接调对应 REST；成功后刷新列表与计数。Web **不做**“先写本地再同步”。

### 导出 PDF

`ExportPdfModal` → `POST /questions/export/pdf` → 浏览器下载。

## 10. 运行

```bash
cd frontend
npm install
npm run dev
```

访问：`http://localhost:5173`

需同时启动后端。`baseURL` 为 `/api`，开发时依赖 Vite 代理或同源转发到 `8000`。

## 11. 如何阅读工程代码

Web 端适合用「**先看壳，再看状态，再跟一次用户操作**」的方式读。

### 11.1 阅读方法

1. **先跑起来**：后端 + `npm run dev`，用侧栏切换 admin/guest，点一遍添加、贡献、划归、复习。
2. **再认壳**：`main.tsx` → `App.tsx` → `AppLayout` → 两个页面路由。
3. **再认状态**：谁存用户（AuthContext）、谁存筛选（QuestionFilterContext）、谁存页面列表（页面 `useState`）。
4. **最后跟操作**：从按钮 `onClick` 追到 `api/questions.ts` → 看请求参数与刷新逻辑。

没有 Redux：状态就在 Context 和页面里，别到处找 store。

### 11.2 推荐阅读顺序

| 顺序 | 文件 | 你要搞清什么 |
|---|---|---|
| 1 | `src/main.tsx` | Provider 嵌套顺序 |
| 2 | `src/App.tsx` | 只有 `/` 与 `/review` 两条业务路由 |
| 3 | `layouts/AppLayout.tsx` | 侧栏 + Outlet，筛选 Context 挂在哪 |
| 4 | `contexts/AuthContext.tsx` | Token、user、sessionKey |
| 5 | `contexts/QuestionFilterContext.tsx` | 科目/题型如何驱动列表刷新 |
| 6 | `utils/request.ts` | axios 基址、拦截器、错误提示 |
| 7 | `constants/users.ts` | Token 列表是否与后端种子一致 |
| 8 | `api/questions.ts` + `api/auth.ts` | 每个按钮背后调哪个接口 |
| 9 | `pages/WrongQuestionBank.tsx` | **主业务页**（列表、Tab、CRUD） |
| 10 | `pages/ReviewSession.tsx` | 复习流、键盘、计时 |
| 11 | `components/WrongQuestionCard.tsx` 等 | UI 如何触发贡献/划归/删除 |

### 11.3 两条必跟的交互线（核心练习）

1. **加载错题库**：改科目/题型 → FilterContext 变 → `WrongQuestionBank` 的 `useEffect` → `getPrivateWrongList` / `getPublicWrongList` → 设列表 state
2. **贡献到公共库**：卡片点贡献 → `contributeToPublic` → 成功后刷新列表 + Tab 计数 + `refreshTypeCounts`

可选：`UserSwitcher` 切换 Token → `sessionKey+1` → 列表强制重载。

### 11.4 重要关注点

- **Web 没有离线库**：后端挂了就失败，别拿 Android/iOS 的 Repository 思维套过来。
- **admin 强制公共 Tab**：读 `WrongQuestionBank` 时注意 `isAdmin ? 'public' : activeTab`。
- **筛选与分页**：科目/题型变化会把页码重置；`sessionKey` 用来在切用户后刷新。
- **统一看 `res.code === 200`**：拦截器可能已 toast，页面仍要判断业务码。
- **组件职责薄**：复杂逻辑在页面；卡片组件主要负责展示和回调。

### 11.5 核心点（背下来）

1. 壳：`AuthProvider` + `QuestionFilterProvider` + 两页路由
2. 状态：全局 Context，列表在页面局部 state
3. 网络：axios `/api` + `Authorization` 拦截器
4. 主页：`WrongQuestionBank` 是业务中枢
5. 与移动端差异：**纯在线**，无 Room/SQLite

## 12. 常见坑

1. Token 必须带 `Bearer ` 前缀。
2. 后端 CORS 默认只允许 `localhost:5173` 等，端口不对会跨域失败。
3. 业务错误可能 HTTP 200 + `code !== 200`，以拦截器/页面里的 `code` 为准。
4. admin 与 guest 页面表现不同，排查前先确认当前账号。
5. Web 无离线能力：后端挂了页面会直接失败。

## 13. 改 Web 时建议

- 新接口：先在 `api/` 加函数，再改页面/组件。
- 新字段：同步改 `types/` 与展示组件。
- 若后端改了鉴权方式，同步改 `request.ts` 与 `AuthContext`。
