# 样式策略：Tailwind 优先

业务页面样式尽量用 **Tailwind 工具类**；`index.css` 只保留 Tailwind 无法干净表达的部分。

## 分工

| 位置 | 放什么 |
|------|--------|
| 组件 `className` / `src/styles/ui.ts` | 页面布局、品牌区、页头、列表底、计时器、检查器 UI 等 |
| `src/index.css` | 全局 `body` 背景、滚动条、**antd 内部穿透**、富文本伪元素、检查器高亮 class |

## 共用 class 字符串

跨页面复用的组合写在 `src/styles/ui.ts`，例如：

- `pageContainer` / `pageHeaderIcon` / `pageTitle` / `pageSubtitle`
- `brandLogo` / `brandTitle` / `brandSub`
- `userAvatarDefault` / `userAvatarAdmin`
- `questionListSurface` / `questionCardPrivate` / `questionCardPublic`
- `reviewTimer` / `reviewPanel` / `appSider`

在 JSX 中：`className={pageContainer}`。

## 为何还留 CSS？

1. **Ant Design 深层节点**（如 `.ant-card-head`、`.ant-menu-item`）——无法在业务 JSX 上直接写 class  
2. **伪元素**（`::-webkit-scrollbar`、`:empty::before`、`::selection`）  
3. **运行时动态 class**（`.antd-hover-highlight` 由检查器 `classList.add` 挂到任意 DOM）  
4. **品牌渐变按钮等全局 antd 主题润色**（`.ant-btn-primary` 等）

`.app-sider` / `.question-card` 仍作为「钩子 class」保留，供上述穿透选择器使用；外观布局已尽量迁到 Tailwind。

## 和悬停检查器的关系

迁移后，悬停面板的 **Tailwind** 区会显示更多工具类；残留的 `app-sider`、`question-card`、`rich-content` 等会出现在 **Custom CSS** 区，属预期。
