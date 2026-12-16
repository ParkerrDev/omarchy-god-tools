import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Reply.js" as Reply

BarWidget {
  id: root
  moduleName: "io.github.parkerrdev.godtools"
  implicitWidth: root.vertical ? root.barSize : button.implicitWidth
  implicitHeight: root.vertical ? button.implicitHeight : root.barSize

  readonly property string engine: decodeURIComponent(String(Qt.resolvedUrl("Engine/")).replace(/^file:\/\//, ""))
  readonly property var tools: ["word", "passage", "song", "doodle", "desktop", "web", "power"]
  readonly property var hints: ["F7", "Shift+F7", "F6", "Shift+F6", "T", "F8", "S"]
  readonly property var icons: ["󰬴", "󰗚", "󰎇", "󰽉", "󰍹", "󰖟", "󰐥"]
  // running, stopped, starting or stopping, as systemd reports it.
  property string machine: ""
  property bool opened: false
  property int cursor: 0
  property string pending: ""
  property string result: ""
  property bool failed: false
  property bool copied: false

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function open() {
    if (!opened) reset()
    opened = true
    if (!power.running) probe.running = true
  }
  function close() {
    opened = false
    pending = ""
    timeout.stop()
    worker.running = false
  }
  function reset() {
    copied = false
    failed = false
    result = ""
  }
  function copyResult() {
    if (!result) return
    Quickshell.clipboardText = result
    copied = true
  }
  function move(step) {
    const count = tools.length
    cursor = (cursor + step + count) % count
  }
  function run(index) {
    if (index < 0 || index >= tools.length || (index < 2 && pending)) return
    cursor = index
    const tool = tools[index]
    if (tool === "power") {
      setPower(machine !== "running")
      return
    }
    if (index >= 2) {
      close()
      if (tool === "web")
        Quickshell.execDetached(["omarchy-launch-or-focus-webapp", "^TempleOS in your browser", "https://templeosweb.netlify.app/"])
      else
        Quickshell.execDetached(["node", engine + "Open.mjs", tool])
      return
    }
    open()
    // Leave the last answer in place while TempleOS prepares the next one.
    failed = false
    pending = tool
    timeout.restart()
    if (worker.running) worker.write(tool + "\n")
    else worker.running = true
  }
  function finish(line) {
    if (!pending) return
    timeout.stop()
    copied = false
    result = Reply.read(line, pending)
    pending = ""
    failed = !result
    if (result) machine = "running"
    if (failed) worker.running = false
  }
  // Stopping saves the whole machine, its disk included, before it exits.
  function setPower(on) {
    if (power.running) return
    machine = on ? "starting" : "stopping"
    power.command = ["node", engine + "Ask.mjs", on ? "--start" : "--stop"]
    power.running = true
  }
  // IPC is registered once. Let Omarchy choose which monitor opens the panel.
  function focused(summon = false) {
    if (summon && bar && bar.shell) bar.shell.summon(moduleName, "")
    const widgets = bar && bar.moduleWidgets ? bar.moduleWidgets(moduleName) : []
    return widgets.find(widget => widget && widget.opened) || root
  }

  // Only the open panel needs a guest. Successive requests reuse it.
  Timer { id: timeout; interval: 20000; onTriggered: root.finish("") }
  Process {
    id: worker
    command: ["node", root.engine + "Ask.mjs"]
    stdinEnabled: true
    onStarted: if (root.pending) write(root.pending + "\n")
    stdout: SplitParser { onRead: line => root.finish(line) }
    onExited: root.finish("")
  }

  Process {
    id: power
    onExited: function(code) { if (code !== 0) root.failed = true; probe.running = true }
  }
  Process {
    id: probe
    command: ["node", root.engine + "Ask.mjs", "--status"]
    stdout: SplitParser {
      onRead: line => {
        if (!power.running) root.machine = ["shown", "idle"].includes(line.trim()) ? "running" : "stopped"
      }
    }
    onExited: function(code) { if (code !== 0 && !power.running) root.machine = "stopped" }
  }

  ShellIpc {
    target: root.moduleName
    function status(): string { return root.focused().opened ? "open" : "closed" }
    function word(): void { root.focused(true).run(0) }
    function passage(): void { root.focused(true).run(1) }
    function song(): void { root.focused().run(2) }
    function doodle(): void { root.focused().run(3) }
    function desktop(): void { root.focused().run(4) }
    function web(): void { root.focused().run(5) }
    function start(): void { root.focused().setPower(true) }
    function stop(): void { root.focused().setPower(false) }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰥓"
    tooltipText: strings.t("tooltip")
    onPressed: b => {
      if (b === Qt.RightButton) root.run(0)
      else if (root.opened) root.close()
      else root.open()
    }
  }

  component Label: Text {
    textFormat: Text.PlainText
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    color: Commons.Color.popups.text
  }

  KeyboardPanel {
    id: panel
    owner: root
    bar: root.bar
    anchorItem: root
    open: root.opened
    onVisibleChanged: if (!visible && !root.opened) root.reset()
    focusTarget: input
    contentWidth: fittedContentWidth(Style.space(320))
    contentHeight: fittedContentHeight(column.implicitHeight)

    FocusScope {
      id: input
      anchors.fill: parent
      focus: true
      Keys.onPressed: event => {
        const k = event.key
        const mods = event.modifiers & (Qt.MetaModifier | Qt.ControlModifier | Qt.AltModifier | Qt.ShiftModifier)
        const shift = mods === Qt.ShiftModifier
        const copy = mods === Qt.ControlModifier && k === Qt.Key_C
        const shifted = shift && [Qt.Key_F6, Qt.Key_F7, Qt.Key_Tab, Qt.Key_Backtab].includes(k)
        if (mods && !copy && !shifted) {
          event.accepted = false
          return
        }
        event.accepted = true
        if (k === Qt.Key_Escape) root.close()
        else if (k === Qt.Key_Down || k === Qt.Key_J) root.move(1)
        else if (k === Qt.Key_Up || k === Qt.Key_K) root.move(-1)
        else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) root.move(shift ? -1 : 1)
        else if (event.isAutoRepeat) return
        else if (k === Qt.Key_F7) root.run(shift ? 1 : 0)
        else if (k === Qt.Key_F6) root.run(shift ? 3 : 2)
        else if (k === Qt.Key_T) root.run(4)
        else if (k === Qt.Key_F8) root.run(5)
        else if (k === Qt.Key_S) root.run(6)
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) root.run(root.cursor)
        else if (copy) root.copyResult()
        else if (k === Qt.Key_Delete) root.reset()
        else event.accepted = false
      }

      Flickable {
        id: scroll
        anchors.fill: parent
        contentHeight: column.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        interactive: contentHeight > height
        Column {
          id: column
          width: scroll.width
          spacing: Style.space(4)
          Item {
            width: parent.width
            height: Style.spacing.popupRowHeight
            Label {
              anchors.left: parent.left
              anchors.leftMargin: Style.spacing.controlPaddingX
              anchors.verticalCenter: parent.verticalCenter
              text: strings.t("title")
              font.bold: true
              font.pixelSize: Style.font.title
            }
            Label {
              anchors.right: parent.right
              anchors.rightMargin: Style.spacing.controlPaddingX
              anchors.verticalCenter: parent.verticalCenter
              text: root.pending && root.result ? strings.t("working") :
                root.machine ? strings.t(root.machine) : "HEMU"
              font.pixelSize: Style.font.bodySmall
              opacity: 0.7
            }
          }

          Repeater {
            model: root.tools
            delegate: Button {
              required property int index
              required property string modelData
              width: column.width
              height: Style.spacing.popupRowHeight + Style.space(6)
              hasCursor: root.cursor === index
              foreground: Commons.Color.popups.text
              iconText: root.icons[index]
              text: modelData !== "power" ? strings.t(modelData) :
                root.machine === "running" ? strings.t("stop") : strings.t("start")
              enabled: modelData !== "power" || !["starting", "stopping"].includes(root.machine)
              leftAlign: true
              onClicked: root.run(index)
              onHovered: on => { if (on) root.cursor = index }
              Label {
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                anchors.rightMargin: Style.spacing.controlPaddingX
                font.pixelSize: Style.font.bodySmall
                text: root.hints[index]
                opacity: 0.75
              }
            }
          }
          Rectangle {
            visible: !!root.pending || !!root.result || root.failed
            width: parent.width
            height: 1
            color: Commons.Color.popups.text
            opacity: 0.2
          }
          Label {
            visible: !!root.pending || !!root.result || root.failed
            width: parent.width
            padding: Style.spacing.controlPaddingX
            wrapMode: Text.Wrap
            font.pixelSize: root.result && !root.result.includes("\n") ? Style.font.title : Style.font.body
            text: root.pending && !root.result ? strings.t("working") : root.failed ? strings.t("failed") : root.result
          }
          Row {
            visible: !!root.result
            spacing: Style.space(8)
            Button {
              iconText: root.copied ? "󰄬" : "󰆏"
              text: root.copied ? strings.t("copied") : strings.t("copy")
              onClicked: root.copyResult()
            }
            Button { text: strings.t("clear"); onClicked: root.reset() }
          }
        }
      }
    }
  }
}
