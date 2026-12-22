import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "ModelIcons.js" as ModelIcons

// Click-open details card. Pure view: BarWidget owns polling and binds data.
Column {
  id: card

  property var strings: null
  property var today: null
  property var week: null
  property var month: null
  property bool failed: false
  property var lastUpdated: null
  property var allDevices: null
  property bool devicesLoading: false
  property bool devicesFailed: false
  property bool showAllDevices: true
  property var rankDaily: null
  property var rankAll: null
  property bool rankLoading: false
  property bool rankFailed: false
  property bool showRank: true
  property var profileAll: null
  property bool profileLoading: false
  property bool profileFailed: false
  property string fontFamily: Style.font.family
  property string tab: "local"
  property string range: "month"
  property string family: ""

  readonly property bool allTab: card.tab === "all" && card.showAllDevices
  readonly property var rangeData: card.profileAll && card.profileAll.ranges ? card.profileAll.ranges[card.range] : null
  readonly property var filteredModels: {
    if (!card.rangeData || !card.rangeData.models) return []
    if (!card.family) return card.rangeData.models
    return card.rangeData.models.filter(function(model) {
      return (model.slug || "other") === card.family
    })
  }
  readonly property int chartActiveCount: card.range === "today" ? 1 : card.range === "week" ? 7 : 30
  readonly property color fg: Commons.Color.popups.text
  readonly property color dim: Util.alpha(fg, 0.68)
  readonly property color accent: Commons.Color.accent
  readonly property color line: Util.alpha(fg, 0.12)
  readonly property color track: Util.alpha(fg, 0.09)
  readonly property var locale: Qt.locale(Commons.I18n.formatLocale)
  readonly property string cssFg: "rgb(" + Math.round(fg.r * 255) + "," + Math.round(fg.g * 255) + "," + Math.round(fg.b * 255) + ")"

  spacing: Style.space(10)

  function t(key) { return strings ? strings.t(key) : key }
  function tn(key, count) { return strings ? strings.tn(key, count) : key }

  function exact(value) {
    if (value === null || value === undefined) return "--"
    var n = Number(value)
    if (!isFinite(n)) return "--"
    return n.toLocaleString(card.locale, "f", 0)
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

  function costText(value) {
    if (value === null || value === undefined) return "--"
    var n = Number(value)
    if (!isFinite(n)) return "--"
    var decimals = n > 0 && n < 0.01 ? 3 : 2
    return "$" + n.toLocaleString(card.locale, "f", decimals)
  }

  function priceText(value) {
    if (value === null || value === undefined) return "--"
    var n = Number(value)
    if (!isFinite(n)) return "--"
    var decimals = n >= 1 ? 2 : 3
    return card.t("pricePerM").arg("$" + Commons.I18n.formatNumber(n, decimals))
  }

  function percentText(share) {
    var n = (Number(share) || 0) * 100
    return Commons.I18n.formatNumber(n, n >= 10 ? 1 : 2) + "%"
  }

  function rankValue(entry) {
    if (!entry || entry.rank === null || entry.rank === undefined) return "--"
    return "#" + exact(entry.rank)
  }

  function rankTotal(entry) {
    if (!entry || entry.uniqueUsers === null || entry.uniqueUsers === undefined) return ""
    return "/ " + exact(entry.uniqueUsers)
  }

  function updatedText() {
    if (!card.lastUpdated) return ""
    return t("updated").arg(card.lastUpdated.toLocaleTimeString(card.locale, "HH:mm"))
  }

  function monthText() {
    if (!card.month) return "--"
    return t("monthSummary")
      .arg(compact(card.month.tokens))
      .arg(costText(card.month.cost))
      .arg(tn("activeDays", card.month.activeDays).arg(exact(card.month.activeDays)))
  }

  function maxTokens(days) {
    if (!days || !days.length) return 0
    var max = 0
    for (var i = 0; i < days.length; i++) {
      var tokens = Number(days[i].tokens) || 0
      if (tokens > max) max = tokens
    }
    return max
  }

  function userInitial() {
    var name = card.profileAll && card.profileAll.user ? String(card.profileAll.user.name || "") : ""
    if (!name) name = String(card.profileAll && card.profileAll.user ? card.profileAll.user.handle || "" : "")
    return name ? name.charAt(0).toUpperCase() : "T"
  }

  function iconSource(slug) {
    return ModelIcons.svgSource(slug || "", card.cssFg)
  }

  function rangeLabel(key) {
    if (key === "today") return card.t("today")
    if (key === "week") return card.t("range7d")
    if (key === "month") return card.t("range30d")
    return card.t("rangeAll")
  }

  function chartRangeText() {
    var days = card.profileAll ? card.profileAll.days : null
    if (!days || !days.length || !days[0].date) return ""
    var first = String(days[0].date)
    var last = String(days[days.length - 1].date)
    return first.slice(5) + " – " + last.slice(5)
  }

  function selectedFamilyName() {
    if (!card.family || !card.rangeData) return ""
    var families = card.rangeData.families || []
    for (var i = 0; i < families.length; i++) {
      if ((families[i].slug || "other") === card.family) return families[i].name
    }
    return ""
  }

  function setRange(key) {
    card.range = key
    if (card.family === "" || !card.profileAll || !card.profileAll.ranges || !card.profileAll.ranges[key]) return
    var families = card.profileAll.ranges[key].families || []
    for (var i = 0; i < families.length; i++) {
      if ((families[i].slug || "other") === card.family) return
    }
    card.family = ""
  }

  // ---- Reusable pieces.
  component RankBlock: Column {
    id: block
    property string label: ""
    property var entry: null
    spacing: Style.space(2)

    Text {
      textFormat: Text.PlainText
      text: block.label
      color: card.dim
      font.family: card.fontFamily
      font.pixelSize: Style.font.bodySmall
    }
    Row {
      spacing: Style.space(4)
      Text {
        textFormat: Text.PlainText
        text: card.rankValue(block.entry)
        color: card.accent
        font.family: card.fontFamily
        font.pixelSize: Style.font.title
        font.bold: true
      }
      Text {
        textFormat: Text.PlainText
        text: card.rankTotal(block.entry)
        anchors.verticalCenter: parent.verticalCenter
        color: card.dim
        font.family: card.fontFamily
        font.pixelSize: Style.font.bodySmall
      }
    }
  }

  component SummaryBlock: Column {
    id: summary
    property string label: ""
    property var tokens: null
    property var cost: null
    spacing: Style.space(2)

    Text {
      textFormat: Text.PlainText
      text: summary.label
      color: card.dim
      font.family: card.fontFamily
      font.pixelSize: Style.font.bodySmall
    }
    Text {
      textFormat: Text.PlainText
      text: card.compact(summary.tokens)
      color: card.fg
      font.family: card.fontFamily
      font.pixelSize: Style.font.subtitle
      font.bold: true
    }
    Text {
      textFormat: Text.PlainText
      text: card.costText(summary.cost)
      color: card.dim
      font.family: card.fontFamily
      font.pixelSize: Style.font.bodySmall
    }
  }

  component ModelLogo: Item {
    id: logo
    property string slug: ""
    property string model: ""
    property real size: Style.space(16)
    readonly property string resolvedSlug: slug !== "" ? slug : ModelIcons.slugFor(model)
    readonly property string src: card.iconSource(resolvedSlug)
    width: size
    height: size

    Image {
      visible: logo.src !== ""
      anchors.fill: parent
      source: logo.src
      sourceSize.width: 32
      sourceSize.height: 32
      fillMode: Image.PreserveAspectFit
      smooth: true
    }
    Text {
      visible: logo.src === ""
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: "◆"
      color: card.dim
      font.family: card.fontFamily
      font.pixelSize: Style.font.caption
    }
  }

  component Segment: Rectangle {
    id: seg
    property string label: ""
    property bool selected: false
    property bool hovered: false
    signal clicked()
    height: Style.space(26)
    radius: Style.space(7)
    color: selected ? Util.alpha(card.fg, 0.12) : (hovered ? Util.alpha(card.fg, 0.06) : "transparent")
    border.width: selected ? 1 : 0
    border.color: Util.alpha(card.fg, 0.08)
    Behavior on color { ColorAnimation { duration: Style.duration(140) } }

    Text {
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: seg.label
      color: seg.selected ? card.accent : (seg.hovered ? card.fg : card.dim)
      font.family: card.fontFamily
      font.pixelSize: Style.font.bodySmall
      font.bold: seg.selected
      Behavior on color { ColorAnimation { duration: Style.duration(140) } }
    }
    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onContainsMouseChanged: seg.hovered = containsMouse
      onClicked: seg.clicked()
    }
  }

  component LogoBadge: Rectangle {
    id: badge
    property string slug: ""
    property string model: ""
    property string glyph: ""
    property real badgeSize: Style.space(24)
    property real logoSize: Style.space(15)
    width: badgeSize
    height: badgeSize
    radius: Style.space(6)
    color: card.track

    ModelLogo {
      visible: badge.glyph === ""
      anchors.centerIn: parent
      slug: badge.slug
      model: badge.model
      size: badge.logoSize
    }
    Text {
      visible: badge.glyph !== ""
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: badge.glyph
      color: card.dim
      font.family: card.fontFamily
      font.pixelSize: Style.font.bodySmall
      renderType: Text.NativeRendering
    }
  }

  component SectionHeader: Item {
    id: header
    property string label: ""
    property string trailing: ""
    width: parent ? parent.width : 0
    height: Math.max(headerLabel.implicitHeight, headerTrailing.implicitHeight)

    Text {
      id: headerLabel
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: header.label
      color: card.fg
      font.family: card.fontFamily
      font.pixelSize: Style.font.bodySmall
      font.bold: true
    }
    Text {
      id: headerTrailing
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: header.trailing
      color: card.dim
      font.family: card.fontFamily
      font.pixelSize: Style.font.bodySmall
    }
  }

  component DayBars: Item {
    id: chart
    property var days: []
    property real maxValue: 0
    property bool dense: false
    property int activeCount: 30
    height: dense ? Style.space(68) : Style.space(52)
    readonly property int dayCount: days && days.length ? days.length : 0

    Row {
      id: bars
      anchors.fill: parent
      spacing: chart.dense ? Style.space(2) : Style.space(4)

      Repeater {
        model: chart.days || []

        Item {
          id: barCol
          readonly property int total: chart.dayCount
          readonly property bool isToday: index === total - 1
          readonly property bool inRange: index >= total - Math.min(total, chart.activeCount)
          readonly property real barArea: bars.height - Style.space(16)
          width: Math.max(1, (bars.width - bars.spacing * (total - 1)) / Math.max(1, total))
          height: bars.height

          Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: dayLabel.top
            anchors.bottomMargin: Style.space(3)
            width: chart.dense ? Math.max(1, parent.width - 1) : Math.min(Style.space(18), parent.width)
            height: modelData.tokens > 0
              ? Math.max(2, Math.round(barCol.barArea * Math.min(1, modelData.tokens / Math.max(1, chart.maxValue))))
              : 2
            radius: chart.dense ? 1 : Style.space(2)
            color: modelData.tokens > 0
              ? (barCol.isToday ? card.accent : Util.alpha(card.accent, barCol.inRange ? 0.45 : 0.16))
              : card.line
            Behavior on height { NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: Style.duration(160) } }
          }

          Text {
            id: dayLabel
            visible: !chart.dense || index === 0 || index === barCol.total - 1 || index === Math.floor((barCol.total - 1) / 2)
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            textFormat: Text.PlainText
            text: String(modelData.day)
            color: barCol.isToday ? card.fg : card.dim
            font.family: card.fontFamily
            font.pixelSize: Style.font.caption
          }
        }
      }
    }
  }

  // ---- Header.
  Item {
    width: card.width
    height: Math.max(headerTitle.implicitHeight, headerUpdated.implicitHeight)

    Row {
      id: headerTitle
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(6)

      Text {
        textFormat: Text.PlainText
        text: "󰆙"
        color: card.dim
        font.family: card.fontFamily
        font.pixelSize: Style.font.title
        renderType: Text.NativeRendering
      }
      Text {
        textFormat: Text.PlainText
        text: card.t("title")
        color: card.fg
        font.family: card.fontFamily
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }
    }

    Text {
      id: headerUpdated
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: card.updatedText()
      color: card.dim
      font.family: card.fontFamily
      font.pixelSize: Style.font.bodySmall
    }
  }

  // ---- Today hero: local tokens on the left, cost on the right.
  Item {
    width: card.width
    height: heroLeft.implicitHeight

    Column {
      id: heroLeft
      anchors.left: parent.left
      spacing: Style.space(2)

      Text {
        textFormat: Text.PlainText
        text: card.t("todayLocal")
        color: card.dim
        font.family: card.fontFamily
        font.pixelSize: Style.font.bodySmall
      }
      Text {
        textFormat: Text.PlainText
        text: card.today ? card.exact(card.today.tokens) : "--"
        color: card.fg
        font.family: card.fontFamily
        font.pixelSize: Style.font.display
        font.bold: true
      }
    }

    Column {
      anchors.right: parent.right
      spacing: Style.space(2)

      Text {
        anchors.right: parent.right
        textFormat: Text.PlainText
        text: card.t("cost")
        color: card.dim
        font.family: card.fontFamily
        font.pixelSize: Style.font.bodySmall
      }
      Text {
        anchors.right: parent.right
        textFormat: Text.PlainText
        text: card.today ? card.costText(card.today.cost) : "--"
        color: card.accent
        font.family: card.fontFamily
        font.pixelSize: Style.font.display
        font.bold: true
      }
    }
  }

  // ---- Live leaderboard ranks (tokens.ci).
  Column {
    visible: card.showRank
    width: card.width
    spacing: Style.space(3)

    Row {
      width: parent.width
      spacing: Style.space(12)

      RankBlock {
        width: (parent.width - parent.spacing) / 2
        label: card.t("dailyRank")
        entry: card.rankDaily
      }
      RankBlock {
        width: (parent.width - parent.spacing) / 2
        label: card.t("overallRank")
        entry: card.rankAll
      }
    }

    Text {
      visible: card.rankFailed
      width: parent.width
      wrapMode: Text.WordWrap
      textFormat: Text.PlainText
      text: card.t("rankError")
      color: Commons.Color.urgent
      font.family: card.fontFamily
      font.pixelSize: Style.font.bodySmall
    }
  }

  // ---- Scope tabs.
  Rectangle {
    visible: card.showAllDevices
    width: card.width
    height: Style.space(32)
    radius: Style.space(9)
    color: card.track

    Row {
      anchors.fill: parent
      anchors.margins: Style.space(3)
      spacing: Style.space(2)

      Repeater {
        model: [
          { key: "local", label: card.t("tabLocal") },
          { key: "all", label: card.t("tabAll") }
        ]

        Segment {
          width: (parent.width - parent.spacing) / 2
          label: modelData.label
          selected: card.tab === modelData.key
          onClicked: card.tab = modelData.key
        }
      }
    }
  }

  // ================= Local device tab =================
  Item {
    visible: !card.allTab
    width: card.width
    height: visible ? localColumn.implicitHeight : 0

    Column {
      id: localColumn
      width: parent.width
      spacing: card.spacing

      // Today's breakdown.
      Column {
        width: parent.width
        spacing: Style.space(4)

        Repeater {
          model: card.today ? [
            { label: card.t("input"), value: card.exact(card.today.breakdown.input) },
            { label: card.t("output"), value: card.exact(card.today.breakdown.output) },
            { label: card.t("cacheRead"), value: card.exact(card.today.breakdown.cacheRead) }
          ].concat(card.today.breakdown.cacheWrite > 0
            ? [{ label: card.t("cacheWrite"), value: card.exact(card.today.breakdown.cacheWrite) }] : [])
           .concat(card.today.breakdown.reasoning > 0
            ? [{ label: card.t("reasoning"), value: card.exact(card.today.breakdown.reasoning) }] : [])
           .concat([{ label: card.t("messages"), value: card.exact(card.today.messages) }]) : []

          Item {
            id: statRow
            property string label: modelData.label
            property string value: modelData.value
            width: card.width
            height: Math.max(labelText.implicitHeight, valueText.implicitHeight)

            Text {
              id: labelText
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: statRow.label
              color: card.dim
              font.family: card.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
            Text {
              id: valueText
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: statRow.value
              color: card.fg
              font.family: card.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
          }
        }
      }

      Rectangle {
        width: card.width
        height: 1
        color: card.line
      }

      // Local daily tokens.
      SectionHeader {
        label: card.t("localDaily")
        trailing: card.week
          ? card.t("weekSummary").arg(card.compact(card.week.tokens)).arg(card.costText(card.week.cost))
          : "--"
      }
      DayBars {
        width: card.width
        days: card.week && card.week.days ? card.week.days : []
        maxValue: card.maxTokens(card.week ? card.week.days : [])
        dense: false
      }

      // This month.
      Column {
        width: card.width
        spacing: Style.space(2)

        Text {
          textFormat: Text.PlainText
          text: card.t("thisMonth")
          color: card.dim
          font.family: card.fontFamily
          font.pixelSize: Style.font.bodySmall
        }
        Text {
          width: parent.width
          wrapMode: Text.WordWrap
          textFormat: Text.PlainText
          text: card.monthText()
          color: card.fg
          font.family: card.fontFamily
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }
      }

      Rectangle {
        width: card.width
        height: 1
        color: card.line
      }

      // Clients and models used today on this device.
      Column {
        width: parent.width
        spacing: Style.space(4)

        Text {
          textFormat: Text.PlainText
          text: card.t("clientsModels")
          color: card.fg
          font.family: card.fontFamily
          font.pixelSize: Style.font.bodySmall
          font.bold: true
        }

        Repeater {
          model: card.today && card.today.clients ? card.today.clients.slice(0, 5) : []

          Item {
            id: clientRow
            property var entry: modelData
            width: card.width
            height: Math.max(Style.space(18), clientName.implicitHeight)

            ModelLogo {
              id: clientLogo
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              model: clientRow.entry.model
              size: Style.space(14)
            }
            Text {
              id: clientTokens
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: card.compact(clientRow.entry.tokens)
              color: card.dim
              font.family: card.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
            Text {
              id: clientName
              anchors.left: clientLogo.right
              anchors.leftMargin: Style.space(6)
              anchors.right: clientTokens.left
              anchors.rightMargin: Style.space(8)
              anchors.verticalCenter: parent.verticalCenter
              elide: Text.ElideRight
              textFormat: Text.PlainText
              text: clientRow.entry.client + (clientRow.entry.model ? " · " + clientRow.entry.model : "")
              color: card.fg
              font.family: card.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
          }
        }

        Text {
          visible: !card.today || !card.today.clients || card.today.clients.length === 0
          textFormat: Text.PlainText
          text: card.t("noClients")
          color: card.dim
          font.family: card.fontFamily
          font.pixelSize: Style.font.bodySmall
        }
      }
    }
  }

  // ================= All devices tab =================
  Item {
    visible: card.allTab
    width: card.width
    height: visible ? allColumn.implicitHeight : 0

    Column {
      id: allColumn
      width: parent.width
      spacing: card.spacing

      // Time-range filter.
      Rectangle {
        width: parent.width
        height: Style.space(32)
        radius: Style.space(9)
        color: card.track

        Row {
          anchors.fill: parent
          anchors.margins: Style.space(3)
          spacing: Style.space(2)

          Repeater {
            model: [
              { key: "today", label: card.t("today") },
              { key: "week", label: card.t("range7d") },
              { key: "month", label: card.t("range30d") },
              { key: "all", label: card.t("rangeAll") }
            ]

            Segment {
              width: (parent.width - parent.spacing * 3) / 4
              label: modelData.label
              selected: card.range === modelData.key
              onClicked: card.setRange(modelData.key)
            }
          }
        }
      }

      // Share-card summary for the selected range.
      Rectangle {
        width: parent.width
        height: sharePanel.implicitHeight + Style.space(20)
        radius: Style.space(10)
        color: Util.alpha(card.fg, 0.045)
        border.width: 1
        border.color: Util.alpha(card.fg, 0.09)

        Column {
          id: sharePanel
          x: Style.space(12)
          y: Style.space(10)
          width: parent.width - Style.space(24)
          spacing: Style.space(2)

          // Share-card identity row.
          Item {
            width: parent.width
            height: Math.max(identityRow.implicitHeight, rankPill.implicitHeight)

            Row {
              id: identityRow
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(7)

              ClippingRectangle {
                width: Style.space(28)
                height: Style.space(28)
                radius: width / 2
                color: Util.alpha(card.accent, 0.16)
                border.width: 1
                border.color: Util.alpha(card.fg, 0.16)

                Image {
                  id: avatarImage
                  anchors.fill: parent
                  source: card.profileAll && card.profileAll.user ? card.profileAll.user.avatar : ""
                  sourceSize.width: 56
                  sourceSize.height: 56
                  fillMode: Image.PreserveAspectCrop
                  asynchronous: true
                  cache: true
                  smooth: true
                  visible: status === Image.Ready
                }
                Text {
                  anchors.centerIn: parent
                  visible: avatarImage.status !== Image.Ready
                  textFormat: Text.PlainText
                  text: card.userInitial()
                  color: card.accent
                  font.family: card.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  font.bold: true
                }
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: card.profileAll && card.profileAll.user ? card.profileAll.user.name : ""
                color: card.fg
                font.family: card.fontFamily
                font.pixelSize: Style.font.bodySmall
                font.bold: true
              }
              Text {
                visible: card.profileAll && card.profileAll.user && card.profileAll.user.verified === true
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: "󰗠"
                color: card.accent
                font.family: card.fontFamily
                font.pixelSize: Style.font.bodySmall
                renderType: Text.NativeRendering
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: card.profileAll && card.profileAll.user && card.profileAll.user.handle
                  ? "@" + card.profileAll.user.handle : ""
                color: card.dim
                font.family: card.fontFamily
                font.pixelSize: Style.font.caption
              }
            }

            Rectangle {
              id: rankPill
              visible: card.rankAll && card.rankAll.rank !== null
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              height: Style.space(20)
              width: rankPillText.implicitWidth + Style.space(14)
              radius: height / 2
              color: Util.alpha(card.accent, 0.12)
              border.width: 1
              border.color: Util.alpha(card.accent, 0.35)

              Text {
                id: rankPillText
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: card.rankAll && card.rankAll.rank !== null
                  ? card.t("rankBadge").arg(card.exact(card.rankAll.rank)) : ""
                color: card.accent
                font.family: card.fontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
              }
            }
          }

          Item {
            width: parent.width
            height: Math.max(shareLabel.implicitHeight, shareAvg.implicitHeight)

            Text {
              id: shareLabel
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: card.t("tabAll") + " · " + card.rangeLabel(card.range)
              color: card.dim
              font.family: card.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
            Text {
              id: shareAvg
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: card.rangeData && card.rangeData.tokens > 0
                ? card.priceText(card.rangeData.cost / card.rangeData.tokens * 1e6)
                : ""
              color: card.dim
              font.family: card.fontFamily
              font.pixelSize: Style.font.caption
            }
          }

          Row {
            spacing: Style.space(5)
            Text {
              textFormat: Text.PlainText
              text: card.rangeData ? card.compact(card.rangeData.tokens) : "--"
              color: card.fg
              font.family: card.fontFamily
              font.pixelSize: Style.font.displayLarge
              font.bold: true
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "tokens"
              color: card.dim
              font.family: card.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
          }

          Row {
            spacing: Style.space(5)
            Text {
              textFormat: Text.PlainText
              text: card.rangeData ? card.costText(card.rangeData.cost) : "--"
              color: card.accent
              font.family: card.fontFamily
              font.pixelSize: Style.font.subtitle
              font.bold: true
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: card.rangeData
                ? "· " + card.tn("activeDays", card.rangeData.activeDays).arg(card.exact(card.rangeData.activeDays))
                  + " · " + card.tn("modelsCount", card.rangeData.modelCount).arg(card.exact(card.rangeData.modelCount))
                : ""
              color: card.dim
              font.family: card.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
          }
        }
      }

      // All-device daily tokens, 30 days; bars outside the selected range dim.
      SectionHeader {
        label: card.t("allDaily")
        trailing: card.chartRangeText()
      }
      DayBars {
        width: card.width
        days: card.profileAll && card.profileAll.days ? card.profileAll.days : []
        maxValue: card.maxTokens(card.profileAll ? card.profileAll.days : [])
        dense: true
        activeCount: card.chartActiveCount
      }

      Rectangle {
        width: card.width
        height: 1
        color: card.line
      }

      // Model families; click a row to filter the model breakdown.
      Column {
        width: parent.width
        spacing: Style.space(2)

        Item {
          width: parent.width
          height: Math.max(famHeaderLeft.implicitHeight, famHeaderRight.implicitHeight)

          Text {
            id: famHeaderLeft
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: card.t("modelTypes")
            color: card.fg
            font.family: card.fontFamily
            font.pixelSize: Style.font.bodySmall
            font.bold: true
          }
          Text {
            id: famHeaderRight
            visible: card.family !== ""
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: card.t("allFamilies")
            color: card.accent
            font.family: card.fontFamily
            font.pixelSize: Style.font.bodySmall
            MouseArea {
              anchors.fill: parent
              anchors.margins: -Style.space(4)
              cursorShape: Qt.PointingHandCursor
              onClicked: card.family = ""
            }
          }
          Text {
            visible: card.family === ""
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: card.rangeData
              ? card.tn("familiesCount", card.rangeData.familyCount).arg(card.exact(card.rangeData.familyCount))
              : ""
            color: card.dim
            font.family: card.fontFamily
            font.pixelSize: Style.font.bodySmall
          }
        }

        Repeater {
          model: card.rangeData ? card.rangeData.families.slice(0, 6) : []

          Item {
            id: familyRow
            property var entry: modelData
            property bool hovered: false
            readonly property bool selected: card.family === (entry.slug || "other")
            width: card.width
            height: Style.space(28)

            Rectangle {
              anchors.fill: parent
              anchors.leftMargin: -Style.space(5)
              anchors.rightMargin: -Style.space(5)
              radius: Style.space(6)
              color: familyRow.selected
                ? Util.alpha(card.accent, 0.08)
                : (familyRow.hovered ? Util.alpha(card.fg, 0.05) : "transparent")
              Behavior on color { ColorAnimation { duration: Style.duration(140) } }
            }

            LogoBadge {
              anchors.left: parent.left
              anchors.top: parent.top
              anchors.topMargin: Style.space(1)
              slug: familyRow.entry.slug || "other"
              badgeSize: Style.space(20)
              logoSize: Style.space(13)
            }
            Text {
              anchors.left: parent.left
              anchors.leftMargin: Style.space(27)
              anchors.right: familyRight.left
              anchors.rightMargin: Style.space(8)
              anchors.top: parent.top
              anchors.topMargin: Style.space(3)
              elide: Text.ElideRight
              textFormat: Text.PlainText
              text: familyRow.entry.name
              color: familyRow.selected ? card.accent : card.fg
              font.family: card.fontFamily
              font.pixelSize: Style.font.bodySmall
              font.bold: familyRow.selected
            }
            Row {
              id: familyRight
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.topMargin: Style.space(3)
              spacing: Style.space(5)
              Text {
                textFormat: Text.PlainText
                text: card.compact(familyRow.entry.tokens)
                color: familyRow.selected ? card.accent : card.fg
                font.family: card.fontFamily
                font.pixelSize: Style.font.bodySmall
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                text: card.percentText(familyRow.entry.share)
                anchors.verticalCenter: parent.verticalCenter
                color: card.dim
                font.family: card.fontFamily
                font.pixelSize: Style.font.caption
              }
            }
            Rectangle {
              anchors.left: parent.left
              anchors.leftMargin: Style.space(27)
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              anchors.bottomMargin: Style.space(1)
              height: 2
              radius: 1
              color: card.track
              Rectangle {
                width: Math.round(parent.width * Math.min(1, Math.max(0, familyRow.entry.share || 0)))
                height: parent.height
                radius: parent.radius
                color: Util.alpha(card.accent, familyRow.selected ? 1.0 : 0.45)
                Behavior on width { NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: Style.duration(140) } }
              }
            }
            MouseArea {
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onContainsMouseChanged: familyRow.hovered = containsMouse
              onClicked: card.family = familyRow.selected ? "" : (familyRow.entry.slug || "other")
            }
          }
        }
      }

      // Model breakdown, filtered by family chip.
      Column {
        width: parent.width
        spacing: Style.space(4)

        SectionHeader {
          label: card.t("modelDetails")
          trailing: card.rangeData
            ? (card.family ? card.selectedFamilyName() + " · " : "")
              + card.tn("modelsCount", card.filteredModels.length).arg(card.exact(card.filteredModels.length))
            : ""
        }

        Text {
          visible: card.rangeData && card.filteredModels.length === 0
          textFormat: Text.PlainText
          text: card.t("noModels")
          color: card.dim
          font.family: card.fontFamily
          font.pixelSize: Style.font.bodySmall
        }

        Repeater {
          model: card.filteredModels.slice(0, 6)

          Item {
            id: modelRow
            property var entry: modelData
            width: card.width
            height: Style.space(36)

            LogoBadge {
              anchors.left: parent.left
              anchors.top: parent.top
              slug: modelRow.entry.slug || "other"
            }
            Text {
              id: modelTokens
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.topMargin: Style.space(3)
              textFormat: Text.PlainText
              text: card.compact(modelRow.entry.tokens)
              color: card.fg
              font.family: card.fontFamily
              font.pixelSize: Style.font.bodySmall
              font.bold: true
            }
            Text {
              id: modelName
              anchors.left: parent.left
              anchors.leftMargin: Style.space(30)
              anchors.right: modelTokens.left
              anchors.rightMargin: Style.space(8)
              anchors.top: parent.top
              anchors.topMargin: Style.space(3)
              elide: Text.ElideRight
              textFormat: Text.PlainText
              text: modelRow.entry.name
              color: card.fg
              font.family: card.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
            Text {
              anchors.left: parent.left
              anchors.leftMargin: Style.space(30)
              anchors.top: modelName.bottom
              anchors.topMargin: Style.space(1)
              textFormat: Text.PlainText
              text: card.costText(modelRow.entry.cost)
                + " · " + card.priceText(modelRow.entry.pricePerM)
                + " · " + card.percentText(modelRow.entry.share)
              color: card.dim
              font.family: card.fontFamily
              font.pixelSize: Style.font.caption
            }
            Rectangle {
              anchors.left: parent.left
              anchors.leftMargin: Style.space(30)
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              height: 2
              radius: 1
              color: card.track
              Rectangle {
                width: Math.round(parent.width * Math.min(1, Math.max(0, modelRow.entry.share || 0)))
                height: parent.height
                radius: parent.radius
                color: Util.alpha(card.accent, 0.8)
                Behavior on width { NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
              }
            }
          }
        }
      }

      Rectangle {
        width: card.width
        height: 1
        color: card.line
      }

      // Per-device totals.
      Column {
        width: parent.width
        spacing: Style.space(4)

        SectionHeader {
          label: card.t("devices")
          trailing: card.allDevices
            ? card.tn("devicesCount", card.allDevices.devices.length).arg(card.exact(card.allDevices.devices.length))
            : ""
        }

        Repeater {
          model: card.allDevices && card.allDevices.devices ? card.allDevices.devices.slice(0, 5) : []

          Item {
            id: deviceRow
            property var entry: modelData
            width: card.width
            height: Style.space(32)

            LogoBadge {
              anchors.left: parent.left
              anchors.top: parent.top
              glyph: "󰌢"
              badgeSize: Style.space(22)
              color: deviceRow.entry.isCurrent ? Util.alpha(card.accent, 0.16) : card.track
            }
            Text {
              id: deviceTokens
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.topMargin: Style.space(2)
              textFormat: Text.PlainText
              text: card.compact(deviceRow.entry.tokens)
              color: card.fg
              font.family: card.fontFamily
              font.pixelSize: Style.font.bodySmall
              font.bold: true
            }
            Text {
              id: deviceName
              anchors.left: parent.left
              anchors.leftMargin: Style.space(28)
              anchors.right: deviceTokens.left
              anchors.rightMargin: Style.space(8)
              anchors.top: parent.top
              anchors.topMargin: Style.space(2)
              elide: Text.ElideRight
              textFormat: Text.PlainText
              text: deviceRow.entry.name + (deviceRow.entry.isCurrent ? " · " + card.t("currentDevice") : "")
              color: deviceRow.entry.isCurrent ? card.accent : card.fg
              font.family: card.fontFamily
              font.pixelSize: Style.font.bodySmall
              font.bold: deviceRow.entry.isCurrent
            }
            Text {
              anchors.left: parent.left
              anchors.leftMargin: Style.space(28)
              anchors.top: deviceName.bottom
              anchors.topMargin: Style.space(1)
              textFormat: Text.PlainText
              text: card.costText(deviceRow.entry.cost)
                + " · " + card.tn("activeDays", deviceRow.entry.activeDays).arg(card.exact(deviceRow.entry.activeDays))
              color: card.dim
              font.family: card.fontFamily
              font.pixelSize: Style.font.caption
            }
          }
        }

        Text {
          visible: card.devicesFailed && !card.allDevices
          textFormat: Text.PlainText
          text: card.t("devicesError")
          color: Commons.Color.urgent
          font.family: card.fontFamily
          font.pixelSize: Style.font.bodySmall
        }
      }

      Text {
        visible: card.profileFailed
        width: parent.width
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        text: card.t("profileError")
        color: Commons.Color.urgent
        font.family: card.fontFamily
        font.pixelSize: Style.font.bodySmall
      }
    }
  }

  // ---- Status and footer.
  Text {
    width: parent.width
    visible: card.failed || card.today === null
    wrapMode: Text.WordWrap
    textFormat: Text.PlainText
    text: card.failed ? card.t("error") : card.t("starting")
    color: card.failed ? Commons.Color.urgent : card.dim
    font.family: card.fontFamily
    font.pixelSize: Style.font.bodySmall
  }

  Text {
    width: parent.width
    textFormat: Text.PlainText
    text: card.t("footer")
    color: card.dim
    font.family: card.fontFamily
    font.pixelSize: Style.font.caption
  }
}
