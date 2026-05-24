# 错题刷题管理系统

## 项目概述

错题刷题管理系统，支持多科目、多题型题库，区分个人独立私有错题库与全局公共错题库。

## 技术栈

- **后端**: Python FastAPI + SQLAlchemy 2.0 ORM + SQLite/MySQL
- **前端**: React 18 + TypeScript + Ant Design + TailwindCSS

## 项目结构

```
error_note_system/
├── backend/
│   ├── app/
│   │   ├── config/          # 配置层
│   │   ├── database/        # 数据库层
│   │   ├── models/          # 模型层
│   │   ├── schemas/         # 数据校验层 (Pydantic)
│   │   ├── dependencies/    # 权限依赖层
│   │   ├── services/        # 业务逻辑层
│   │   ├── routers/         # 路由接口层
│   │   ├── utils/           # 工具层
│   │   └── main.py          # 应用入口
│   ├── .env                 # 环境变量配置
│   ├── requirements.txt     # 依赖清单
│   ├── seed_data.py         # 种子数据初始化
│   └── run.py               # 生产环境启动脚本
│
└── frontend/
    ├── src/
    │   ├── types/           # TS类型定义
    │   ├── api/             # API请求封装
    │   ├── components/      # 组件
    │   ├── pages/           # 页面
    │   ├── utils/           # 工具函数
    │   ├── App.tsx          # 根组件
    │   └── main.tsx         # 入口文件
    ├── package.json
    ├── vite.config.ts
    ├── tailwind.config.js
    └── index.html
```

## 数据库表结构

| 表名 | 说明 |
|------|------|
| subjects | 科目表 |
| question_types | 题型表 |
| questions | 题目主表 |
| public_wrong_bank | 公共错题库表 |
| user_private_wrong | 用户个人私有错题库表 |
| study_progress | 学习进度表 |

## 本地启动步骤

### 后端启动

```bash
cd backend

# 创建虚拟环境
python -m venv venv

# 激活虚拟环境
# Windows:
venv\Scripts\activate
# Linux/Mac:
source venv/bin/activate

# 安装依赖 (使用 --no-cache-dir 避免缓存问题)
pip install -r requirements.txt --no-cache-dir

# 初始化种子数据
python seed_data.py

# 开发模式启动
python -m app.main

# 或生产模式后台运行
python run.py
```

后端API文档地址: http://localhost:8000/docs

### 前端启动

```bash
cd frontend

# 安装依赖
npm install

# 开发模式启动
npm run dev
```

前端访问地址: http://localhost:5173

## 云服务器部署步骤

### 1. 服务器环境准备

```bash
# 安装Python 3.10+
sudo apt update
sudo apt install python3 python3-pip python3-venv -y

# 安装Node.js 18+
curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
sudo apt install -y nodejs
```

### 2. 后端部署

```bash
cd /var/www/error_note_system/backend

# 创建虚拟环境
python3 -m venv venv
source venv/bin/activate

# 安装依赖
pip install -r requirements.txt --no-cache-dir

# 初始化数据库
python seed_data.py

# 使用systemd后台运行
cat > /etc/systemd/system/error-note.service << 'EOF'
[Unit]
Description=Error Note API
After=network.target

[Service]
User=www-data
Group=www-data
WorkingDirectory=/var/www/error_note_system/backend
Environment="PATH=/var/www/error_note_system/backend/venv/bin"
ExecStart=/var/www/error_note_system/backend/venv/bin/uvicorn app.main:app --host 0.0.0.0 --port 8000
Restart=always

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable error-note
sudo systemctl start error-note
```

### 3. 前端部署

```bash
cd /var/www/error_note_system/frontend

# 安装依赖
npm install

# 构建生产包
npm run build

# 使用nginx托管
sudo apt install nginx -y

cat > /etc/nginx/sites-available/error-note << 'EOF'
server {
    listen 80;
    server_name your-domain.com;
    root /var/www/error_note_system/frontend/dist;
    index index.html;

    location / {
        try_files $uri $uri/ /index.html;
    }

    location /api {
        proxy_pass http://localhost:8000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }
}
EOF

sudo ln -s /etc/nginx/sites-available/error-note /etc/nginx/sites-enabled/
sudo nginx -t
sudo systemctl restart nginx
```

### 4. 安全配置

```bash
# 仅开放业务端口，关闭多余端口
sudo ufw default deny incoming
sudo ufw allow 22/tcp    # SSH
sudo ufw allow 80/tcp    # HTTP
sudo ufw allow 443/tcp   # HTTPS (可选)
sudo ufw enable

# 禁止数据库端口外网暴露
# MySQL默认3306端口仅允许本地访问
```

### 5. 数据库切换 (SQLite → MySQL)

修改 `backend/.env` 文件:

```env
# 开发环境
DATABASE_URL=sqlite+aiosqlite:///./error_note.db

# 生产环境 (取消注释并配置)
# DATABASE_URL=mysql+aiomysql://user:password@localhost/error_note_db
```

## 安全说明

- **Token鉴权**: 所有API接口必须携带 `Authorization` 请求头，值为 `Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.error-note-internal-token`
- **限流规则**:
  - 普通查询接口: 40次/分钟
  - 提交/贡献/划归操作: 15次/分钟
  - 文件导出接口: 3次/分钟
- **无需用户登录**: 固定测试用户ID=1，直接演示使用

## API接口列表

| 接口 | 方法 | 说明 | 限流 |
|------|------|------|------|
| /api/questions/subjects | GET | 获取科目列表 | 40/min |
| /api/questions/subjects/{id}/types | GET | 获取题型列表 | 40/min |
| /api/questions/question-types/{id}/count | GET | 题型题目数量 | 40/min |
| /api/questions/ | POST | 新增题目 | 15/min |
| /api/questions/public-wrong | GET | 公共错题列表 | 40/min |
| /api/questions/contribute-to-public | POST | 贡献到公共库 | 15/min |
| /api/questions/private-wrong | GET | 个人错题列表 | 40/min |
| /api/questions/collect-to-private | POST | 划归到个人库 | 15/min |
| /api/questions/add-private-wrong | POST | 手动添加错题 | 15/min |
| /api/questions/private-wrong/{id} | DELETE | 删除个人错题 | 15/min |
