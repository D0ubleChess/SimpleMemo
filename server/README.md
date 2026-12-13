# SimpleMemo 后端部署

GitHub Actions 构建 Linux 镜像，服务器使用 Docker 和 Docker Compose 插件离线导入。服务器上的 Nginx 在 `48182` 端口提供 HTTPS，反向代理到本机的 `127.0.0.1:18082`。

## 1. 选择部署包

在服务器执行 `uname -m`，从 [GitHub Actions](https://github.com/D0ubleChess/SimpleMemo/actions/workflows/server.yml) 最近一次成功运行的 Artifacts 区域下载对应的 ZIP。

| 服务器架构 | 下载名称 |
| --- | --- |
| `x86_64` | `simplememo-server-linux-amd64` |
| `aarch64` 或 `arm64` | `simplememo-server-linux-arm64` |

将 ZIP 上传到服务器并解压。以下命令都在含有 `compose.yaml` 的目录执行。

## 2. 导入并启动

```bash
sha256sum -c SHA256SUMS &&
docker load -i simplememo-server.tar.gz &&
docker compose up -d --wait --wait-timeout 60 &&
curl -fsS http://127.0.0.1:18082/health
```

返回 `{"ok":true}` 表示服务已启动且可以读取 SQLite 表。启动失败时用 `docker compose logs --tail 50 api` 查看日志。容器使用非特权用户，数据库位于 `/data/memo.sqlite3`，保存在 Docker 卷 `simplememo_data`。

## 3. 开通 HTTPS

将域名解析到服务器。把 `nginx.conf.example` 中的 `memo.example.com` 和证书路径换成实际值，将文件作为站点配置加载到宿主机 Nginx。使用 `nginx -t` 核对配置后重载 Nginx。只需为此服务放行 TCP `48182`，无需对外开放 `18082`。

用实际域名访问 `https://memo.example.com:48182/health`，确认返回成功。首次构建客户端时，在 `entry/src/main/ets/utils/` 下将 `SyncConfig.example.ets` 复制为 `SyncConfig.ets`。只在本机的 `SyncConfig.ets` 里填写实际的 `MEMO_ENDPOINT`，例如 `https://memo.example.com:48182/memos`，然后重新构建。使用新建的同步码验证上传和下载。同步码可以直接读写整份待办，请妥善保管。

## 4. 更新与数据保留

推送到 `main` 的后端或工作流变更会自动构建，也可以在 Actions 页面点击 **Run workflow**。每个架构分别核对镜像架构、服务状态和容器重建后的数据，通过后生成部署包，保留 30 天。

更新时先备份数据，再下载新包并重复第 2 步。保持 Compose 项目名和卷名不变，重建容器会沿用原数据。临时停服用 `docker compose stop`，恢复用 `docker compose start`。执行 `docker compose down -v` 会删除数据库卷。
