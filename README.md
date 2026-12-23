# Token Usage

An [Omarchy](https://omarchy.org) bar widget for your AI coding token usage.

It reads today's usage from the local `tokens` CLI, adds all-device totals,
model breakdowns and live leaderboard ranks from the public `tokens.ci` API,
and shows everything in a compact share-card style popup.

![Token Usage](preview.png)

## Install

```bash
omarchy plugin add https://github.com/BeforeUgone123/omarchy-tokens --enable
```

If the widget is not already on the bar:

```bash
omarchy bar put beforeugone.tokens --section right
```

The plugin lives only in `~/.config/omarchy/plugins/beforeugone.tokens/`.
There is no install script and no `sudo`.

## Requirements

- Omarchy with the Omarchy shell (Quickshell).
- The local `tokens` CLI on `PATH`, logged in (`tokens login`). It is only
  called with `tokens status --json` and `tokens submit --dry-run ... --json`;
  the widget never uploads anything itself.
- `curl` and `timeout` for the optional online data.
- Network access to `tokens.ci` and `avatars.githubusercontent.com` when
  all-device data, ranks and your avatar are enabled.

## What it shows

**Bar label**

```text
󰆙 45.5M $1.03 · 103.1B · #39/#92
```

- Today's local tokens and estimated cost
- All-device lifetime tokens
- Today's rank and overall rank

Hover for the tooltip; left click opens the card; right click refreshes now.

**Card — This device**

- Today's token / cost and breakdown (input, output, cache read, cache write,
  reasoning, messages)
- Local daily tokens chart (last 7 days)
- This month summary
- Today's clients and models, with model logos

**Card — All devices**

- Time filter: today / 7 days / 30 days / all
- Share-card summary for the selected range: tokens, cost, average price per
  1M tokens, active days, model count
- 30-day all-device daily token chart; bars outside the selected range are dimmed
- Model families with logos and share bars; click a family to filter the model
  breakdown below (click again or choose "All" to clear)
- Top models with logo, tokens, cost, average price per 1M tokens and share
- Per-device totals with cost and active days; this device is highlighted
- Today's / overall leaderboard rank and your profile identity

## Simple configuration

All settings are optional; the defaults work out of the box. Use
`omarchy bar set` to change one:

```bash
# Refresh the local `tokens` data every 30 seconds (default 60, range 15-3600)
omarchy bar set beforeugone.tokens intervalSec 30

# Hide the cost in the bar (default true)
omarchy bar set beforeugone.tokens showCost false

# Show / hide the all-device token total in the bar (default true)
omarchy bar set beforeugone.tokens showAllDevicesInBar false

# Show / hide the daily and overall ranks in the bar (default true)
omarchy bar set beforeugone.tokens showRankInBar false

# Refresh online all-device data, models and ranks every 60 seconds
# (default 300, range 60-3600)
omarchy bar set beforeugone.tokens devicesIntervalSec 60

# Turn off all online data (tokens.ci + avatar); the card stays local-only
omarchy bar set beforeugone.tokens showAllDevices false

# Turn off leaderboard ranks only
omarchy bar set beforeugone.tokens showRank false
```

Settings are stored in `~/.config/omarchy/shell.json`. Changes reload the
widget automatically.

## Data sources and privacy

- Local usage comes from the `tokens` CLI's dry-run scan of local session files.
- Online data comes from the public `tokens.ci` profile and leaderboard APIs:
  - `GET https://tokens.ci/api/users/<username>?period=all`
  - `GET https://tokens.ci/api/users/<username>/devices`
  - `GET https://tokens.ci/api/leaderboard?period=today&from=YYYY-MM-DD&search=<username>&limit=1`
  - `GET https://tokens.ci/api/leaderboard?period=all&search=<username>&limit=1`
- Your avatar URL comes from the `tokens.ci` profile and is restricted to
  `github.com` / `githubusercontent.com` HTTPS hosts. If it fails to load, a
  monogram is shown instead.
- The plugin does not store credentials. Set `showAllDevices false` to keep it
  completely offline.

## Remove

```bash
omarchy plugin remove beforeugone.tokens
```

## License

MITNC-1.0 (MIT + NO CLAUDE). See [LICENSE](LICENSE). Third-party marks and attribution are listed in
[NOTICE.md](NOTICE.md).

中文说明：[README.zh-CN.md](README.zh-CN.md)
