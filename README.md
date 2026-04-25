# QuotaBarApp

`QuotaBarApp` 是一个面向 `CLIProxyAPI` 用户的 macOS 菜单栏配额面板工具。

它可以把本地 `CLIProxyAPI` 中的 `Codex` 凭证额度直接显示在菜单栏里，不需要反复打开管理网页。你可以随时查看整体平均额度、每个账号的剩余额度、低额度告警状态，并支持手动或定时刷新。

## 功能

- 菜单栏显示平均额度百分比
- 左键打开卡片式 dashboard
- 右键菜单支持 `Open Dashboard`、`Refresh Now`、`Quit QuotaBarApp`
- 每个凭证显示剩余额度、刷新时间和进度条
- 低额度自动颜色告警
  - 高于 `70%`：绿色
  - `30%` 到 `70%`：橙色
  - 低于 `30%`：红色
- 顶部总览条快速查看 `Low / Mid / High` 分布
- 支持按额度或刷新时间排序
- 支持自动刷新间隔和倒计时
- 刷新时卡片进度条显示动态加载效果
- 内置设置页，无需手动创建 env 文件

## 环境要求

- macOS 14+
- Swift 6+
- 本机已启动 `CLIProxyAPI`
- 可访问本地管理页面，例如：
  `http://localhost:8317/management.html#/`

## 本地运行

```bash
git clone https://github.com/Milo-shi/cliproxy-quota-bar.git
cd cliproxy-quota-bar
swift run
```

## 首次配置

首次启动时，在设置页填写以下字段：

- `CLIPROXY_MANAGEMENT_KEY`
- `CLIPROXY_API_BASE`
  默认值：`http://localhost:8317/v0/management`
- `CLIPROXY_MANAGEMENT_URL`
  默认值：`http://localhost:8317/management.html#/`
- `CLIPROXY_QUOTA_PROVIDER`
  默认值：`codex`
- `CLIPROXY_INCLUDE_DISABLED`
  默认值：`false`
- `CLIPROXY_TIMEOUT_MS`
  默认值：`12000`

配置会自动保存到：

```text
~/Library/Application Support/QuotaBarApp/.cliproxy-swiftbar.env
```

## 打包

```bash
cd cliproxy-quota-bar
./scripts/package-app.sh
```

打包输出：

- `dist/QuotaBarApp.app`
- `dist/QuotaBarApp-macOS.zip`

## 数据来源

- `GET /v0/management/auth-files`
- `POST /v0/management/api-call`
