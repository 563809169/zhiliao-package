# 知料 Zhiliao 部署包

本仓库只提供**知料（Zhiliao）**可部署的运行产物与安装包，**不包含任何源代码**：

- 后端服务 jar、协同中继产物与运行镜像 Dockerfile
- 前端构建产物（静态资源压缩包）
- 工作机执行节点（`zhiliao-node` 及配套二进制、用户环境 Dockerfile）
- Linux 桌面客户端安装包（AppImage / deb）与 Windows 客户端安装包（x64）
- 部署手册与一键下载/组装脚本

> 适用版本：**v0.2.0**（Linux x86_64 / Windows x64）。  
> 服务端部署环境要求：Linux x86_64、Docker 24+、Docker Compose v2，建议 ≥ 2 GiB 内存。

---

## 🌐 在线试用与产品介绍（无需自己部署服务端）

**想先体验，不想部署服务端？** 可以直接连接维护者的阿里云服务器试用：

- **产品介绍**：<http://47.95.123.178>
- **在线试用地址**：<http://47.95.123.178:8079>
- **开通试用账号**：请发送邮件至 **nan563809169@outlook.com**（注明称呼、单位/用途即可），也可以邮件联系项目维护者。

连接方式：网页直接打开试用地址；桌面客户端在登录页「服务地址」填入 `http://47.95.123.178:8079`，再输入为您开通的账号密码即可。  
（试用服务器为公益体验环境，数据可能不定期清理，重要资料请自行部署或做好备份。）

---

## 一、仓库内容

| 路径 | 说明 |
|---|---|
| `docker-compose.yml` | 服务端编排：PostgreSQL、Redis、后端、协同中继、Nginx 入口 |
| `.env.example` | 环境变量模板（或直接执行 `bash scripts/gen-env.sh` 生成 `.env`） |
| `backend/Dockerfile` | 后端运行镜像（基于预构建 jar，无需编译） |
| `backend/zhiliao-server-0.2.0.jar` | 后端可执行 jar（`scripts/fetch-release.sh` 下载） |
| `collab/` | 协同中继（已打包为单文件 + 运行镜像 Dockerfile） |
| `frontend/nginx.conf` | Nginx 站点配置（静态资源 + `/api`、`/ws`、`/collab` 反向代理） |
| `frontend/dist/` | 前端构建产物（`scripts/fetch-release.sh` 解压） |
| `node/` | 工作机节点安装脚本、systemd 服务与用户环境 Dockerfile |
| `client/` | 桌面客户端安装包（Linux / Windows，`scripts/fetch-release.sh` 下载） |
| `scripts/fetch-release.sh` | 一键下载 Release 附件、校验 SHA-256、组装目录 |
| `scripts/gen-env.sh` | 生成带随机密钥的 `.env` |
| `scripts/checksums.sha256` | 大文件校验和 |
| `docs/部署手册.md` | 完整部署、初始化、升级、备份与排障手册 |

### Release 附件（v0.2.0）

以下大文件放在本仓库的 **Releases → v0.2.0** 中，由 `scripts/fetch-release.sh` 自动下载并分卷合并：

| 附件 | 合并后文件 | 说明 |
|---|---|---|
| `zhiliao-server-0.2.0.jar.part-*` | `backend/zhiliao-server-0.2.0.jar` | 后端可执行 jar |
| `zhiliao-node-0.2.0-linux-x64.tar.gz` | 解压到 `node/` | 节点二进制：`zhiliao-node` / `zhiliao-daemon` / `zhiliao-xlsx` / `zhiliao-agent` / `zhiliao-acp-host` |
| `zhiliao-client-0.2.0-x86_64.AppImage.part-*` | `client/zhiliao-client-0.2.0-x86_64.AppImage` | Linux 桌面客户端（AppImage，通用发行版） |
| `zhiliao-client_0.2.0_amd64.deb.part-*` | `client/zhiliao-client_0.2.0_amd64.deb` | Linux 桌面客户端（Debian / Ubuntu） |
| `zhiliao-client-0.2.0-x64-setup.exe.part-*` | `client/zhiliao-client-0.2.0-x64-setup.exe` | Windows 桌面客户端（x64 NSIS 安装包） |

---

## 二、快速开始（自行部署）

```bash
# 1. 获取本仓库
git clone https://github.com/563809169/zhiliao-package.git
cd zhiliao-package

# 2. 下载 Release 附件、校验并组装（需要网络可访问 github.com）
bash scripts/fetch-release.sh

# 3. 生成 .env（自动生成随机密钥；也可按需手工修改）
bash scripts/gen-env.sh
#    公网部署时请把 ZHILIAO_PUBLIC_URL 改成用户实际访问的地址，
#    例如 http://<服务器IP>:8079 或 https://zhiliao.example.com

# 4. 启动（首次会构建 server / collab 运行镜像，只复制预构建产物，不编译源码）
docker compose up -d --build

# 5. 查看状态与入口
docker compose ps
#    Web 入口：http://<服务器IP>:8079
#    管理员账号：.env 中的 ZHILIAO_ADMIN_USERNAME / ZHILIAO_ADMIN_PASSWORD
```

> 首次启动后端会自动执行数据库迁移（Flyway），约 1 分钟内就绪。  
> 平台**没有自助注册入口**，登录管理员账号后，在「系统管理 → 用户管理」中开通用户。  
> 文件读写、终端、内置 Agent 等能力依赖**执行节点（zhiliao-node）**，见下文「安装工作机节点」。

完整步骤、端口/安全组、HTTPS、备份与排障请阅读 **[docs/部署手册.md](docs/部署手册.md)**。

---

## 三、安装客户端

`fetch-release.sh` 完成后，`client/` 下会有以下安装包；也可以直接连接上述**在线试用服务器**，不用自己部署服务端。

### Windows（x64）

```powershell
# 双击运行（或 PowerShell）
.\client\zhiliao-client-0.2.0-x64-setup.exe
```

安装包未做商业代码签名，首次运行如出现 SmartScreen 提示，请选择「更多信息 → 仍要运行」。  
安装完成后从开始菜单/桌面打开「知料」，在登录页填写服务端地址（试用填 `http://47.95.123.178:8079`，自建填 `http://<服务器IP>:8079`）。

### Linux（x86_64）

```bash
# 方式 A：AppImage（推荐，任意发行版，无需 root）
chmod +x client/zhiliao-client-0.2.0-x86_64.AppImage
./client/zhiliao-client-0.2.0-x86_64.AppImage
# 若系统缺少 FUSE，可加 --appimage-extract-and-run 参数运行

# 方式 B：deb（Debian / Ubuntu）
sudo apt install ./client/zhiliao-client_0.2.0_amd64.deb
# 或：sudo dpkg -i client/zhiliao-client_0.2.0_amd64.deb && sudo apt-get -f install
```

首次启动在登录页填写服务端地址（**不是 8080**），再输入管理员开通的账号密码。

---

## 四、安装工作机节点（提供文件 / Git / 终端 / Agent 能力）

单机部署时，节点可以直接装在同一台服务器上；也可以装在另一台能访问服务端的 Linux 机器上（需 Docker）。

```bash
# 1. 在服务器上构建用户环境镜像（约 1–2 GB，首次需下载依赖，耗时取决于网络）
docker build -t zhiliao-user-env:latest -f node/user-env/Dockerfile node/

# 2. 安装并启动节点（用 root；JOIN_TOKEN 与 .env 中的 NODE_JOIN_TOKEN 一致）
sudo bash node/install.sh \
  --server http://127.0.0.1:8079 \
  --name node-a \
  --join-token "<NODE_JOIN_TOKEN>" \
  --secret "<ZHILIAO_JWT_SECRET>" \
  --data-plane-url ws://<节点可被浏览器访问的地址>:8090
```

节点起来后，在管理端「系统管理 → 执行节点」确认在线，并给用户分配节点即可。细节见部署手册第 5 章。

---

## 五、重要说明

- **本仓库不含源码**：仅包含编译后的 jar、打包后的前端静态资源、打包后的中继单文件、编译后的节点二进制、桌面客户端安装包与部署配置。前端产物不含 source map。
- **密钥**：`.env` 中 `ZHILIAO_JWT_SECRET`、`ZHILIAO_DAEMON_TICKET_SECRET`、`ZHILIAO_COLLAB_SECRET`、`ZHILIAO_ADMIN_PASSWORD` 必须使用随机值（`gen-env.sh` 已自动生成）；`JWT` 与 `DAEMON_TICKET` 不能相同，`COLLAB` 至少 32 个字符，且 server 与 collab 必须一致。
- **数据持久化**：数据库、Git 仓库、协同白板正文保存在 Docker 命名卷（`zhiliao-pgdata` / `zhiliao-repos` / `zhiliao-collab`）。**不要执行 `docker compose down -v`**，否则会删除数据卷。
- **端口**：对外只需开放 `8079`（Web/API 统一入口）；如果节点装在公网工作机上，还需开放节点的数据面端口（默认 `8090`，建议通过防火墙限制来源或前置 TLS 网关）。
- 本仓库提供 Linux（AppImage / deb）与 Windows（x64）客户端；macOS 客户端不在本仓库范围内。
