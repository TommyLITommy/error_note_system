# 后端架构入门指南（backend）

本文只讲 **FastAPI 后端**。Web / Android / iOS 请看各自目录下的 `ARCHITECTURE.md`。总览索引见仓库根目录 [`PROJECT_ARCHITECTURE_GUIDE.md`](../PROJECT_ARCHITECTURE_GUIDE.md)。

> **先读代码？** 直接跳到 [§11 如何阅读工程代码](#11-如何阅读工程代码)：含阅读方法、顺序表、必跟代码线、重要关注点与核心点。

## 1. 后端一句话说明

`backend/` 提供错题管理系统的 REST API：科目/题型、个人私有错题库、公共错题库、Token 鉴权、PDF 导出。默认用 SQLite，可切换 MySQL。

## 2. 目录结构

```text
backend/
├── app/
│   ├── config/          # 配置读取
│   ├── database/        # SQLAlchemy async 引擎、会话、种子用户
│   ├── dependencies/    # FastAPI 依赖：鉴权、管理员校验
│   ├── models/          # SQLAlchemy ORM 模型
│   ├── routers/         # FastAPI 路由
│   ├── schemas/         # Pydantic 请求/响应模型
│   ├── services/        # 业务逻辑层
│   └── utils/           # 限流、PDF、HTML 处理
├── requirements.txt
├── run.py               # 生产式启动
└── seed_data.py         # 科目/题型种子
```

相关脚本（可选）：`seed_users.py`、`generate_sample_images.py`、`repair_wrong_links.py`。

## 3. 启动与生命周期

开发：

```bash
cd backend
python -m venv venv
# Windows: venv\Scripts\activate
# macOS/Linux: source venv/bin/activate
pip install -r requirements.txt --no-cache-dir
python seed_data.py
python -m app.main
```

生产式：`python run.py`（`uvicorn`，无 reload，单 worker）。

`app/main.py` 启动时：

1. 读配置、挂 CORS
2. 注册 `questions_router`、`auth_router`
3. `init_db()` → `create_all`
4. `seed_users()` → 1 个 admin + 10 个 guest（仅 users 表为空时）

API 文档：`http://localhost:8000/docs`

注意：`DATABASE_URL=sqlite+aiosqlite:///./error_note.db` 相对 **当前工作目录**，请在 `backend/` 下启动。

## 4. 分层架构

```text
HTTP Request
    ↓
Router（routers/）
    ↓
Depends：鉴权 / 限流 / get_db
    ↓
Service（services/）
    ↓
SQLAlchemy AsyncSession + ORM Model
    ↓
ResponseModel 或 PDF 二进制流
```

| 层 | 路径 | 职责 |
|---|---|---|
| 配置 | `app/config/settings.py` | DB、CORS、限流说明字符串 |
| 数据库 | `app/database/database.py` | engine、session、`get_db`、`init_db` |
| 模型 | `app/models/models.py` | ORM 表 |
| Schema | `app/schemas/schemas.py` | 请求校验与响应 DTO |
| 依赖 | `app/dependencies/auth.py` | Token → User |
| 路由 | `app/routers/*.py` | HTTP 路径 |
| 服务 | `app/services/*.py` | 业务逻辑 |
| 工具 | `app/utils/*.py` | 限流、PDF |

## 5. 数据模型

| 表 | 说明 |
|---|---|
| `users` | 用户名、角色、`api_token`（含 Bearer 前缀） |
| `subjects` | 科目 |
| `question_types` | 题型，FK → subjects；`user_id` 空=种子基础题型（全员只读），非空=该用户私有自定义 |
| `questions` | 题目主表：题干/答案/解析/难度 |
| `public_wrong_bank` | 公共错题归属，`question_id` unique |
| `user_private_wrong` | 个人错题归属（`user_id` 无 FK） |
| `study_progress` | 学习进度（服务层有方法，当前无路由） |

关系：

```text
subjects 1 ── n question_types / questions
questions 1 ── 0/1 public_wrong_bank
questions 1 ── n user_private_wrong
```

核心设计：`questions` 存内容；公共/私有库存“归属关系”。

## 6. 鉴权

文件：`app/dependencies/auth.py`

- 不是 JWT 登录；请求头 `Authorization` 整串与 `users.api_token` 比对
- 示例：`Authorization: Bearer error-note-admin-token`
- `get_current_user` / `get_current_user_id` / `require_admin`
- 仅有 `GET /api/auth/me`，无 register/login

种子 Token（`app/database/seed_users.py`）：

- admin：`Bearer error-note-admin-token`
- guest1–10：`Bearer error-note-guest-01` … `guest-10`

## 7. API 列表

### 认证 ` /api/auth`

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/me` | 当前 Token 对应用户 |

### 错题 ` /api/questions`

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/subjects` | 科目列表 |
| GET | `/subjects/{id}/types` | 题型列表：基础题型 + **当前用户**自定义题型（含可见错题数） |
| POST | `/subjects/{id}/types` | 新增本人自定义题型 |
| PUT | `/question-types/{id}` | 重命名/改描述（仅本人自定义；基础题型不可改） |
| DELETE | `/question-types/{id}` | 删除本人自定义题型（仍有题目引用则拒绝） |
| GET | `/question-types/{id}/count` | 题型可见数量 |
| POST | `/` | 新建题库题目 |
| GET | `/public-wrong` | 公共错题列表 |
| POST | `/contribute-to-public` | 贡献到公共库 |
| GET | `/private-wrong` | 个人错题列表 |
| POST | `/collect-to-private` | 划归到个人库 |
| POST | `/add-private-wrong` | 手动添加个人错题 |
| POST | `/batch-add-private-wrong` | 批量添加（≤50） |
| POST | `/repair-orphan-wrongs` | 补录孤儿私有错题（语义激进） |
| DELETE | `/private-wrong/{id}` | 删个人错题（本人） |
| DELETE | `/public-wrong/{id}` | 删公共错题（管理员） |
| POST | `/export/pdf` | 导出 PDF 流 |

统一响应（多数接口）：

```json
{ "code": 200, "message": "success", "data": {} }
```

注意：业务失败时常仍 HTTP 200，靠 `code` 判断。PDF 成功时直接返回 `application/pdf`。

## 8. Service 层要点

文件：`app/services/question_service.py`

| 方法 | 说明 |
|---|---|
| `get_question_type_wrong_count` | admin 只算公共；guest 算个人∪公共去重 |
| `contribute_to_public` | 已存在则 `total_wrong_count+1`，否则新建并 `is_public=True` |
| `collect_to_private` | 写入私有库并增加 `total_collect_count` |
| `add_private_wrong` | 先建 `Question`，再建 `UserPrivateWrong` |
| `delete_public_wrong` | 只删公共记录，不删题目主表 |

有实现但未挂路由：

- `auto_add_wrong_on_mistake`
- `update_study_progress`

PDF：`export_service.py` 收集题目 → `pdf_export.py` 生成；admin 强制 `source=public`。

## 9. 限流

`app/utils/limiter.py`：内存 IP 限流（60 秒窗口）。

| Depends | 实际阈值 | 用途 |
|---|---|---|
| `check_rate_limit_40` | 40/min | 查询 |
| `check_rate_limit_15` | 15/min | 写操作 |
| `check_rate_limit_30` | 30/min | PDF 导出 |

`settings.RATE_LIMIT_*` 字符串目前未被 limiter 读取；README 若写 3/min 导出，以代码为准。

## 10. 与客户端的关系（后端视角）

- **没有专用离线同步协议**（无 cursor / 冲突合并 / since 增量）。
- 客户端用普通 REST 拉列表、写操作；`updated_at` 未用于增量过滤。
- `GET /api/auth/me` 常被移动端当作“后端是否可达”探针。

## 11. 如何阅读工程代码

后端适合用「**一条请求从外到内跟到底**」的方式读，不要一上来通读所有文件。

### 11.1 阅读方法

1. **先认层**：Router 只接 HTTP；真正业务在 Service；表结构在 Model；入参出参在 Schema。
2. **再跟请求**：从 `/docs` 选一个接口 → 找到 `routers/questions.py` 对应函数 → 跳进 `question_service` → 看 SQLAlchemy 查询/写入。
3. **最后补横切**：鉴权（`dependencies/auth.py`）、限流（`utils/limiter.py`）、启动（`main.py`）。
4. **对照 Swagger**：本地跑起来后，用 admin / guest Token 各打一遍，比纯读代码更快建立直觉。

### 11.2 推荐阅读顺序

| 顺序 | 文件 | 你要搞清什么 |
|---|---|---|
| 1 | `app/main.py` | App 怎么起来、路由怎么挂上、启动时建表/种子用户 |
| 2 | `app/config/settings.py` | DB URL、CORS、有哪些配置旋钮 |
| 3 | `app/database/database.py` | async engine / session / `get_db` |
| 4 | `app/models/models.py` | 七张表各自干什么，`Question` 与公私库的关系 |
| 5 | `app/dependencies/auth.py` | Token 如何变成 `User` |
| 6 | `app/schemas/schemas.py` | 请求体/详情 DTO 长什么样 |
| 7 | `app/routers/auth.py` | `/api/auth/me` |
| 8 | `app/routers/questions.py` | 所有业务入口清单 |
| 9 | `app/services/question_service.py` | **核心业务实现**（最重要） |
| 10 | `app/services/export_service.py` + `utils/pdf_export.py` | PDF 怎么选题、怎么出文件 |

### 11.3 三条必跟的代码线（核心练习）

跟完这三条，后端主逻辑就通了：

1. **查列表**：`GET /public-wrong` → `get_public_wrong_list` → join `Question/Subject/QuestionType` → `PublicWrongBankDetail`
2. **写个人错题**：`POST /add-private-wrong` → 先插 `Question` → 再插 `UserPrivateWrong`
3. **贡献公共库**：`POST /contribute-to-public` → 有则 `total_wrong_count+1`，无则新建 `PublicWrongBank` 并 `is_public=True`

可选第四条：`DELETE /public-wrong/{id}` + `require_admin`，理解权限边界。

### 11.4 重要关注点

- **公私库是“归属表”，不是第二套题目内容**：内容在 `questions`，归属在 `public_wrong_bank` / `user_private_wrong`。
- **鉴权是整串 Token 比对**，不是 JWT 解析；`Authorization` 必须含 `Bearer `。
- **业务失败常仍 HTTP 200**：看 body 里的 `code`，不要只看状态码。
- **Service 里有“死代码能力”**：`auto_add_wrong_on_mistake`、`update_study_progress` 有方法无路由。
- **没有离线同步协议**：移动端离线是客户端自己做的，后端只提供普通 REST。
- **限流是内存实现**：多 worker 不共享；配置字符串与实际 Depends 可能不一致，以 `limiter.py` 为准。

### 11.5 核心点（背下来）

1. 分层：`Router → Depends(鉴权/限流/DB) → Service → ORM`
2. 数据：`Question` 存内容；公私库存归属
3. 身份：固定 Token 用户（admin / guest），无登录接口
4. 响应：统一 `ResponseModel{code,message,data}`（PDF 除外）
5. 权限：删公共库要 admin；删私有库要本人

## 12. 常见坑

1. Token 必须整串匹配，含 `Bearer `。
2. 无 Alembic：改模型不会自动 ALTER 已有库。
3. `seed_data` / `generate_sample_images` 在 `subjects` 非空时跳过。
4. 演示私有错题常挂 `user_id=1`（admin），guest 默认看不到示例私有题。
5. `create_question` 的 `contributor_id` 在 service 里写死为 1。
6. `repair-orphan-wrongs` 可能把大量题目灌进当前用户私有库。
7. CORS 默认仅 `localhost:3000,5173`。
8. `run.py` 与 `python -m app.main` 的 reload/worker 行为不同。

## 13. 改后端时建议

新增接口：Schema → Service → Router → 再改各客户端。  
改字段：ORM + Schema + 客户端类型/本地库一起改。  
鉴权改成真登录会波及四端，不建议新手先做。
