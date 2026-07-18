# 微信小程序前端（frontend_wechat_mimiprogram）

对齐 Web 端（`frontend/`）的错题管理系统：**在线直连后端 API**，无本地离线库。

## 环境要求

- [微信开发者工具](https://developers.weixin.qq.com/miniprogram/dev/devtools/download.html)
- 本仓库后端已启动（默认 `http://127.0.0.1:8000`）

## 打开工程

1. 微信开发者工具 → **导入项目**
2. 目录选择本文件夹 `frontend_wechat_mimiprogram`
3. AppID 可用测试号，或保持 `touristappid`
4. 详情 → 本地设置 → 勾选 **不校验合法域名、web-view（业务域名）、TLS 版本以及 HTTPS 证书**（开发期）

## 配置 API 地址

编辑 `utils/constants.js`：

```js
const API_BASE_URL = 'http://127.0.0.1:8000/api/'
```

- 模拟器 / 开发者工具：可用 `127.0.0.1`
- **真机预览**：改为电脑局域网 IP，例如 `http://192.168.1.8:8000/api/`，并保证手机与电脑同一网段

## 功能对照（相对 Web）

| Web | 小程序 |
|---|---|
| 侧栏筛选 + 用户切换 | `pages/filter` |
| 错题库页 | Tab「错题库」`pages/bank` |
| 复习页 | Tab「错题复习」`pages/review` |
| 添加 / 导出 / 详情弹窗 | 独立页 `add` / `export` / `detail` |
| Auth + Filter Context | `store/appStore.js` |
| axios | `utils/request.js`（`wx.request`） |
| PDF 浏览器下载 | 写入本地文件 + `wx.openDocument` |

固定 Token（admin + guest1–10）与 Web / 后端种子一致。

## 架构说明

见 [ARCHITECTURE.md](./ARCHITECTURE.md)。
