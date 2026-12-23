# Token 用量

一个用于 [Omarchy](https://omarchy.org) 顶栏的 AI token 用量插件。

它通过本机 `tokens` 命令读取今日用量，同时从公开的 `tokens.ci` 接口补充
全部设备统计、模型明细和实时排行榜，并用分享卡片风格的弹窗展示。

![Token 用量](preview.png)

## 安装

```bash
omarchy plugin add https://github.com/BeforeUgone123/omarchy-tokens --enable
```

如果顶栏还没有显示：

```bash
omarchy bar put beforeugone.tokens --section right
```

插件只放在 `~/.config/omarchy/plugins/beforeugone.tokens/`，没有安装脚本，也不需要 `sudo`。

## 依赖

- Omarchy 和 Omarchy shell（Quickshell）
- 本机 `tokens` 命令在 `PATH` 中，并已登录（`tokens login`）。插件只会调用
  `tokens status --json` 和 `tokens submit --dry-run ... --json`，自身不会上传数据
- `curl` 和 `timeout`（用于可选的在线数据）
- 访问 `tokens.ci` 和 `avatars.githubusercontent.com` 的网络（用于全部设备数据、排名和头像）

## 显示内容

**顶栏**

```text
󰆙 45.5M $1.03 · 103.1B · #39/#92
```

依次是：今日本机 token、今日花费、全部设备累计 token、今日排名/总排名。

鼠标悬停看 tooltip；左键打开卡片；右键立即刷新。

**卡片 — 本机**

- 今日 token / 花费和明细（输入、输出、缓存读取、缓存写入、推理、消息）
- 本机日 token 柱状图（近 7 天）
- 本月汇总
- 今日客户端和模型列表，带模型 logo

**卡片 — 全部设备**

- 时间筛选：今日 / 7 天 / 30 天 / 全部
- 所选范围的分享卡片汇总：token、花费、均价（每 1M token）、活跃天数、模型数
- 全部设备近 30 天日 token 柱状图；筛选范围外的柱子变淡
- 模型类型：带 logo 和占比条，点击某个系列可筛选下方模型明细，再点一次或点「全部」取消
- 模型明细：Top 模型，带 logo、token、花费、均价和占比
- 设备列表：每台设备累计 token、花费、活跃天数，本机高亮
- 今日排名 / 总排名，以及个人资料身份和头像

## 简单配置

所有配置都有默认值，直接使用即可。需要修改时用 `omarchy bar set`：

```bash
# 本机数据刷新间隔，默认 60 秒，范围 15-3600
omarchy bar set beforeugone.tokens intervalSec 30

# 顶栏隐藏花费（默认显示）
omarchy bar set beforeugone.tokens showCost false

# 顶栏隐藏全部设备总量（默认显示）
omarchy bar set beforeugone.tokens showAllDevicesInBar false

# 顶栏隐藏排名（默认显示）
omarchy bar set beforeugone.tokens showRankInBar false

# 在线数据、模型和排名刷新间隔，默认 300 秒，范围 60-3600
omarchy bar set beforeugone.tokens devicesIntervalSec 60

# 完全关闭在线数据（tokens.ci 和头像），保持纯本地
omarchy bar set beforeugone.tokens showAllDevices false

# 只关闭排行榜排名
omarchy bar set beforeugone.tokens showRank false
```

配置保存在 `~/.config/omarchy/shell.json`，修改后插件会自动重载。

## 数据来源和隐私

- 本机用量来自 `tokens` 命令对本地会话文件的 dry-run 扫描
- 在线数据来自 `tokens.ci` 公开接口：
  - `GET https://tokens.ci/api/users/<username>?period=all`
  - `GET https://tokens.ci/api/users/<username>/devices`
  - `GET https://tokens.ci/api/leaderboard?period=today&from=YYYY-MM-DD&search=<username>&limit=1`
  - `GET https://tokens.ci/api/leaderboard?period=all&search=<username>&limit=1`
- 头像来自 `tokens.ci` 返回的 `avatarUrl`，只允许 `github.com` /
  `githubusercontent.com` 的 HTTPS 地址；加载失败时显示首字母圆标
- 插件不保存任何凭据；设置 `showAllDevices false` 即可完全离线使用

## 卸载

```bash
omarchy plugin remove beforeugone.tokens
```

## 许可证

MITNC-1.0（MIT + NO CLAUDE），详见 [LICENSE](LICENSE)。第三方品牌图标和归属说明见 [NOTICE.md](NOTICE.md)。
