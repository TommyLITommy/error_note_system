# TRAE 版后端仓库架构分析与学习路径

> **适用对象**：刚接触 FastAPI / 后端开发、基础较弱的新手。  
> **目标**：读完本篇后，你能独立说出这个错题管理系统后端是怎么跑起来的、每一层代码在哪里、并且知道按什么顺序去学习。

---

## 目录

1. [先看全局：这个项目是做什么的？](#1-先看全局这个项目是做什么的)
2. [技术栈一览](#2-技术栈一览)
3. [目录结构：每个文件夹放什么](#3-目录结构每个文件夹放什么)
4. [分层架构：请求是怎么被处理的](#4-分层架构请求是怎么被处理的)
5. [数据模型：七张表的关系](#5-数据模型七张表的关系)
6. [认证机制：Token 是怎么校验的](#6-认证机制token-是怎么校验的)
7. [核心接口清单](#7-核心接口清单)
8. [三条必跟的代码线](#8-三条必跟的代码线)
9. [新手学习路径（推荐 7 天）](#9-新手学习路径推荐-7-天)
10. [常见错误与排查](#10-常见错误与排查)
11. [如果要改代码，从哪下手](#11-如果要改代码从哪下手)
12. [动手练习](#12-动手练习)

---

## 1. 先看全局：这个项目是做什么的？

这个后端项目是 **“错题刷题管理系统”** 的 API 服务，它的核心职责是：

- 提供错题的增删改查接口（REST API）
- 区分 **公共错题库**（大家共享）和 **个人私有错题库**（仅自己可见）
- 支持按科目、题型筛选错题
- 支持把错题导出成 PDF
- 用固定 Token 做身份校验（不是用户名密码登录）

**一句话概括**：前端（Web / App）发来一个 HTTP 请求，后端校验身份、操作数据库、然后把结果（JSON 或 PDF）返回给前端。

---

## 2. 技术栈一览

| 技术 | 作用 | 类比理解 |
|------|------|----------|
| **FastAPI** | Web 框架，负责接收 HTTP 请求、返回响应 | 就像饭店的服务员，负责接待客人、传菜 |
| **Uvicorn** | ASGI 服务器，运行 FastAPI 应用 | 饭店的炉灶，让菜能炒起来 |
| **SQLAlchemy 2.0** | ORM 框架，把 Python 类映射成数据库表 | 翻译官，把 Python 代码翻译成 SQL |
| **Pydantic / Pydantic-Settings** | 校验请求参数、管理配置 | 门口的安检，检查客人带的东西是否合规 |
| **SQLite + aiosqlite** | 开发环境用的轻量数据库 | 一个小账本，适合本地测试 |
| **aiomysql** | 生产环境可切换 MySQL | 大账本，适合多人使用 |
| **ReportLab + Pillow** | 生成 PDF、处理图片 | 印刷厂，把错题排版打印成 PDF |
| **python-jose / passlib** | 已安装但当前未使用（预留 JWT/密码能力） | 备用工具箱 |

**为什么选 FastAPI？**

- 自动生成 Swagger 文档（访问 `/docs` 就能调试接口）
- 原生支持异步（`async / await`）
- 类型提示友好，对新手阅读代码很有帮助

---

## 3. 目录结构：每个文件夹放什么

```text
backend/
├── app/                          # 主应用代码
│   ├── __init__.py               # 包初始化，暴露关键对象
│   ├── main.py                   # 应用入口：创建 FastAPI 实例、注册路由、启动事件
│   ├── config/                   # 配置管理
│   │   ├── __init__.py
│   │   └── settings.py           # 数据库 URL、CORS、限流开关等环境配置
│   ├── database/                 # 数据库相关
│   │   ├── __init__.py
│   │   ├── database.py           # 异步引擎、会话工厂、get_db、init_db
│   │   └── seed_users.py         # 初始化 admin + 10 个 guest 用户
│   ├── dependencies/             # FastAPI 依赖（可复用的横切逻辑）
│   │   ├── __init__.py
│   │   └── auth.py               # Token 鉴权、获取当前用户、管理员校验
│   ├── models/                   # 数据库表模型（ORM）
│   │   ├── __init__.py
│   │   └── models.py             # User / Subject / QuestionType / Question 等七张表
│   ├── routers/                  # 路由层：URL 路径与处理函数映射
│   │   ├── __init__.py
│   │   ├── auth.py               # /api/auth/* 认证相关接口
│   │   └── questions.py          # /api/questions/* 错题业务接口
│   ├── schemas/                  # Pydantic 模型：请求校验、响应格式
│   │   ├── __init__.py
│   │   └── schemas.py            # 所有 Request / Response DTO
│   ├── services/                 # 业务逻辑层
│   │   ├── __init__.py
│   │   ├── question_service.py   # 错题核心业务实现
│   │   └── export_service.py     # PDF 导出：选题 + 调用 pdf_export
│   └── utils/                    # 工具函数
│       ├── __init__.py
│       ├── limiter.py            # 基于内存的 IP 限流
│       ├── html_plain.py         # HTML 转纯文本
│       ├── html_to_pdf_flowables.py  # HTML 里的图片/文字转成 PDF 元素
│       └── pdf_export.py         # 用 ReportLab 生成最终 PDF
├── sample_images/                # 示例图片（PDF 导出测试用）
├── .env                          # 环境变量文件（开发配置）
├── ARCHITECTURE.md               # 原项目架构文档
├── requirements.txt              # Python 依赖包列表
├── run.py                        # 生产式启动脚本（uvicorn，无 reload）
├── seed_data.py                  # 初始化科目和基础题型数据
├── seed_users.py                 # 独立运行：初始化用户
├── generate_sample_images.py     # 生成示例图片（可选）
└── repair_wrong_links.py         # 修复数据链接工具（可选）
```

**记忆口诀**：

- `config` 管配置，`database` 管连接
- `models` 是表，`schemas` 是模板
- `routers` 接请求，`services` 写业务
- `dependencies` 做校验，`utils` 放工具

---

## 4. 分层架构：请求是怎么被处理的

后端采用经典的分层架构。不要让“分层”这个词吓到，它其实就是把不同工作分给不同文件去做，避免所有代码挤在一个文件里。

### 4.1 请求流动图

```text
┌─────────────────────────────────────────────────────────────┐
│  前端（浏览器 / App）                                         │
│  发送 HTTP 请求：GET /api/questions/public-wrong              │
└───────────────────────┬─────────────────────────────────────┘
                        │
                        ▼
┌─────────────────────────────────────────────────────────────┐
│  Router 路由层（app/routers/questions.py）                    │
│  1. 匹配 URL 路径                                            │
│  2. 声明需要什么依赖：当前用户、数据库会话、限流               │
└───────────────────────┬─────────────────────────────────────┘
                        │
                        ▼
┌─────────────────────────────────────────────────────────────┐
│  Depends 依赖层                                              │
│  - auth.py：从请求头里拿 Token，去数据库找用户               │
│  - database.py：get_db() 给你一个数据库会话                  │
│  - limiter.py：检查这个 IP 是否请求太频繁                    │
└───────────────────────┬─────────────────────────────────────┘
                        │
                        ▼
┌─────────────────────────────────────────────────────────────┐
│  Service 业务层（app/services/question_service.py）           │
│  真正干活的地方：查库、拼接条件、处理业务逻辑                 │
└───────────────────────┬─────────────────────────────────────┘
                        │
                        ▼
┌─────────────────────────────────────────────────────────────┐
│  ORM 模型 + 数据库（app/models/models.py + SQLite/MySQL）     │
│  SQLAlchemy 把 Python 操作翻译成 SQL，再执行                 │
└───────────────────────┬─────────────────────────────────────┘
                        │
                        ▼
┌─────────────────────────────────────────────────────────────┐
│  Schema 响应模型（app/schemas/schemas.py）                    │
│  把数据库对象包装成前端需要的 JSON 格式                        │
└───────────────────────┬─────────────────────────────────────┘
                        │
                        ▼
┌─────────────────────────────────────────────────────────────┐
│  返回给前端                                                  │
│  { "code": 200, "message": "success", "data": {...} }       │
└─────────────────────────────────────────────────────────────┘
```

### 4.2 各层职责对照表

| 层级 | 文件夹 | 核心职责 | 新手常见误区 |
|------|--------|----------|--------------|
| **配置层** | `app/config/settings.py` | 读取 `.env` 里的配置，提供统一访问入口 | 不要把密码等敏感信息硬编码到业务代码 |
| **数据库层** | `app/database/database.py` | 创建异步引擎、会话工厂、`get_db` 依赖 | 不要自己 `import engine`，要用 `Depends(get_db)` |
| **模型层** | `app/models/models.py` | 定义数据库表结构、表之间的关系 | 模型只描述“表长什么样”，不写业务逻辑 |
| **Schema 层** | `app/schemas/schemas.py` | 校验请求参数、定义响应数据结构 | Schema 不是数据库表，不要搞混 |
| **依赖层** | `app/dependencies/auth.py` | 鉴权、获取当前用户、管理员校验 | 这是可被多个路由复用的“公共函数” |
| **路由层** | `app/routers/*.py` | 接收 HTTP 请求，调用 Service，返回响应 | 路由层应尽量薄，不写复杂 SQL |
| **业务层** | `app/services/*.py` | 实现具体业务逻辑 | 不要把 HTTP 相关的东西（如 Request）带进来 |
| **工具层** | `app/utils/*.py` | 限流、PDF、HTML 处理等通用工具 | 工具函数尽量独立，不依赖具体业务 |

### 4.3 一个具体例子：查询公共错题

以 `GET /api/questions/public-wrong` 为例：

1. `questions.py` 中的 `get_public_wrong_list` 函数接收到请求。
2. 它声明依赖：
   - `db: AsyncSession = Depends(get_db)` → 拿到数据库会话
   - `user_id: int = Depends(get_current_user_id)` → 拿到当前用户 ID
   - `_rate_limit: None = Depends(check_rate_limit_40)` → 检查是否限流
3. 调用 `question_service.get_public_wrong_list(db, ...)`。
4. `question_service` 里写 SQLAlchemy 查询：把 `public_wrong_bank`、`questions`、`subjects`、`question_types` 四张表 JOIN 起来。
5. 查询结果组装成 `PublicWrongBankDetail` 列表。
6. Router 把列表放进 `ResponseModel.data`，返回 JSON。

---

## 5. 数据模型：七张表的关系

数据库是后端的“核心资产”。先把表理解清楚，后面看任何接口都不会迷路。

### 5.1 七张表总览

| 表名 | 中文名 | 作用 | 关键字段 |
|------|--------|------|----------|
| `users` | 用户表 | 存储管理员和访客账号 | `id`, `username`, `role`, `api_token` |
| `subjects` | 科目表 | 数学、物理、化学、生物 | `id`, `name`, `icon`, `sort_order` |
| `question_types` | 题型表 | 每个科目下的题型 | `id`, `subject_id`, `user_id`, `name` |
| `questions` | 题目主表 | 存储题干、答案、解析、难度 | `id`, `subject_id`, `question_type_id`, `title`, `answer`, `analysis` |
| `public_wrong_bank` | 公共错题库 | 记录哪些题属于公共库 | `id`, `question_id`, `total_wrong_count`, `total_collect_count` |
| `user_private_wrong` | 个人私有错题库 | 记录哪些题被哪些用户收藏 | `id`, `user_id`, `question_id`, `wrong_count`, `source` |
| `study_progress` | 学习进度表 | 记录用户各题型做题情况 | `id`, `user_id`, `question_type_id`, `total_count`, `correct_count` |

### 5.2 核心设计思想

**题目内容只存一份，存在 `questions` 表里。**

- 公共库只存“这道题属于公共库”这个关系 → `public_wrong_bank`
- 私有库只存“这道题归某个用户”这个关系 → `user_private_wrong`

这样做的好处是：同一道题既可以在公共库，也可以被很多人收藏到私有库，但内容只有一份，不会重复。

### 5.3 表关系图

```text
subjects（科目）
    │
    ├── 1 : N ── question_types（题型）
    │
    └── 1 : N ── questions（题目）

questions（题目）
    │
    ├── 1 : 0/1 ── public_wrong_bank（公共库归属）
    │
    └── 1 : N ── user_private_wrong（多个用户的私有归属）

users（用户）
    │
    └── 1 : N ── user_private_wrong（一个人可有多道私有错题）
```

### 5.4 题型表的“user_id”玄机

`question_types` 表的 `user_id` 字段很重要：

- `user_id IS NULL`：这是 **系统基础题型**，所有人都能看到，但 **不能修改、不能删除**。
- `user_id = 1`（或任意用户 ID）：这是 **该用户的自定义题型**，只有本人能看到、能改、能删。

这种设计让“系统默认题型”和“用户自定义题型”共用一张表，通过 `user_id` 区分。

### 5.5 错题计数逻辑（容易考）

在 `question_service.get_question_type_wrong_count` 中：

- **管理员（admin）**：只统计公共库里的错题数。
- **访客（guest）**：统计“个人私有错题 ∪ 公共错题”，并去重。

也就是说，guest 看到某题型下有 5 道公共错题、3 道自己的私有错题，如果其中有 1 道重合，最终显示 7 道，而不是 8 道。

---

## 6. 认证机制：Token 是怎么校验的

### 6.1 不是 JWT，是整串 Token 比对

很多教程一上来就讲 JWT，这个项目为了简化，用的是 **固定 Token 比对**：

- 请求头里带：`Authorization: Bearer error-note-admin-token`
- 后端把这一整串和 `users.api_token` 字段做等值比较
- 找到了就放行，找不到就返回 403

### 6.2 三种依赖函数

在 `app/dependencies/auth.py` 里：

| 函数 | 作用 | 用法 |
|------|------|------|
| `get_current_user` | 根据 Token 拿到完整 User 对象 | 需要用户信息时使用 |
| `get_current_user_id` | 只拿到用户 ID | 大多数写操作只需要 ID |
| `require_admin` | 校验当前用户 role 必须是 admin | 删除公共库等管理员操作 |

### 6.3 内置测试账号

运行后端时会自动初始化这些用户（见 `app/database/seed_users.py`）：

| 角色 | 用户名 | Token |
|------|--------|-------|
| admin | admin | `Bearer error-note-admin-token` |
| guest | guest1 | `Bearer error-note-guest-01` |
| guest | guest2 | `Bearer error-note-guest-02` |
| ... | ... | ... |
| guest | guest10 | `Bearer error-note-guest-10` |

**重要**：Token 必须 **完整** 携带，包括前面的 `Bearer ` 四个字符和空格。

---

## 7. 核心接口清单

启动服务后，访问 `http://localhost:8000/docs` 可以看到所有接口，并直接调试。

### 7.1 认证接口 `/api/auth`

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/me` | 返回当前 Token 对应的用户信息 |

### 7.2 错题接口 `/api/questions`

#### 科目与题型

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/subjects` | 所有科目列表 |
| GET | `/subjects/{id}/types` | 某科目下可见题型（基础 + 本人自定义） |
| POST | `/subjects/{id}/types` | 新增本人自定义题型 |
| PUT | `/question-types/{id}` | 修改本人自定义题型 |
| DELETE | `/question-types/{id}` | 删除本人自定义题型 |
| GET | `/question-types/{id}/count` | 某题型下当前用户可见错题数 |

#### 题目

| 方法 | 路径 | 说明 |
|------|------|------|
| POST | `/` | 新建题库题目 |

#### 公共错题库

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/public-wrong` | 公共错题列表（支持按科目、题型筛选） |
| POST | `/contribute-to-public` | 把一道题贡献到公共库 |
| DELETE | `/public-wrong/{id}` | 从公共库移除（仅 admin） |

#### 个人私有错题库

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/private-wrong` | 个人错题列表 |
| POST | `/collect-to-private` | 把公共题收藏到个人库 |
| POST | `/add-private-wrong` | 手动添加个人错题 |
| POST | `/batch-add-private-wrong` | 批量添加个人错题（最多 50 条） |
| POST | `/repair-orphan-wrongs` | 把题库中还没进个人库的题目补录进来 |
| DELETE | `/private-wrong/{id}` | 删除个人错题（仅本人） |

#### 导出

| 方法 | 路径 | 说明 |
|------|------|------|
| POST | `/export/pdf` | 导出错题为 PDF 文件 |

### 7.3 统一响应格式

绝大多数接口返回：

```json
{
  "code": 200,
  "message": "success",
  "data": { ... }
}
```

**注意**：业务失败时也可能返回 HTTP 200，但 `code` 不是 200。例如：

```json
{
  "code": 404,
  "message": "题目不存在",
  "data": null
}
```

只有 PDF 导出接口会返回 `application/pdf` 二进制流。

---

## 8. 三条必跟的代码线

新手读代码最怕“东看一点西看一点”。下面给出三条 **完整请求链路**，跟完这三条，后端核心逻辑就通了。

### 8.1 第一条：查列表（读）

**接口**：`GET /api/questions/public-wrong`

```text
app/routers/questions.py
  └── get_public_wrong_list()
      └── question_service.get_public_wrong_list(db, subject_id, question_type_id, skip, limit)
          └── 执行 SQLAlchemy JOIN 查询
          └── 组装 PublicWrongBankDetail
      └── question_service.count_public_wrong(...)
      └── return ResponseModel(data={"public_wrongs": [...], "total": ...})
```

**学习重点**：

- 看 SQLAlchemy 怎么用 `join` 和 `outerjoin` 连表
- 看 `select(PublicWrongBank, Question, Subject, QuestionType)` 一次查多个表
- 看结果怎么从 ORM 对象转成 Pydantic `PublicWrongBankDetail`

### 8.2 第二条：写个人错题（写）

**接口**：`POST /api/questions/add-private-wrong`

```text
app/routers/questions.py
  └── add_private_wrong()
      └── question_service.add_private_wrong(db, user_id, req)
          └── QuestionService.ensure_usable_question_type(...)  # 校验题型
          └── 创建 Question 记录
          └── 创建 UserPrivateWrong 记录
      └── return ResponseModel(message="个人错题添加成功")
```

**学习重点**：

- 为什么先创建 `Question`，再创建 `UserPrivateWrong`？
- `ensure_usable_question_type` 做了哪些校验？
- 数据库写入后为什么要 `await db.commit()` 和 `await db.refresh()`？

### 8.3 第三条：贡献到公共库（状态变更）

**接口**：`POST /api/questions/contribute-to-public`

```text
app/routers/questions.py
  └── contribute_to_public()
      └── question_service.contribute_to_public(db, user_id, req.question_id)
          └── 检查题目是否存在
          └── 检查是否已在公共库
          └── 已存在：total_wrong_count += 1
          └── 不存在：新建 PublicWrongBank，并设置 question.is_public = True
      └── return ResponseModel(message="已成功贡献到公共错题库")
```

**学习重点**：

- “存在就加 1，不存在就新建”这种模式很常见
- `is_public` 字段和 `public_wrong_bank` 表是配合使用的

### 8.4 bonus：理解权限边界

**接口**：`DELETE /api/questions/public-wrong/{id}`

- 路由里用的是 `user: User = Depends(require_admin)`
- 只有 role=admin 的用户能删公共库
- 删除时只删 `public_wrong_bank` 记录，不删 `questions` 里的题目内容

---

## 9. 新手学习路径（推荐 7 天）

### 第 0 天：前置知识（如果你还不会）

**必须会的基础**：

- Python 基础语法（函数、类、列表推导式）
- HTTP 基础（GET / POST / DELETE 是什么意思）
- 数据库基础（表、主键、外键、JOIN）

**推荐资料**：

- FastAPI 官方教程（中文）：https://fastapi.tiangolo.com/zh/
- SQLAlchemy 2.0 入门：官方文档的“Tutorial”部分

### 第 1 天：把项目跑起来

1. 进入 `backend` 目录
2. 创建虚拟环境：`python -m venv venv`
3. 激活虚拟环境
4. 安装依赖：`pip install -r requirements.txt --no-cache-dir`
5. 初始化数据：`python seed_data.py`
6. 启动服务：`python -m app.main`
7. 打开浏览器访问 `http://localhost:8000/docs`

**当天目标**：能成功启动，看到 Swagger 页面。

### 第 2 天：读启动文件和配置

按顺序读：

1. `app/main.py`
2. `app/config/settings.py`
3. `run.py`

**思考问题**：

- `app/main.py` 里的 `startup_event` 做了什么？
- `.env` 和 `settings.py` 是什么关系？
- `run.py` 和 `python -m app.main` 有什么区别？

### 第 3 天：读数据库和模型

按顺序读：

1. `app/database/database.py`
2. `app/database/seed_users.py`
3. `app/models/models.py`

**思考问题**：

- `get_db()` 为什么要用 `async with`？
- `Base` 是什么？
- 七张表之间有什么关系？
- `question_types.user_id` 为空和不为空分别代表什么？

### 第 4 天：读认证和 Schema

按顺序读：

1. `app/dependencies/auth.py`
2. `app/schemas/schemas.py`

**思考问题**：

- Token 是怎么校验的？
- `ResponseModel` 长什么样？
- `QuestionCreate` 和 `QuestionOut` 有什么区别？
- `from_attributes = True` 是什么意思？

### 第 5 天：读路由层

按顺序读：

1. `app/routers/auth.py`
2. `app/routers/questions.py`

**思考问题**：

- 每个路由函数都依赖了什么？
- `response_model=ResponseModel` 有什么用？
- 为什么有的接口返回 `ResponseModel(code=400, ...)`？
- PDF 导出接口为什么返回 `StreamingResponse`？

### 第 6 天：读业务层和工具层

按顺序读：

1. `app/services/question_service.py`（重点！）
2. `app/services/export_service.py`
3. `app/utils/limiter.py`
4. `app/utils/pdf_export.py`（可选，了解即可）

**思考问题**：

- Service 层和 Router 层的分工是什么？
- `get_question_type_wrong_count` 为什么对 admin 和 guest 统计方式不同？
- 限流器是怎么实现的？
- PDF 导出流程分几步？

### 第 7 天：动手调试

1. 在 Swagger 用 admin Token 调用 `/api/auth/me`，确认身份
2. 用 admin Token 创建一道题（`POST /api/questions/`）
3. 用 guest Token 把它加入个人错题库（`POST /api/questions/add-private-wrong`）
4. 用 guest Token 把它贡献到公共库（`POST /api/questions/contribute-to-public`）
5. 分别用 admin 和 guest 查看 `/api/questions/public-wrong`
6. 尝试用 guest Token 调用 `DELETE /api/questions/public-wrong/{id}`，看是否被 403 拒绝

**当天目标**：能用 Token 走通“创建 → 私有 → 公共 → 删除权限”完整链路。

### 后续进阶建议

- 给 `/api/questions/export/pdf` 增加按难度筛选参数
- 给 `Question` 增加一个 `tags` 字段，并实现相关接口
- 把 SQLite 切换成 MySQL
- 学习 Alembic 做数据库迁移
- 把固定 Token 改成真正的 JWT 登录（较难，建议放最后）

---

## 10. 常见错误与排查

### 10.1 启动相关

| 现象 | 可能原因 | 解决方法 |
|------|----------|----------|
| `ModuleNotFoundError: No module named 'fastapi'` | 没安装依赖或没在虚拟环境里 | `pip install -r requirements.txt` |
| `ModuleNotFoundError: No module named 'app'` | 没在 `backend/` 目录下启动 | `cd backend` 后再运行 |
| 端口 8000 被占用 | 已有另一个服务占用了 | 杀掉旧进程，或换端口 |
| SQLite 数据库文件找不到 | `DATABASE_URL` 是相对路径，启动目录不对 | 确保在 `backend/` 下启动 |

### 10.2 接口调试相关

| 现象 | 可能原因 | 解决方法 |
|------|----------|----------|
| 返回 `403 缺少 Authorization 请求头` | 没传 Token | 在请求头加 `Authorization: Bearer xxx` |
| 返回 `403 Token 鉴权失败` | Token 写错了，或少了 `Bearer ` | 检查 Token 是否完整 |
| 业务失败但返回 HTTP 200 | 项目约定用 `code` 字段表示业务状态 | 看 `body.code` 和 `body.message` |
| 返回 `404 题目不存在` | `question_id` 不存在 | 先用 `/public-wrong` 或 `/private-wrong` 查 ID |
| PDF 导出中文乱码 | 系统缺少中文字体 | Windows 通常自带微软雅黑；Linux 需安装中文字体 |

### 10.3 数据库相关

| 现象 | 可能原因 | 解决方法 |
|------|----------|----------|
| 改了模型后表结构没变 | 项目没有 Alembic，`create_all` 不会 ALTER 旧表 | 删除 `.db` 文件重新初始化，或手动改表 |
| `seed_data.py` 运行后没数据 | `subjects` 表已有数据 | 这是正常保护机制，会提示“已有数据，跳过” |
| 题型计数和预期不一致 | admin 和 guest 统计逻辑不同 | 回看 5.5 节 |

### 10.4 权限相关

| 现象 | 可能原因 | 解决方法 |
|------|----------|----------|
| guest 看不到 admin 的私有错题 | 私有错题本来就该隔离 | 用同一用户操作 |
| 无法删除基础题型 | 基础题型是系统只读 | 只能删除 `user_id` 不为空的自定义题型 |
| 无法删除某自定义题型 | 该题型下还有题目 | 先处理题目，再删题型 |

---

## 11. 如果要改代码，从哪下手

### 11.1 新增一个接口的标准流程

**顺序：Schema → Service → Router → 文档/测试**

以“新增按关键词搜索题目”为例：

1. **Schema 层**：在 `app/schemas/schemas.py` 里定义：
   - 请求模型 `QuestionSearchRequest`
   - 响应模型（可复用 `QuestionDetail`）
2. **Service 层**：在 `app/services/question_service.py` 里新增：
   - `search_questions(db, keyword, ...)` 方法
3. **Router 层**：在 `app/routers/questions.py` 里新增：
   - `@router.get("/search")` 或 `@router.post("/search")`
   - 调用 Service，返回 `ResponseModel`
4. **验证**：启动后用 Swagger 测试新接口

### 11.2 修改字段的标准流程

**顺序：Model → Schema → Service → Router → 客户端/前端**

以“给题目增加 `tags` 标签字段”为例：

1. **Model**：在 `app/models/models.py` 的 `Question` 类里加 `tags = Column(Text, nullable=True)`
2. **Schema**：在 `QuestionBase` / `QuestionOut` / `QuestionDetail` 里加 `tags: Optional[str] = None`
3. **Service**：在创建/更新逻辑里处理 `tags`
4. **Router**：如果新增接口则加路由，否则旧接口自动生效
5. **前端**：同步修改前端类型定义和展示逻辑

**注意**：改了 Model 后，需要删除旧数据库文件（或用 SQL 手动 ALTER），因为项目没有 Alembic。

### 11.3 切换数据库

把 `.env` 里的：

```env
DATABASE_URL=sqlite+aiosqlite:///./error_note.db
```

改成：

```env
DATABASE_URL=mysql+aiomysql://用户名:密码@localhost/数据库名
```

并确保：

- MySQL 已启动
- 数据库已创建
- 用户名密码正确

### 11.4 不建议新手一上来就改的地方

- **鉴权机制**：改成 JWT 会波及所有客户端，改动面大
- **数据库表关系大改**：容易破坏现有数据
- **限流器**：当前是内存实现，多 worker 场景下需要改 Redis 等分布式方案

---

## 12. 动手练习

### 练习 1：读懂一条请求的完整链路

目标：能在白纸上画出 `POST /api/questions/add-private-wrong` 的完整调用链。

要求：

- 写出经过的文件和函数名
- 写出创建了哪些表记录
- 写出每个依赖的作用

### 练习 2：给公共错题列表加排序

目标：让 `GET /api/questions/public-wrong` 支持按 `total_wrong_count` 升序或降序。

提示：

- 在 Schema 里加一个 `sort_order: Literal["asc", "desc"]` 参数
- 在 Service 的 `get_public_wrong_list` 里根据参数决定 `.order_by(...)` 的方向

### 练习 3：实现学习进度接口

目标：给 `study_progress` 表增加查询接口。

要求：

- 新增 `GET /api/questions/study-progress`
- 返回当前用户所有题型的学习进度
- 需要新增 Schema 和 Service 方法

### 练习 4：写一份接口测试清单

目标：把 Swagger 里的关键接口用 curl 或 Postman 测一遍。

至少覆盖：

- 获取科目列表
- 获取某科目题型
- 创建题目
- 添加私有错题
- 贡献到公共库
- 导出 PDF

### 练习 5：尝试改一个 bug

当前 `create_question` 的 `contributor_id` 被写死为 1。尝试改成当前登录用户的 ID。

提示：需要修改 `app/routers/questions.py` 的 `create_question` 函数，把 `user_id` 传给 Service。

---

## 写在最后

学习后端最重要的是 **“跟请求”**。不要一开始就通读所有文件，而是：

1. 找到一个接口
2. 从 Router 开始
3. 一层一层往下点
4. 遇到不会的 SQLAlchemy / Pydantic 语法，再去查文档

这个项目的代码量不大，但分层清晰，非常适合新手练习。坚持按上面的 7 天路线走一遍，再动手做几个练习，你就能独立看懂并修改这个后端了。

祝学习顺利！

