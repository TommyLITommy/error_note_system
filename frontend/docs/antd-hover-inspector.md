# Ant Design / Tailwind 组件悬停检查器 — 实现原理

便于后续查阅：鼠标移到页面元素上时，高亮该元素并弹出检查面板。

## 面板展示什么

悬停时检查面板分四块：

| 区块 | 内容 | 示例 |
|------|------|------|
| **组件身份** | Ant Design 组件名；非 antd 则显示 DOM 标签 | `Button` / `<div>` |
| **Layout** | 浏览器最终计算后的布局值 | `display: flex`、`padding: 24px`、`320 × 48` |
| **Tailwind** | 元素上的 Tailwind 工具类（绿色 chip） | `flex`、`p-6`、`min-h-screen` |
| **Custom CSS** | 项目自定义 class | `.page-container`、`.question-card` |

> **注意**：Layout 是计算后的像素/关键字结果；Tailwind 是源码里写的 class。例如写了 `p-6`，Layout 可能显示 `padding: 24px`，两者对照着看最有用。

## 相关文件

| 文件 | 作用 |
|------|------|
| `src/components/AntdHoverInspector.tsx` | 核心逻辑：监听鼠标、解析 class / 计算样式、展示面板 |
| `src/main.tsx` | 全局挂载 `<AntdHoverInspector />` |
| `src/index.css` | 高亮描边、开关按钮、检查面板样式 |

## 演进思路（两版能力）

### v1：只认 Ant Design

- 根据 `ant-*` class 映射出组件名（如 `ant-btn` → `Button`）
- 弹出一行提示：`Ant Design · Button`

### v2：追加 Layout + Tailwind（当前）

在 v1 基础上扩展，仍**零侵入业务代码**：

1. **Layout**：用 `getComputedStyle` + `getBoundingClientRect` 读最终布局
2. **Tailwind**：从 `className` 里启发式筛出工具类
3. **Custom CSS**：剩下的非 antd、非 Tailwind class 单独列出
4. **命中范围扩大**：不只 antd，带 Tailwind / 自定义 class 的节点也能检查

## 设计思路

**不改业务组件**，也不用给每个元素包一层 `Tooltip`。

利用 DOM 上的 class 与 `getComputedStyle`，在 document 上做“元素嗅探”：

```
鼠标移动
  → 取 e.target
  → 向上查找「有意义」的节点（antd / Tailwind / 自定义 class）
  → 解析 Ant Design 名 + Tailwind 类 + 布局计算值
  → 高亮元素 + 固定定位检查面板
```

## 挂载方式

在 `main.tsx` 中与应用同级挂载，保证全站路由都生效：

```tsx
<AuthProvider>
  <App />
  <AntdHoverInspector />
</AuthProvider>
```

提示 UI 通过 `createPortal(..., document.body)` 挂到 `body`，避免被侧边栏、`overflow: hidden` 等裁切。

右下角开关文案为「检查器 · 开 / 关」，可随时关闭监听。

## 命中规则

`findInspectTarget` 从 `e.target` 向上走，遇到第一个「有意义」节点即返回：

| 条件 | 说明 |
|------|------|
| 带 `ant-*` class | 识别为 Ant Design 组件 |
| 带 Tailwind 工具类 | 如 `flex`、`p-6`、`min-h-screen` |
| 带自定义 class | 如 `page-container`、`brand-logo`（排除 css-modules 哈希） |

落在检查器自身（`.antd-hover-inspector`）上时忽略，避免面板干扰。

## 面板内容详解

### 1. 组件身份

- 有 antd class → 紫色标签 `Ant Design` + 组件名（如 `Button`）
- 否则 → 青色标签 `DOM` + 标签名（如 `<div>`）

### 2. Layout（计算样式）

通过 `window.getComputedStyle(el)` + `getBoundingClientRect()` 读取：

| 字段 | 来源 | 说明 |
|------|------|------|
| `display` | `cs.display` | 如 `flex` / `block` / `grid` |
| `position` | `cs.position` | 如 `static` / `relative` / `sticky` |
| `size` | `rect.width × rect.height` | 取整后的像素尺寸 |
| `padding` / `margin` | 四边简写 | 四边相同则只显示一个值；上下相同、左右相同则显示两项 |
| `gap` | `rowGap` / `columnGap` | 仅 flex/grid 且非 0 时显示 |
| `flex` / `grid` | 方向、align、justify 等 | 有意义时才显示摘要 |
| `box` | `box-sizing` | 通常为 `border-box` |

这些是**浏览器最终计算值**，可能来自 Tailwind、antd 默认样式或自定义 CSS 的叠加结果。

核心函数：`readLayout(el)`。

### 3. Tailwind

从元素 `className` 中筛出工具类（函数：`extractClasses` → `isTailwindClass`）：

```
className 拆分
  → 跳过 ant-* / antd-hover*
  → 剥掉变体前缀（hover: / md: / dark: …）
  → 与白名单比对
      · TW_EXACT：flex、relative、items-center…
      · TW_PREFIXES：p-、m-、w-、text-、bg-…
      · 任意值：w-[32px]、bg-[#fff]
  → 命中 → Tailwind 区（绿色 chip）
  → 未命中 → Custom CSS 区
```

### 4. Custom CSS

既不是 `ant-*` 也不是 Tailwind 的 class（如 `.page-container`、`.question-card`），单独一节展示，方便对照 `index.css` 里的手写样式。

## Ant Design class → 组件名

映射表：`ANTD_CLASS_MAP`。按前缀**长度从长到短**匹配，避免 `ant-layout-sider` 被误判成 `Layout`。

| class 前缀 | 显示名 |
|------------|--------|
| `ant-btn` | Button |
| `ant-card` | Card |
| `ant-tabs` | Tabs |
| `ant-layout-sider` | Layout.Sider |
| `ant-form-item` | Form.Item |

完整列表见 `AntdHoverInspector.tsx` 源码。

## 为什么用「全局嗅探」而不是包 Tooltip？

| 方案 | 缺点 |
|------|------|
| 每个用法外包 `<Tooltip title="Button">` | 改动面大；`disabled` 按钮需再包一层；Modal/Layout 易出布局问题 |
| 重导出带 Label 的 antd 封装 | 要改全站 import；嵌套 Tooltip 冲突 |
| **全局 class + computed style 嗅探（当前）** | 零侵入业务代码；能同时展示组件名、布局、Tailwind |

## 局限与注意

1. **antd 依赖 class 约定**：升级 antd 若改命名，需更新 `ANTD_CLASS_MAP`。
2. **Tailwind 为启发式识别**：未收录的冷门工具类可能落在 Custom CSS；可在 `TW_EXACT` / `TW_PREFIXES` / `TW_VARIANTS` 中补充。
3. **Layout ≠ Tailwind 原文**：`p-6` 在 Layout 里可能显示为 `24px`，这是预期行为。
4. **大容器**：空白区域可能命中 `Layout` / 外层 `div`；移到更具体的子节点会更准确。
5. **学习/调试用途**：正式上线可从 `main.tsx` 去掉挂载，或默认 `enabled = false`。

## 快速扩展

| 需求 | 改哪里 |
|------|--------|
| 识别新的 antd 组件 | `ANTD_CLASS_MAP` |
| 识别更多 Tailwind 类 | `TW_EXACT` / `TW_PREFIXES` / `TW_VARIANTS` |
| 面板多显示一项布局字段 | `readLayout` + 面板 JSX |
| 调整面板外观 | `index.css` 中 `.antd-hover-tip*` |

## 一句话总结

> 利用 DOM class 与 `getComputedStyle`，在 document 上做鼠标嗅探：先认 Ant Design 组件名，再展示布局计算值和 Tailwind / 自定义样式，便于对照学习页面是怎么搭出来的。
