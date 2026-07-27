# 错题管理系统前端入门指南

> 目标：用「新手能看懂」的方式，梳理这个前端项目的入口、页面布局、路由跳转、后端请求等核心内容，方便后续学习与查阅。

---

## 1. 项目概述

这是一个基于 **React 18 + TypeScript + Vite** 开发的浏览器端错题管理应用。主要功能有两块：

- **错题库**：查看、添加、管理个人错题和公共错题。
- **错题复习**：按科目/题型筛选后逐题复习，可显示/隐藏答案。

它通过 axios 向后端 `http://localhost:8000` 发起请求，**没有本地离线数据库**，所有数据都依赖后端接口。

---

## 2. 技术栈

| 技术 | 作用 | 对应文件/配置 |
|---|---|---|
| React 18 | 构建用户界面 | `src/**/*.tsx` |
| TypeScript | 类型检查，减少运行时错误 | `tsconfig.json` |
| Vite | 开发服务器 + 打包工具 | `vite.config.ts` |
| React Router v6 | 页面路由与跳转 | `src/App.tsx` |
| Ant Design 5 | UI 组件库（按钮、表格、弹窗等） | 各组件文件 |
| Tailwind CSS | 原子化样式 | `src/index.css`、`src/styles/ui.ts` |
| Axios | 发送 HTTP 请求 | `src/utils/request.ts` |

---

## 3. 目录结构

```text
frontend/src/
├── api/                 # 后端接口封装
│   ├── auth.ts          # 用户认证相关接口
│   ├── export.ts        # PDF 导出接口
│   └── questions.ts     # 错题、科目、题型相关接口
├── components/          # 可复用组件
│   ├── Sidebar.tsx      # 侧边栏
│   ├── UserSwitcher.tsx # 用户切换
│   ├── WrongQuestionCard.tsx # 错题卡片
│   ├── AddQuestionModal.tsx  # 导入错题弹窗
│   ├── ExportPdfModal.tsx    # 导出 PDF 弹窗
│   ├── QuestionDetailModal.tsx # 详情弹窗
│   ├── RichTextEditor.tsx    # 富文本编辑器
│   └── HtmlContent.tsx       # HTML 内容渲染
├── constants/           # 常量
│   ├── users.ts         # Token、账号列表
│   └── difficulty.ts    # 难度选项
├── contexts/            # React Context（全局状态）
│   ├── AuthContext.tsx         # 用户登录状态
│   └── QuestionFilterContext.tsx # 科目/题型筛选状态
├── hooks/               # 自定义 Hook
│   └── useQuestionTimer.ts # 复习计时器
├── layouts/             # 页面布局
│   └── AppLayout.tsx    # 侧边栏 + 内容区
├── pages/               # 页面组件
│   ├── WrongQuestionBank.tsx # 错题库页面
│   └── ReviewSession.tsx     # 复习页面
├── styles/              # 样式工具
│   └── ui.ts            # 复用的 Tailwind 类名组合
├── types/               # TypeScript 类型定义
│   ├── index.ts         # 题目、科目、题型等类型
│   └── auth.ts          # 用户相关类型
├── utils/               # 工具函数
│   ├── request.ts       # axios 封装
│   ├── contentHtml.ts   # 批量导入文本解析
│   └── imagePaste.ts    # 图片粘贴处理
├── App.tsx              # 路由配置
├── index.css            # 全局样式 + Tailwind 指令
├── main.tsx             # 应用入口
└── vite-env.d.ts        # Vite 类型声明
```

---

## 4. 入口与启动链

### 4.1 HTML 入口

文件：`index.html`

```html
<div id="root"></div>
<script type="module" src="/src/main.tsx"></script>
```

浏览器首先加载 `index.html`，然后执行 `/src/main.tsx`。

### 4.2 JS 入口

文件：`src/main.tsx`

这是整个应用的起点，它按顺序包裹了一系列 Provider：

```tsx
ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <BrowserRouter>              {/* 路由容器 */}
      <ConfigProvider>           {/* Ant Design 配置 */}
        <AuthProvider>           {/* 用户状态 */}
          <App />                {/* 路由定义 */}
          <AntdHoverInspector /> {/* antd 调试辅助 */}
        </AuthProvider>
      </ConfigProvider>
    </BrowserRouter>
  </React.StrictMode>,
)
```

**新手理解要点**：

- `BrowserRouter` 让页面可以使用 React Router 的跳转功能。
- `ConfigProvider` 设置 Ant Design 的主题色、语言为中文。
- `AuthProvider` 管理当前登录用户和 Token。
- `App` 里定义了「访问哪个网址显示哪个页面」。

### 4.3 启动链图示

```text
index.html
    ↓
main.tsx
    ↓
BrowserRouter → ConfigProvider → AuthProvider
    ↓
App.tsx（Routes 路由）
    ↓
AppLayout（布局） → Sidebar + Outlet（当前页面）
```

---

## 5. 路由与页面跳转

### 5.1 路由配置

文件：`src/App.tsx`

```tsx
<Routes>
  <Route element={<AppLayout />}>
    <Route path="/" element={<WrongQuestionBank />} />
    <Route path="/review" element={<ReviewSession />} />
    <Route path="*" element={<Navigate to="/" replace />} />
  </Route>
</Routes>
```

| 访问路径 | 显示页面 | 说明 |
|---|---|---|
| `/` | 错题库 `WrongQuestionBank` | 默认首页 |
| `/review` | 复习页 `ReviewSession` | 错题复习 |
| 其他路径 | 自动跳转到 `/` | 404 兜底 |

### 5.2 页面跳转方式

#### 方式一：声明式链接（类似 HTML 的 `<a>`）

```tsx
import { Link } from 'react-router-dom'

<Link to="/review">
  <Button>开始复习</Button>
</Link>
```

#### 方式二：编程式跳转

```tsx
import { useNavigate } from 'react-router-dom'

const navigate = useNavigate()

// 跳转到复习页
navigate('/review')

// 侧边栏菜单点击示例
<Menu
  onClick={({ key }) => navigate(key === 'review' ? '/review' : '/')}
/>
```

**新手理解要点**：

- `Link` 适合按钮/文字链接跳转。
- `useNavigate` 适合在函数里跳转，比如点击菜单后根据条件决定去哪。
- 所有页面都共用 `AppLayout` 布局，所以侧边栏会一直显示。

---

## 6. 页面布局

### 6.1 整体布局

文件：`src/layouts/AppLayout.tsx`

```tsx
<Layout className="min-h-screen">
  <Sidebar />
  <Layout>
    <Content className="p-6">
      <Outlet />   {/* 这里渲染当前路由对应的页面 */}
    </Content>
  </Layout>
</Layout>
```

页面结构是经典的「左侧边栏 + 右侧内容区」：

```text
+----------------------------------+
|  侧边栏        |                 |
|  · 品牌        |   内容区域       |
|  · 用户切换     |   （路由页面）    |
|  · 科目选择     |                 |
|  · 功能导航     |   WrongQuestionBank |
|  · 题型筛选     |        或        |
|  · 折叠按钮     |   ReviewSession |
+----------------------------------+
```

### 6.2 侧边栏 Sidebar

文件：`src/components/Sidebar.tsx`

侧边栏从上到下依次是：

1. **品牌区**：应用名称和图标。
2. **用户切换 `UserSwitcher`**：切换 admin / guest 账号。
3. **科目选择**：下拉框选择当前科目（数学、英语等）。
4. **功能导航菜单**：
   - 错题库（跳 `/`）
   - 错题复习（跳 `/review`）
5. **题型筛选菜单**：
   - 全部题型
   - 当前科目下的各题型
   - 支持新增/编辑/删除**自定义题型**（基础题型不可改删）
6. **折叠按钮**：收起/展开侧边栏。

### 6.3 页面内容容器

文件：`src/styles/ui.ts`

每个页面最外层用这个样式，形成「卡片式」白色容器：

```ts
export const pageContainer =
  'bg-white/[0.94] backdrop-blur-sm border border-slate-200/90 rounded-[20px] ' +
  'shadow-[0_1px_2px_rgba(15,23,42,0.04),0_16px_40px_-20px_rgba(15,23,42,0.14)] ' +
  'p-7 min-h-[calc(100vh-48px)]'
```

---

## 7. 全局状态管理（Context）

这个项目**没有使用 Redux**，全局状态用 React 自带的 Context 实现。

### 7.1 用户状态 AuthContext

文件：`src/contexts/AuthContext.tsx`

管理当前登录用户：

```tsx
interface AuthContextValue {
  user: CurrentUser | null      // 当前用户
  loading: boolean              // 是否正在加载用户信息
  isAdmin: boolean              // 是否是管理员
  sessionKey: number            // 切换用户时递增，触发列表刷新
  switchToken: (token: string) => void  // 切换账号
  refreshUser: () => Promise<void>      // 重新获取当前用户信息
}
```

**核心流程**：

```text
UserSwitcher 选择账号
    ↓
AuthContext.switchToken(token)
    ↓
localStorage 存 token + axios 更新 token + sessionKey + 1
    ↓
调用 getMe() 获取用户信息
```

**新手理解要点**：

- Token 存在 `localStorage`，刷新页面后仍然记得当前账号。
- `sessionKey` 是一个数字，每次切换账号会 +1，页面里的 `useEffect` 监听到它变化就会重新请求数据。

### 7.2 筛选状态 QuestionFilterContext

文件：`src/contexts/QuestionFilterContext.tsx`

管理侧边栏的科目和题型筛选：

```tsx
interface QuestionFilterContextValue {
  selectedSubject: number | null      // 当前选中的科目 ID
  selectedQuestionType: number | null // 当前选中的题型 ID
  collapsed: boolean                  // 侧边栏是否折叠
  typeCountVersion: number            // 题型计数刷新版本号
  onSubjectChange: (subjectId: number) => void
  onQuestionTypeChange: (typeId: number) => void
  refreshTypeCounts: () => void       // 刷新侧边栏题型计数
}
```

**关键规则**：

- 切换科目时，会自动把题型重置为「全部题型」。
- `typeCountVersion` 在添加/删除/贡献错题后 +1，触发侧边栏重新拉取题型计数。

### 7.3 使用 Context

```tsx
import { useAuth } from '../contexts/AuthContext'
import { useQuestionFilter } from '../contexts/QuestionFilterContext'

function MyComponent() {
  const { user, isAdmin } = useAuth()
  const { selectedSubject, selectedQuestionType } = useQuestionFilter()

  return <div>当前用户：{user?.username}</div>
}
```

---

## 8. 后端请求（HTTP 层）

### 8.1 axios 封装

文件：`src/utils/request.ts`

```tsx
const request: AxiosInstance = axios.create({
  baseURL: '/api',        // 所有请求自动加上 /api 前缀
  timeout: 30000,         // 30 秒超时
  headers: {
    'Content-Type': 'application/json',
  },
})
```

#### 请求拦截器

每次发请求前，自动在请求头里加上 `Authorization`：

```tsx
request.interceptors.request.use((config) => {
  if (config.headers) {
    config.headers.Authorization = authToken
  }
  return config
})
```

#### 响应拦截器

```tsx
request.interceptors.response.use(
  (response) => {
    const { data } = response
    if (data.code !== 200) {
      message.error(data.message || '请求失败')
    }
    return data   // 注意：这里直接返回 data，不是 response
  },
  (error) => {
    // 处理 403、429、网络错误等
    return Promise.reject(error)
  }
)
```

**新手理解要点**：

- 后端返回格式统一是 `{ code, message, data }`。
- `code === 200` 表示业务成功，否则弹错误提示。
- HTTP 状态码 403 表示无权限或 Token 无效。
- 页面里调用接口后，通常还要再判断一次 `res.code === 200`。

### 8.2 开发环境代理

文件：`vite.config.ts`

```ts
server: {
  port: 5173,
  proxy: {
    '/api': {
      target: 'http://localhost:8000',  // 后端地址
      changeOrigin: true,
    }
  }
}
```

前端访问 `/api/questions/...` 时，Vite 会自动代理到 `http://localhost:8000/api/questions/...`，避免跨域问题。

### 8.3 API 函数一览

#### auth.ts

```ts
export const getMe = () => request.get('/auth/me')
```

#### questions.ts

| 函数 | 请求 | 说明 |
|---|---|---|
| `getSubjects()` | `GET /questions/subjects` | 获取科目列表 |
| `getSubjectQuestionTypes(id)` | `GET /questions/subjects/{id}/types` | 获取某科目下的题型 |
| `createQuestionType(...)` | `POST /questions/subjects/{id}/types` | 新增自定义题型 |
| `updateQuestionType(...)` | `PUT /questions/question-types/{id}` | 修改题型 |
| `deleteQuestionType(id)` | `DELETE /questions/question-types/{id}` | 删除题型 |
| `getPublicWrongList(params)` | `GET /questions/public-wrong` | 获取公共错题列表 |
| `getPrivateWrongList(params)` | `GET /questions/private-wrong` | 获取个人错题列表 |
| `addPrivateWrong(data)` | `POST /questions/add-private-wrong` | 添加个人错题 |
| `batchAddPrivateWrong(data)` | `POST /questions/batch-add-private-wrong` | 批量导入个人错题 |
| `contributeToPublic(id)` | `POST /questions/contribute-to-public` | 贡献到公共库 |
| `collectToPrivate(id)` | `POST /questions/collect-to-private` | 划归到个人库 |
| `deletePrivateWrong(id)` | `DELETE /questions/private-wrong/{id}` | 删除个人错题 |
| `deletePublicWrong(id)` | `DELETE /questions/public-wrong/{id}` | 删除公共错题 |

#### export.ts

```ts
export async function downloadWrongQuestionsPdf(params: ExportPdfParams): Promise<void>
```

这个接口特殊：它直接调用 `axios.post`，设置 `responseType: 'blob'`，把返回的 PDF 文件流下载到浏览器。

---

## 9. 页面功能详解

### 9.1 错题库页面

文件：`src/pages/WrongQuestionBank.tsx`

这是应用的主页面，功能最丰富。

#### 页面状态

```tsx
const [activeTab, setActiveTab] = useState<'private' | 'public'>('private')
const [privateWrongs, setPrivateWrongs] = useState<UserPrivateWrong[]>([])
const [publicWrongs, setPublicWrongs] = useState<PublicWrongBank[]>([])
const [currentPage, setCurrentPage] = useState(1)
const [totalCount, setTotalCount] = useState(0)
```

#### 页面结构

```text
错题库中心
├── 顶部操作栏：开始复习 / 刷新 / 导出 PDF / 导入错题
├── Tabs：我的私有错题 / 全局公共错题
│   ├── 加载中：Spin
│   ├── 无数据：Empty
│   └── 有数据：WrongQuestionCard 列表 + 分页
├── 导入错题弹窗 AddQuestionModal
├── 详情弹窗 QuestionDetailModal
└── 导出 PDF 弹窗 ExportPdfModal
```

#### 数据加载流程

```text
1. 用户切换科目/题型
    ↓
2. QuestionFilterContext 里的 selectedSubject / selectedQuestionType 改变
    ↓
3. WrongQuestionBank 的 useEffect 监听 filterSignature 变化
    ↓
4. 重置到第 1 页
    ↓
5. 调用 getPrivateWrongList 或 getPublicWrongList
    ↓
6. setPrivateWrongs / setPublicWrongs 更新列表
```

#### 角色差异

- **管理员（admin）**：只能看到「公共错题库」Tab，可以删除公共错题。
- **访客（guest）**：可以看到「我的私有错题」和「全局公共错题」两个 Tab。
  - 私有错题：可删除、可贡献到公共库。
  - 公共错题：可划归到个人库，不可删除。

### 9.2 复习页面

文件：`src/pages/ReviewSession.tsx`

#### 页面结构

```text
错题复习
├── 顶部操作栏：个人/公共切换、刷新、导出 PDF
├── 进度条
├── 题目区（左侧）
├── 答案与解析区（右侧，默认隐藏）
└── 底部：上一题 / 下一题
```

#### 交互说明

- 按 **空格键**：显示/隐藏答案。
- 按 **← → 方向键**：切换上一题/下一题。
- 每换一道题，计时器自动归零。
- 最多加载 500 道题。

#### 数据加载

```text
1. 选择 source（private / public）
2. 根据 selectedSubject / selectedQuestionType 请求列表
3. setQuestions 保存题目数组
4. currentIndex 从 0 开始
```

---

## 10. 关键组件

### 10.1 错题卡片 WrongQuestionCard

文件：`src/components/WrongQuestionCard.tsx`

每张卡片展示一道错题：

- 标题区：题号、难度标签、科目、题型、做错次数。
- 内容区：题干 HTML、个人笔记。
- 操作区：详情 / 贡献 / 划归 / 删除。

根据 `type` 不同显示不同边框颜色和操作按钮：

- `private`：左边框紫色，可操作「贡献」「删除」。
- `public`：左边框靛蓝色，可操作「划归」「删除（仅 admin）」。

### 10.2 导入错题弹窗 AddQuestionModal

文件：`src/components/AddQuestionModal.tsx`

支持三种导入方式：

| 模式 | 说明 |
|---|---|
| 单题添加 | 手动填写题目、答案、解析、笔记 |
| 批量导入 - 文本分隔 | 用 `---` 分隔多题，支持 【答案】【解析】【笔记】 |
| 批量导入 - 逐条填写 | 表单方式逐条添加 |
| 批量导入 - JSON 导入 | 粘贴 JSON 数组批量导入 |

顶部需要选择科目、题型、难度，这些会应用到本批所有题目。

### 10.3 富文本编辑器 RichTextEditor

文件：`src/components/RichTextEditor.tsx`

基于 `contentEditable` 实现，支持：

- 输入文字
- Ctrl + V 粘贴截图
- 拖拽图片
- 点击上传图片

图片会转成 base64 数据 URL 插入到 HTML 中。

### 10.4 用户切换 UserSwitcher

文件：`src/components/UserSwitcher.tsx`

- 显示当前用户名和角色（管理员/访客）。
- 下拉框切换账号，切换后 `AuthContext` 会更新 Token 并刷新用户信息。

### 10.5 PDF 导出 ExportPdfModal

文件：`src/components/ExportPdfModal.tsx`

- 选择科目、错题来源、题型范围、数量、是否随机。
- 调用 `downloadWrongQuestionsPdf` 下载 PDF。
- PDF 结构：前半部分只有题目，后半部分统一附答案与解析。

---

## 11. 新手阅读代码建议

### 11.1 推荐阅读顺序

| 顺序 | 文件 | 关注重点 |
|---|---|---|
| 1 | `src/main.tsx` | Provider 嵌套顺序 |
| 2 | `src/App.tsx` | 只有两条业务路由 |
| 3 | `src/layouts/AppLayout.tsx` | 侧边栏 + 内容区 |
| 4 | `src/contexts/AuthContext.tsx` | Token、user、sessionKey |
| 5 | `src/contexts/QuestionFilterContext.tsx` | 科目/题型如何驱动列表刷新 |
| 6 | `src/utils/request.ts` | axios 基址、拦截器、错误提示 |
| 7 | `src/constants/users.ts` | Token 列表 |
| 8 | `src/api/questions.ts` + `src/api/auth.ts` | 每个按钮背后调哪个接口 |
| 9 | `src/pages/WrongQuestionBank.tsx` | 主业务页（列表、Tab、CRUD） |
| 10 | `src/pages/ReviewSession.tsx` | 复习流、键盘、计时 |
| 11 | `src/components/WrongQuestionCard.tsx` 等 | UI 如何触发贡献/划归/删除 |

### 11.2 两条核心交互线

#### 线一：加载错题库

```text
Sidebar 切换科目/题型
    ↓
QuestionFilterContext 更新
    ↓
WrongQuestionBank 的 useEffect 触发
    ↓
getPrivateWrongList / getPublicWrongList
    ↓
setPrivateWrongs / setPublicWrongs
    ↓
渲染 WrongQuestionCard 列表
```

#### 线二：贡献到公共库

```text
WrongQuestionCard 点击「贡献」
    ↓
contributeToPublic(questionId)
    ↓
成功后调用：loadPrivateWrongs / loadTabCounts / refreshTypeCounts
    ↓
页面数据刷新
```

### 11.3 调试技巧

1. **先跑起来**：后端 + `npm run dev`，用侧栏切换 admin/guest，点一遍添加、贡献、划归、复习。
2. **确认当前角色**：很多问题是因为 admin 和 guest 看到的页面不一样。
3. **看 Network 面板**：确认请求地址、参数、返回的 `code` 和 `data`。
4. **注意 `res.code === 200`**：拦截器会 toast，但页面里通常还要再判断一次。

---

## 12. 常见问题

### Q1：为什么页面一刷新就回到默认账号？

Token 存在 `localStorage` 里，`main.tsx` 启动时会读取。默认值是管理员 Token，如果之前没切换过账号就显示 admin。

### Q2：为什么 admin 看不到「我的私有错题」Tab？

管理员强制只管理公共错题库，代码里写了：

```tsx
const effectiveTab: TabKey = isAdmin ? 'public' : activeTab
```

### Q3：切换科目后为什么题型变成「全部题型」了？

`QuestionFilterContext` 的 `onSubjectChange` 里会重置 `selectedQuestionType`：

```tsx
const onSubjectChange = useCallback((subjectId: number) => {
  setSelectedSubject(subjectId)
  setSelectedQuestionType(null)
}, [])
```

### Q4：为什么有些题型可以删除，有些不行？

自定义题型（`is_custom === true`）可以编辑/删除，基础题型只读。

### Q5：后端接口返回 403 怎么办？

检查当前 Token 是否有效，或后端是否允许该角色访问该接口。Token 必须带 `Bearer ` 前缀。

---

## 13. 快速命令

```bash
# 安装依赖
npm install

# 启动开发服务器
npm run dev

# 打包
npm run build

# 预览生产包
npm run preview
```

开发环境访问：`http://localhost:5173`

需要同时启动后端服务，否则页面会因为请求不到数据而显示空状态或错误提示。
