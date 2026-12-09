import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// The bar icon: lights up with a count when files arrive over Taildrop, and
// opens a card listing recent arrivals. Click a file to open it, right-click
// it to show it in its folder. Right-click the icon to open the folder.
//
// Everything it shows comes from the files bin/watch keeps in the state
// folder (see Service.qml), read directly rather than through the service, so
// it works under any bar and every monitor's copy stays in step.
BarWidget {
  id: root
  moduleName: "io.github.x22j.taildrop-recent"

  readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/taildrop-recent"
  readonly property string pluginDir: decodeURIComponent(String(Qt.resolvedUrl(".")).replace(/^file:\/\//, "").replace(/\/$/, ""))

  property var recent: []
  property double seenAt: 0
  property string folder: Quickshell.env("HOME") + "/Downloads"
  // "" when watching works, otherwise a key under status.* in i18n.
  property string problem: ""
  property bool receiverActive: true

  readonly property int unseen: Model.countUnseen(recent, seenAt)
  readonly property int maxItems: Math.max(1, Math.min(30, Math.round(Number(setting("maxItems", 8)) || 8)))
  readonly property bool showWhenEmpty: setting("showWhenEmpty", true) !== false
  readonly property var shown: recent.slice(0, maxItems)

  // Entries newer than this are marked as new while the card is open. It is
  // taken before opening marks everything seen, so the marks survive that.
  property double openedSeenAt: 0
  property bool popupOpen: false

  // Secondary text: the popup's own text color, dimmed. The theme's muted
  // color can be too dark to read on some popup backgrounds.
  readonly property real secondaryOpacity: 0.6

  function close() { popupOpen = false }

  function toggle() {
    if (!popupOpen) {
      openedSeenAt = seenAt
      if (!pruneProcess.running) pruneProcess.running = true
      if (!receiverCheck.running) receiverCheck.running = true
      markSeen()
    }
    popupOpen = !popupOpen
  }

  function markSeen() {
    if (unseen === 0) return
    var now = Date.now()
    seenAt = now
    seenFile.setText(JSON.stringify({ seenAt: now }) + "\n")
  }

  // bin/open checks the path still holds the file that was received before
  // opening it, and drops the entry from the list if it doesn't.
  function openFile(entry) {
    Quickshell.execDetached(["bash", pluginDir + "/bin/open", stateDir + "/history.jsonl", entry.dev, entry.ino, entry.path])
  }
  function showInFolder(path) { Quickshell.execDetached(["xdg-open", Model.dirname(path)]) }
  function openFolder() { Quickshell.execDetached(["xdg-open", folder]) }

  function clearList() {
    recent = []
    if (!clearProcess.running) clearProcess.running = true
  }

  // "Today, 14:03" for today, the short date and time otherwise, in the
  // language Omarchy is set to.
  function whenText(time) {
    var date = new Date(time)
    var locale = Qt.locale(Commons.I18n.formatLocale)
    if (date.toDateString() === new Date().toDateString())
      return strings.t("time.today").arg(date.toLocaleTimeString(locale, Locale.ShortFormat))
    return date.toLocaleString(locale, Locale.ShortFormat)
  }

  // A home-relative path reads better in the status line.
  function displayFolder(path) {
    var home = Quickshell.env("HOME")
    return home && path.indexOf(home + "/") === 0 ? "~" + path.slice(home.length) : path
  }

  readonly property string statusText: {
    if (problem !== "") return strings.t("status." + problem)
    if (!receiverActive) return strings.t("status.receiverOff")
    return strings.t("status.savedTo").arg(displayFolder(folder))
  }

  visible: showWhenEmpty || unseen > 0 || popupOpen
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // `omarchy-shell io.github.x22j.taildrop-recent toggle` opens or closes the
  // list, for a keybinding.
  ShellIpc {
    target: "io.github.x22j.taildrop-recent"

    function toggle(): void {
      root.toggle()
    }
  }

  FileView {
    id: historyFile
    path: root.stateDir + "/history.jsonl"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.recent = Model.parseHistory(text())
    onLoadFailed: root.recent = []
  }

  FileView {
    id: seenFile
    path: root.stateDir + "/seen.json"
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.seenAt = Model.parseSeen(text())
  }

  FileView {
    id: statusFile
    path: root.stateDir + "/status.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      var status = Model.parseStatus(text())
      if (status.folder !== "") root.folder = status.folder
      root.problem = status.problem
    }
  }

  // The files can appear after this widget does: bin/watch makes them when
  // it first starts. Until they exist there is nothing to watch, so look
  // again now and then.
  Timer {
    interval: 5000
    repeat: true
    running: true
    onTriggered: {
      historyFile.reload()
      statusFile.reload()
    }
  }

  Process {
    id: pruneProcess
    command: ["bash", root.pluginDir + "/bin/prune", root.stateDir + "/history.jsonl"]
    onExited: historyFile.reload()
  }

  Process {
    id: clearProcess
    command: ["bash", root.pluginDir + "/bin/prune", root.stateDir + "/history.jsonl", "--clear"]
    onExited: historyFile.reload()
  }

  Process {
    id: receiverCheck
    command: ["systemctl", "--user", "is-active", "--quiet", "omarchy-tailscale-receive"]
    onExited: function(exitCode) { root.receiverActive = exitCode === 0 }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u{F0120}"
    labelText: root.unseen > 0 && !root.vertical ? Commons.I18n.formatNumber(root.unseen) : ""
    active: root.unseen > 0
    tooltipText: root.unseen > 0
      ? strings.tn("tooltip.new", root.unseen).arg(Commons.I18n.formatNumber(root.unseen))
      : strings.t("tooltip.idle")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) root.openFolder()
      else root.toggle()
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(320))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(4)

      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: strings.t("title")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }

      Text {
        width: parent.width
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        text: root.statusText
        color: root.problem !== "" || !root.receiverActive ? Commons.Color.urgent : Commons.Color.popups.text
        opacity: root.problem !== "" || !root.receiverActive ? 1 : root.secondaryOpacity
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }

      Item { width: 1; height: Style.space(4) }

      Text {
        width: parent.width
        visible: root.shown.length === 0
        textFormat: Text.PlainText
        text: strings.t("empty")
        color: Commons.Color.popups.text
        opacity: root.secondaryOpacity
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        topPadding: Style.space(4)
        bottomPadding: Style.space(4)
      }

      Repeater {
        model: root.shown

        delegate: Rectangle {
          id: row
          required property var modelData
          readonly property bool isNew: modelData.time > root.openedSeenAt

          width: column.width
          height: nameText.implicitHeight + whenLabel.implicitHeight + Style.space(10)
          radius: Style.cornerRadius
          color: rowMouse.containsMouse ? Style.hoverFill : "transparent"

          Text {
            id: nameText
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Style.spacing.controlPaddingX
            anchors.rightMargin: Style.spacing.controlPaddingX
            anchors.topMargin: Style.space(4)
            textFormat: Text.PlainText
            elide: Text.ElideMiddle
            text: row.modelData.name
            color: row.isNew ? Commons.Color.accent : Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }

          Text {
            id: whenLabel
            anchors.left: nameText.left
            anchors.right: nameText.right
            anchors.top: nameText.bottom
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: row.isNew
              ? strings.t("time.new").arg(root.whenText(row.modelData.time))
              : root.whenText(row.modelData.time)
            color: Commons.Color.popups.text
            opacity: root.secondaryOpacity
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }

          MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
              if (mouse.button === Qt.RightButton) root.showInFolder(row.modelData.path)
              else root.openFile(row.modelData)
              root.close()
            }
          }
        }
      }

      Text {
        width: parent.width
        visible: root.shown.length > 0
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        text: strings.t("hint")
        color: Commons.Color.popups.text
        opacity: root.secondaryOpacity
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        topPadding: Style.space(2)
        leftPadding: Style.spacing.controlPaddingX
        rightPadding: Style.spacing.controlPaddingX
      }

      Rectangle {
        width: parent.width
        height: Style.spacing.hairline
        color: Commons.Color.popups.border
        opacity: 0.3
      }

      PopupMenuRow {
        text: strings.t("action.openFolder")
        onTriggered: {
          root.openFolder()
          root.close()
        }
      }

      PopupMenuRow {
        visible: root.recent.length > 0
        text: strings.t("action.clear")
        onTriggered: root.clearList()
      }
    }
  }
}
