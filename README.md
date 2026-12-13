# SimpleMemo 简易备忘录

用 HarmonyOS 和 ArkTS 开发的待办应用，支持日常、学习、紧急三个标签，可离线使用。两台设备绑定同一个同步码后，可以同步整份待办列表。

## 首次运行

在项目根目录执行以下命令，或在 DevEco Studio 中将 `SyncConfig.example.ets` 复制到同一目录并命名为 `SyncConfig.ets`。

```bash
cp -n entry/src/main/ets/utils/SyncConfig.example.ets entry/src/main/ets/utils/SyncConfig.ets
```

用 DevEco Studio 打开项目，选择手机模拟器并运行 `entry`。本地增删改查可以直接使用。

## 连接同步服务

示例配置通过 `http://10.0.2.2:18082/memos` 访问开发机。在装有 uv 的开发机上，另开一个终端，从项目根目录启动服务。

```bash
cd server
uv run --no-project --python 3.12 --with-requirements requirements.txt python -m uvicorn main:app --host 127.0.0.1 --port 18082
```

在「设置」里创建同步码，在另一台设备输入同一码即可下载。同步采用整份覆盖，更换同步码前请先保存原码和未上传的内容。

使用[自建服务器](server/README.md)时，只需修改本机 `SyncConfig.ets` 的 `MEMO_ENDPOINT` 并重新构建。Git 已忽略该文件，编译后的 HAP 仍包含所选地址。公开分发前请使用示例配置构建。
