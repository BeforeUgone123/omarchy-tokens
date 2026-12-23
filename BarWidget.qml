import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "ModelIcons.js" as ModelIcons

BarWidget {
  id: root
  moduleName: "beforeugone.tokens"

  // ---- Settings.
  readonly property int intervalSec: clampInt(setting("intervalSec", 60), 15, 3600, 60)
  readonly property bool showCost: settingBool("showCost", true)
  readonly property bool showAllDevices: settingBool("showAllDevices", true)
  readonly property bool showAllDevicesInBar: settingBool("showAllDevicesInBar", true)
  readonly property bool showRank: settingBool("showRank", true)
  readonly property bool showRankInBar: settingBool("showRankInBar", true)
  readonly property int devicesIntervalSec: clampInt(setting("devicesIntervalSec", 300), 60, 3600, 300)

  // ---- Data. `tokens submit --dry-run` only scans local session files; it
  // never uploads anything.
  property var today: null
  property var week: null
  property var month: null
  property bool loading: false
  property bool failed: false
  property var lastUpdated: null
  property string username: ""
  property string localDeviceId: ""
  property var allDevices: null
  property bool devicesLoading: false
  property bool devicesFailed: false
  property var rankDaily: null
  property var rankAll: null
  property bool rankLoading: false
  property bool rankFailed: false
  property var profileAll: null
  property bool profileLoading: false
  property bool profileFailed: false

  readonly property color fg: bar ? bar.barForeground : Commons.Color.foreground

  // `omarchy bar set` without --json stores values as strings, so accept both.
  function settingBool(name, fallback) {
    var value = setting(name, fallback)
    if (typeof value === "boolean") return value
    if (typeof value === "string") return value === "true" || value === "1" || value === "yes" || value === "on"
    if (typeof value === "number") return value !== 0
    return fallback === true
  }

  function clampInt(value, lo, hi, fallback) {
    var n = Math.round(Number(value))
    return isFinite(n) ? Math.max(lo, Math.min(hi, n)) : fallback
  }

  function num(value, lo, hi) {
    if (value === null || value === undefined || value === "") return null
    var n = Number(value)
    return isFinite(n) ? Math.max(lo, Math.min(hi, n)) : null
  }

  function clean(value, max) {
    return String(value === null || value === undefined ? "" : value)
      .replace(/[^A-Za-z0-9 ._+\/:@-]/g, "")
      .slice(0, max)
  }

  function parseJson(raw) {
    var text = String(raw || "")
    if (text.length === 0 || text.length > 4 * 1024 * 1024) return null
    try {
      var parsed = JSON.parse(text)
      return parsed && typeof parsed === "object" && !Array.isArray(parsed) ? parsed : null
    } catch (e) {
      return null
    }
  }

  function tokenSum(tokens) {
    if (!tokens || typeof tokens !== "object") return 0
    var parts = ["input", "output", "cacheRead", "cacheWrite", "reasoning"]
    var total = 0
    for (var i = 0; i < parts.length; i++)
      total += num(tokens[parts[i]], 0, 1e15) || 0
    return Math.min(total, 1e15)
  }

  function parseDate(value) {
    var match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(value || ""))
    if (!match) return null
    var y = Number(match[1]), m = Number(match[2]), d = Number(match[3])
    if (y < 2000 || y > 2100 || m < 1 || m > 12 || d < 1 || d > 31) return null
    return { y: y, m: m, d: d }
  }

  function dateKey(y, m, d) {
    return y + "-" + (m < 10 ? "0" : "") + m + "-" + (d < 10 ? "0" : "") + d
  }

  function cleanLabel(value, max) {
    return String(value === null || value === undefined ? "" : value)
      .replace(/[<>"'`\\\u0000-\u001f\u007f]/g, "")
      .trim()
      .slice(0, max)
  }

  function applyStatus(raw) {
    var data = parseJson(raw)
    if (!data) return
    var user = data.auth && typeof data.auth === "object" ? clean(data.auth.username, 64) : ""
    var device = data.device && typeof data.device === "object" ? clean(data.device.id, 64) : ""
    if (/^[A-Za-z0-9_-]{1,64}$/.test(user)) username = user
    if (/^[A-Za-z0-9_-]{1,64}$/.test(device)) localDeviceId = device
  }

  function refreshDevices() {
    if (!showAllDevices || username === "" || devicesProc.running) return
    devicesLoading = true
    devicesProc.running = true
  }

  function refreshOnline() {
    refreshDevices()
    refreshRanks()
    refreshProfile()
  }

  function localTodayKey() {
    var now = new Date()
    return dateKey(now.getFullYear(), now.getMonth() + 1, now.getDate())
  }

  function refreshRanks() {
    if (!showRank || username === "" || rankDailyProc.running || rankAllProc.running) return
    rankLoading = true
    rankDailyProc.running = true
    rankAllProc.running = true
  }

  function applyRank(raw, scope) {
    var data = parseJson(raw)
    if (!data || !Array.isArray(data.users)) {
      rankFailed = true
      rankLoading = false
      return
    }
    var target = null
    for (var i = 0; i < data.users.length; i++) {
      var user = data.users[i]
      if (user && String(user.username || "").toLowerCase() === username.toLowerCase()) {
        target = user
        break
      }
    }
    if (!target && data.users.length === 1) target = data.users[0]
    var unique = data.stats && typeof data.stats === "object"
      ? num(data.stats.uniqueUsers, 0, 1e9) : null
    var entry = {
      rank: target ? num(target.rank, 1, 1e9) : null,
      uniqueUsers: unique,
      tokens: target ? (num(target.totalTokens, 0, 1e18) || 0) : 0,
      cost: target ? (num(target.totalCost, 0, 1e12) || 0) : 0
    }
    if (scope === "daily") rankDaily = entry
    else rankAll = entry
    rankFailed = false
    rankLoading = false
  }

  function applyDevices(raw) {
    var data = parseJson(raw)
    if (!data || !Array.isArray(data.devices)) {
      devicesFailed = true
      devicesLoading = false
      return
    }
    var list = data.devices.slice(0, 16)
    var devices = []
    var totalTokens = 0
    var totalCost = 0
    for (var i = 0; i < list.length; i++) {
      var item = list[i]
      if (!item || typeof item !== "object") continue
      var name = cleanLabel(item.displayName, 48)
      if (!name) name = cleanLabel(item.deviceKey, 48)
      if (!name) continue
      var tokens = num(item.totalTokens, 0, 1e18) || 0
      var cost = num(item.totalCost, 0, 1e12) || 0
      totalTokens = Math.min(1e18, totalTokens + tokens)
      totalCost = Math.min(1e12, totalCost + cost)
      devices.push({
        name: name,
        tokens: tokens,
        cost: cost,
        activeDays: num(item.activeDays, 0, 1e6) || 0,
        lastSubmittedAt: clean(item.lastSubmittedAt, 32),
        isCurrent: localDeviceId !== "" && String(item.deviceKey || "") === localDeviceId
      })
    }
    devices.sort(function(a, b) { return b.tokens - a.tokens })
    allDevices = { tokens: totalTokens, cost: totalCost, devices: devices }
    devicesFailed = false
    devicesLoading = false
  }

  function applyToday(raw) {
    var data = parseJson(raw)
    if (!data || !data.summary || typeof data.summary !== "object") {
      failed = true
      return
    }
    var summary = data.summary
    var contributions = Array.isArray(data.contributions) ? data.contributions.slice(0, 64) : []
    var endDate = data.meta && data.meta.dateRange ? String(data.meta.dateRange.end || "") : ""
    var entry = null
    for (var i = 0; i < contributions.length; i++) {
      if (contributions[i] && String(contributions[i].date || "") === endDate) {
        entry = contributions[i]
        break
      }
    }
    if (!entry && contributions.length === 1) entry = contributions[0]

    var breakdown = entry && entry.tokenBreakdown && typeof entry.tokenBreakdown === "object"
      ? entry.tokenBreakdown : {}
    var clients = []
    if (entry && Array.isArray(entry.clients)) {
      var list = entry.clients.slice(0, 32)
      for (var c = 0; c < list.length; c++) {
        var item = list[c]
        if (!item || typeof item !== "object") continue
        var clientName = clean(item.client, 32)
        if (!clientName) continue
        clients.push({
          client: clientName,
          model: clean(item.modelId, 64),
          tokens: tokenSum(item.tokens),
          cost: num(item.cost, 0, 1e9) || 0,
          messages: num(item.messages, 0, 1e9) || 0
        })
      }
      clients.sort(function(a, b) { return b.tokens - a.tokens })
    }

    today = {
      tokens: num(summary.totalTokens, 0, 1e15) || 0,
      cost: num(summary.totalCost, 0, 1e9) || 0,
      messages: entry && entry.totals ? (num(entry.totals.messages, 0, 1e9) || 0) : 0,
      breakdown: {
        input: num(breakdown.input, 0, 1e15) || 0,
        output: num(breakdown.output, 0, 1e15) || 0,
        cacheRead: num(breakdown.cacheRead, 0, 1e15) || 0,
        cacheWrite: num(breakdown.cacheWrite, 0, 1e15) || 0,
        reasoning: num(breakdown.reasoning, 0, 1e15) || 0
      },
      clients: clients
    }
    failed = false
    lastUpdated = new Date()
  }

  function buildDays(data, count) {
    var contributions = Array.isArray(data.contributions) ? data.contributions.slice(0, 512) : []
    var byDate = {}
    for (var i = 0; i < contributions.length; i++) {
      var item = contributions[i]
      if (!item || typeof item !== "object") continue
      var parsed = parseDate(item.date)
      if (!parsed) continue
      var key = dateKey(parsed.y, parsed.m, parsed.d)
      var totals = item.totals && typeof item.totals === "object" ? item.totals : {}
      byDate[key] = {
        tokens: num(totals.tokens, 0, 1e15) || 0,
        cost: num(totals.cost, 0, 1e9) || 0
      }
    }

    // Always draw a full window ending on the range's last day. The CLI
    // narrows dateRange to active days, so a quiet week would otherwise
    // collapse to one bar.
    var range = data.meta && data.meta.dateRange
      ? data.meta.dateRange
      : (data.dateRange && typeof data.dateRange === "object" ? data.dateRange : {})
    var end = parseDate(range.end)
    if (!end) {
      var now = new Date()
      end = { y: now.getFullYear(), m: now.getMonth() + 1, d: now.getDate() }
    }
    var total = Math.max(1, Math.min(31, Math.round(Number(count) || 7)))
    var cursor = new Date(end.y, end.m - 1, end.d)
    cursor.setDate(cursor.getDate() - (total - 1))
    var days = []
    for (var n = 0; n < total; n++) {
      var y = cursor.getFullYear(), m = cursor.getMonth() + 1, d = cursor.getDate()
      var value = byDate[dateKey(y, m, d)]
      days.push({ day: d, date: dateKey(y, m, d), tokens: value ? value.tokens : 0, cost: value ? value.cost : 0 })
      cursor.setDate(d + 1)
    }
    return days
  }

  function applyWeek(raw) {
    var data = parseJson(raw)
    if (!data || !data.summary || typeof data.summary !== "object") return
    week = {
      tokens: num(data.summary.totalTokens, 0, 1e15) || 0,
      cost: num(data.summary.totalCost, 0, 1e9) || 0,
      days: buildDays(data, 7)
    }
  }

  function applyMonth(raw) {
    var data = parseJson(raw)
    if (!data || !data.summary || typeof data.summary !== "object") return
    month = {
      tokens: num(data.summary.totalTokens, 0, 1e15) || 0,
      cost: num(data.summary.totalCost, 0, 1e9) || 0,
      activeDays: num(data.summary.activeDays, 0, 1e6) || 0,
      days: buildDays(data, 30)
    }
  }

  function refreshProfile() {
    if (!showAllDevices || username === "" || profileProc.running) return
    profileLoading = true
    profileProc.running = true
  }

  function emptyAgg() {
    return { tokens: 0, cost: 0, activeDays: 0, map: {} }
  }

  function addAggEntry(agg, entry) {
    var totals = entry.totals && typeof entry.totals === "object" ? entry.totals : {}
    var tokens = num(totals.tokens, 0, 1e18) || 0
    var cost = num(totals.cost, 0, 1e12) || 0
    agg.tokens = Math.min(1e18, agg.tokens + tokens)
    agg.cost = Math.min(1e12, agg.cost + cost)
    if (tokens > 0) agg.activeDays += 1
    var clients = Array.isArray(entry.clients) ? entry.clients.slice(0, 32) : []
    for (var ci = 0; ci < clients.length; ci++) {
      var client = clients[ci]
      if (!client || typeof client !== "object") continue
      var models = client.models && typeof client.models === "object" ? client.models : null
      if (!models) continue
      var names = Object.keys(models).slice(0, 64)
      for (var mi = 0; mi < names.length; mi++) {
        var modelName = clean(names[mi], 80)
        if (!modelName) continue
        var value = models[names[mi]]
        if (!value || typeof value !== "object") continue
        var mt = num(value.tokens, 0, 1e18) || 0
        var mc = num(value.cost, 0, 1e12) || 0
        var key = "k" + modelName
        if (!agg.map[key]) agg.map[key] = { name: modelName, tokens: 0, cost: 0 }
        agg.map[key].tokens = Math.min(1e18, agg.map[key].tokens + mt)
        agg.map[key].cost = Math.min(1e12, agg.map[key].cost + mc)
      }
    }
  }

  function finalizeRange(agg, tokens, cost, activeDays) {
    var total = tokens === undefined ? agg.tokens : tokens
    var list = []
    var familyMap = {}
    var keys = Object.keys(agg.map)
    for (var i = 0; i < keys.length; i++) {
      var item = agg.map[keys[i]]
      if (!item || item.tokens <= 0) continue
      var slug = ModelIcons.slugFor(item.name)
      var familyKey = slug || "other"
      list.push({
        name: item.name,
        slug: slug,
        tokens: item.tokens,
        cost: item.cost,
        share: total > 0 ? item.tokens / total : 0,
        pricePerM: item.tokens > 0 ? item.cost / item.tokens * 1e6 : 0
      })
      if (!familyMap[familyKey]) {
        familyMap[familyKey] = {
          slug: slug,
          name: ModelIcons.familyName(slug),
          tokens: 0,
          cost: 0,
          count: 0
        }
      }
      familyMap[familyKey].tokens = Math.min(1e18, familyMap[familyKey].tokens + item.tokens)
      familyMap[familyKey].cost = Math.min(1e12, familyMap[familyKey].cost + item.cost)
      familyMap[familyKey].count += 1
    }
    list.sort(function(a, b) { return b.tokens - a.tokens })
    var families = Object.keys(familyMap).map(function(key) {
      var family = familyMap[key]
      family.share = total > 0 ? family.tokens / total : 0
      return family
    })
    families.sort(function(a, b) { return b.tokens - a.tokens })
    return {
      tokens: total,
      cost: cost === undefined ? agg.cost : cost,
      activeDays: activeDays === undefined ? agg.activeDays : activeDays,
      models: list.slice(0, 200),
      modelCount: list.length,
      families: families.slice(0, 8),
      familyCount: families.length
    }
  }

  function applyProfile(raw) {
    var data = parseJson(raw)
    if (!data || !data.stats || typeof data.stats !== "object") {
      profileFailed = true
      profileLoading = false
      return
    }
    var stats = data.stats
    var totalTokens = num(stats.totalTokens, 0, 1e18) || 0
    var totalCost = num(stats.totalCost, 0, 1e12) || 0
    var totalActiveDays = num(stats.activeDays, 0, 1e6) || 0

    var range = data.dateRange && typeof data.dateRange === "object" ? data.dateRange : {}
    var end = parseDate(range.end)
    if (!end) {
      var now = new Date()
      end = { y: now.getFullYear(), m: now.getMonth() + 1, d: now.getDate() }
    }
    var endUtc = new Date(Date.UTC(end.y, end.m - 1, end.d))
    function offsetKey(daysBack) {
      var date = new Date(endUtc.getTime() - daysBack * 86400000)
      return dateKey(date.getUTCFullYear(), date.getUTCMonth() + 1, date.getUTCDate())
    }
    var endKey = offsetKey(0)
    var weekCutoff = offsetKey(6)
    var monthCutoff = offsetKey(29)

    var aggToday = emptyAgg()
    var aggWeek = emptyAgg()
    var aggMonth = emptyAgg()
    var aggAll = emptyAgg()
    var contributions = Array.isArray(data.contributions) ? data.contributions.slice(0, 512) : []
    for (var i = 0; i < contributions.length; i++) {
      var entry = contributions[i]
      if (!entry || typeof entry !== "object") continue
      var parsed = parseDate(entry.date)
      if (!parsed) continue
      var key = dateKey(parsed.y, parsed.m, parsed.d)
      if (key > endKey) continue
      addAggEntry(aggAll, entry)
      if (key >= monthCutoff) addAggEntry(aggMonth, entry)
      if (key >= weekCutoff) addAggEntry(aggWeek, entry)
      if (key === endKey) addAggEntry(aggToday, entry)
    }

    var days = buildDays(data, 30)
    var userInfo = data.user && typeof data.user === "object" ? data.user : {}
    var handle = clean(userInfo.username, 64)
    var displayName = cleanLabel(userInfo.displayName, 40)
    if (!displayName) displayName = handle || username
    // Keep query strings (?v=4) intact; clean() would strip ? and =.
    var avatar = String(userInfo.avatarUrl || "").slice(0, 300)
    var avatarMatch = /^https:\/\/([A-Za-z0-9.-]+)\/[A-Za-z0-9._~\/?=&%-]*$/.exec(avatar)
    var avatarHost = avatarMatch ? avatarMatch[1].toLowerCase() : ""
    if (avatarHost !== "avatars.githubusercontent.com"
        && avatarHost !== "github.com"
        && avatarHost.slice(-18) !== ".githubusercontent.com") avatar = ""
    profileAll = {
      tokens: totalTokens,
      cost: totalCost,
      activeDays: totalActiveDays,
      user: {
        name: displayName,
        handle: handle,
        verified: userInfo.verified === true,
        avatar: avatar
      },
      days: days,
      ranges: {
        today: finalizeRange(aggToday),
        week: finalizeRange(aggWeek),
        month: finalizeRange(aggMonth),
        all: finalizeRange(aggAll, totalTokens, totalCost, totalActiveDays)
      }
    }
    profileFailed = false
    profileLoading = false
  }

  function refresh() {
    if (todayProc.running) return
    loading = true
    todayProc.running = true
  }

  function refreshDetails() {
    if (!weekProc.running) weekProc.running = true
    if (!monthProc.running) monthProc.running = true
  }

  function scaled(value) {
    var decimals = value >= 1000 ? 0 : value >= 10 ? 1 : 2
    return Commons.I18n.formatNumber(value, decimals)
  }

  function compact(value) {
    if (value === null || value === undefined) return "--"
    var n = Number(value)
    if (!isFinite(n)) return "--"
    if (n >= 1e9) return scaled(n / 1e9) + "B"
    if (n >= 1e6) return scaled(n / 1e6) + "M"
    if (n >= 1e3) return scaled(n / 1e3) + "K"
    return Commons.I18n.formatNumber(Math.round(n), 0)
  }

  function exact(value) {
    if (value === null || value === undefined) return "--"
    var n = Number(value)
    if (!isFinite(n)) return "--"
    return n.toLocaleString(Qt.locale(Commons.I18n.formatLocale), "f", 0)
  }

  function costText(value) {
    if (value === null || value === undefined) return "--"
    var n = Number(value)
    if (!isFinite(n)) return "--"
    var decimals = n > 0 && n < 0.01 ? 3 : 2
    return "$" + n.toLocaleString(Qt.locale(Commons.I18n.formatLocale), "f", decimals)
  }

  // ---- Popup.
  property bool popupOpen: false
  function close() { popupOpen = false }

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  readonly property string tooltipLines: {
    if (!today) return failed ? strings.t("error") : strings.t("starting")
    var lines = [strings.t("tooltip.today").arg(compact(today.tokens)).arg(costText(today.cost))]
    lines.push(strings.t("tooltip.messages").arg(exact(today.messages)))
    if (showAllDevices && allDevices)
      lines.push(strings.t("tooltip.allDevices").arg(compact(allDevices.tokens)).arg(costText(allDevices.cost)))
    if (showRank && rankDaily && rankDaily.rank !== null)
      lines.push(strings.t("tooltip.dailyRank").arg(exact(rankDaily.rank)).arg(exact(rankDaily.uniqueUsers)))
    if (showRank && rankAll && rankAll.rank !== null)
      lines.push(strings.t("tooltip.overallRank").arg(exact(rankAll.rank)).arg(exact(rankAll.uniqueUsers)))
    lines.push(strings.t("tooltip.hint"))
    return lines.join("\n")
  }

  onPopupOpenChanged: {
    if (popupOpen) {
      flick.contentY = 0
      refreshDetails()
      refreshOnline()
      if (!todayProc.running) refresh()
    }
  }

  // One poll in flight at a time; the timer only fires while the widget lives.
  Timer {
    interval: root.intervalSec * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  Timer {
    interval: root.devicesIntervalSec * 1000
    running: (root.showAllDevices || root.showRank) && root.username !== ""
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refreshOnline()
  }

  Process {
    id: statusProc
    command: ["/usr/bin/timeout", "--kill-after=2s", "10s", "tokens", "status", "--json"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyStatus(text)
    }
    Component.onCompleted: running = true
  }

  Process {
    id: devicesProc
    command: [
      "/usr/bin/curl", "-fsS", "--max-time", "15", "--max-filesize", "262144",
      "https://tokens.ci/api/users/" + encodeURIComponent(root.username) + "/devices"
    ]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyDevices(text)
    }
    onExited: function(exitCode) {
      root.devicesLoading = false
      if (exitCode !== 0) root.devicesFailed = true
    }
  }

  Process {
    id: profileProc
    command: [
      "/usr/bin/curl", "-fsS", "--max-time", "15", "--max-filesize", "1048576",
      "https://tokens.ci/api/users/" + encodeURIComponent(root.username) + "?period=all"
    ]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyProfile(text)
    }
    onExited: function(exitCode) {
      root.profileLoading = false
      if (exitCode !== 0) root.profileFailed = true
    }
  }

  Process {
    id: rankDailyProc
    command: [
      "/usr/bin/curl", "-fsS", "--max-time", "15", "--max-filesize", "262144",
      "https://tokens.ci/api/leaderboard?period=today&from=" + encodeURIComponent(root.localTodayKey())
        + "&search=" + encodeURIComponent(root.username) + "&limit=1"
    ]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyRank(text, "daily")
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.rankFailed = true
        root.rankLoading = false
      }
    }
  }

  Process {
    id: rankAllProc
    command: [
      "/usr/bin/curl", "-fsS", "--max-time", "15", "--max-filesize", "262144",
      "https://tokens.ci/api/leaderboard?period=all&search=" + encodeURIComponent(root.username) + "&limit=1"
    ]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyRank(text, "all")
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.rankFailed = true
        root.rankLoading = false
      }
    }
  }

  Process {
    id: todayProc
    command: ["/usr/bin/timeout", "--kill-after=2s", "20s", "tokens", "submit", "--dry-run", "--today", "--json"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyToday(text)
    }
    onExited: function(exitCode) {
      root.loading = false
      if (exitCode !== 0) root.failed = true
      if (root.username === "" && !statusProc.running) statusProc.running = true
      if (root.popupOpen) root.refreshDetails()
    }
  }

  Process {
    id: weekProc
    command: ["/usr/bin/timeout", "--kill-after=2s", "20s", "tokens", "submit", "--dry-run", "--week", "--json"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyWeek(text)
    }
  }

  Process {
    id: monthProc
    command: ["/usr/bin/timeout", "--kill-after=2s", "20s", "tokens", "submit", "--dry-run", "--month", "--json"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyMonth(text)
    }
  }

  readonly property real padX: Style.space(7)

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: ""
    labelVisible: false
    hasVisualContent: true
    fixedWidth: root.vertical ? root.barSize : Math.ceil(row.implicitWidth + root.padX * 2)
    fixedHeight: root.vertical ? Math.ceil(column.implicitHeight + Style.space(12)) : root.barSize
    tooltipText: root.popupOpen ? "" : root.tooltipLines
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.refresh()
        root.refreshOnline()
        if (root.popupOpen) root.refreshDetails()
      } else {
        root.popupOpen = !root.popupOpen
      }
    }
  }

  Row {
    id: row
    visible: !root.vertical
    anchors.centerIn: parent
    spacing: Style.space(5)
    scale: button.pressScale
    opacity: root.failed && !root.today ? 0.55 : 1

    Text {
      textFormat: Text.PlainText
      text: "󰆙"
      anchors.verticalCenter: parent.verticalCenter
      color: root.fg
      font.family: button.fontFamily
      font.pixelSize: Style.font.title
      renderType: Text.NativeRendering
    }

    Text {
      textFormat: Text.PlainText
      text: root.compact(root.today ? root.today.tokens : null)
      anchors.verticalCenter: parent.verticalCenter
      color: root.fg
      font.family: button.fontFamily
      font.pixelSize: Style.font.body
      font.bold: true
      renderType: Text.NativeRendering
    }

    Text {
      visible: root.showCost
      textFormat: Text.PlainText
      text: root.costText(root.today ? root.today.cost : null)
      anchors.verticalCenter: parent.verticalCenter
      color: Util.alpha(root.fg, 0.7)
      font.family: button.fontFamily
      font.pixelSize: Style.font.body
      renderType: Text.NativeRendering
    }

    Text {
      visible: root.showAllDevicesInBar && root.showAllDevices && root.allDevices !== null
      textFormat: Text.PlainText
      text: "· " + root.compact(root.allDevices ? root.allDevices.tokens : null)
      anchors.verticalCenter: parent.verticalCenter
      color: Util.alpha(root.fg, 0.7)
      font.family: button.fontFamily
      font.pixelSize: Style.font.body
      renderType: Text.NativeRendering
    }

    Text {
      visible: root.showRankInBar && root.showRank && (root.rankDaily !== null || root.rankAll !== null)
      textFormat: Text.PlainText
      text: "· " + (root.rankDaily && root.rankDaily.rank !== null ? "#" + root.rankDaily.rank : "--")
        + "/" + (root.rankAll && root.rankAll.rank !== null ? "#" + root.rankAll.rank : "--")
      anchors.verticalCenter: parent.verticalCenter
      color: Util.alpha(root.fg, 0.7)
      font.family: button.fontFamily
      font.pixelSize: Style.font.body
      renderType: Text.NativeRendering
    }
  }

  Column {
    id: column
    visible: root.vertical
    anchors.centerIn: parent
    spacing: Style.space(3)
    scale: button.pressScale

    Text {
      textFormat: Text.PlainText
      text: "󰆙"
      anchors.horizontalCenter: parent.horizontalCenter
      color: root.fg
      font.family: button.fontFamily
      font.pixelSize: Style.font.title
      renderType: Text.NativeRendering
    }

    Text {
      textFormat: Text.PlainText
      text: root.compact(root.today ? root.today.tokens : null)
      anchors.horizontalCenter: parent.horizontalCenter
      color: root.fg
      font.family: button.fontFamily
      font.pixelSize: Style.font.bodySmall
      renderType: Text.NativeRendering
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(380))
    contentHeight: popup.fittedContentHeight(card.implicitHeight)

    Flickable {
      id: flick
      anchors.fill: parent
      contentWidth: width
      contentHeight: card.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      flickableDirection: Flickable.VerticalFlick
      interactive: contentHeight > height

      onHeightChanged: contentY = Math.max(0, Math.min(contentY, contentHeight - height))

      // Transparent wheel catcher above the card: it takes wheel events but
      // leaves clicks and drags to the card and the Flickable below.
      Item {
        width: flick.width
        height: flick.height
        y: flick.contentY
        z: 1000

        WheelHandler {
          onWheel: function(event) {
            var delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.pixelDelta.y
            if (delta === 0) return
            var maxY = Math.max(0, flick.contentHeight - flick.height)
            flick.contentY = Math.max(0, Math.min(maxY, flick.contentY - delta * 0.7))
            event.accepted = true
          }
        }
      }

      Card {
        id: card
        width: flick.width - (flick.contentHeight > flick.height ? Style.space(10) : 0)
        strings: strings
        today: root.today
        week: root.week
        month: root.month
        failed: root.failed
        lastUpdated: root.lastUpdated
        allDevices: root.allDevices
        devicesLoading: root.devicesLoading
        devicesFailed: root.devicesFailed
        showAllDevices: root.showAllDevices
        rankDaily: root.rankDaily
        rankAll: root.rankAll
        rankLoading: root.rankLoading
        rankFailed: root.rankFailed
        showRank: root.showRank
        profileAll: root.profileAll
        profileLoading: root.profileLoading
        profileFailed: root.profileFailed
        fontFamily: button.fontFamily

        onTabChanged: flick.contentY = 0
      }

      Rectangle {
        visible: flick.contentHeight > flick.height
        z: 10
        width: Style.space(3)
        height: Math.max(Style.space(24), flick.height * flick.height / Math.max(1, flick.contentHeight))
        radius: width / 2
        color: Util.alpha(Commons.Color.popups.text, 0.3)
        x: flick.width - width
        y: flick.contentY / Math.max(1, flick.contentHeight - flick.height) * (flick.height - height)
      }
    }
  }
}
