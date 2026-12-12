import QtQuick
import Quickshell
import Quickshell.Io

// Run outside omarchy-shell. TempleOS itself keeps running in the background
// service: closing the window only stops showing it, and the machine saves.
ShellRoot {
  id: root
  readonly property string tool: Quickshell.env("GOD_TOOL") || "desktop"
    property bool failed: false

  Process {
    id: guest
    command: ["node", Quickshell.shellDir + "/Screen.mjs", root.tool]
    running: true
    stdinEnabled: true
    stdout: SplitParser {
      onRead: line => {
        if (line.length < 520000 && line.startsWith("iVBORw0KGgo"))
          display.submit(line)
      }
    }
    onExited: root.failed = true
  }

  Window {
    id: win
    visible: true
    title: "TempleOS | HEMU"
    width: 960
    height: 720
    minimumWidth: 320
    minimumHeight: 240
    color: "black"
    onClosing: Qt.quit()
    onActiveChanged: if (!active && guest.running) guest.write("release\n")

    Image {
      id: display
      anchors.centerIn: parent
      width: Math.min(parent.width, parent.height * 4 / 3)
      height: width * 3 / 4
      smooth: false
      cache: false
      asynchronous: true
      retainWhileLoading: true
      // Keep the previous texture and the mouse grab until its replacement is ready.
      property bool hasFrame: false
      property string pendingFrame: ""
      function submit(frame) {
        if (status === Image.Loading) {
          pendingFrame = frame
          return
        }
        pendingFrame = ""
        source = "data:image/png;base64," + frame
      }
      onStatusChanged: {
        if (status === Image.Ready) hasFrame = true
        if (status !== Image.Loading && pendingFrame) Qt.callLater(showPending)
      }
      function showPending() {
        if (pendingFrame && status !== Image.Loading) submit(pendingFrame)
      }
      focus: true
      function key(event, down) {
        event.accepted = true
        if (event.isAutoRepeat || !guest.running) return
        const k = event.key
        if ((k === Qt.Key_Q && (event.modifiers & Qt.ControlModifier)) ||
            (k === Qt.Key_F4 && (event.modifiers & Qt.AltModifier))) {
          Qt.quit()
          return
        }
        const names = {
          [Qt.Key_Escape]: "Escape", [Qt.Key_Space]: "Space", [Qt.Key_Tab]: "Tab",
          [Qt.Key_Backtab]: "Tab", [Qt.Key_Enter]: "Enter", [Qt.Key_Return]: "Enter",
          [Qt.Key_Up]: "ArrowUp", [Qt.Key_Down]: "ArrowDown", [Qt.Key_Left]: "ArrowLeft",
          [Qt.Key_Right]: "ArrowRight", [Qt.Key_Shift]: "ShiftLeft",
          [Qt.Key_Alt]: "AltLeft", [Qt.Key_Control]: "ControlLeft",
          [Qt.Key_Delete]: "Delete", [Qt.Key_Backspace]: "Backspace",
          [Qt.Key_Home]: "Home", [Qt.Key_End]: "End", [Qt.Key_Insert]: "Insert",
          [Qt.Key_PageDown]: "PageDown", [Qt.Key_PageUp]: "PageUp"
        }
        let name = names[k] || String(event.nativeScanCode - 8)
        if (k >= Qt.Key_A && k <= Qt.Key_Z) name = "Key" + String.fromCharCode(k)
        if (k >= Qt.Key_0 && k <= Qt.Key_9) name = "Digit" + String.fromCharCode(k)
        if (k >= Qt.Key_F1 && k <= Qt.Key_F12) name = "F" + (k - Qt.Key_F1 + 1)
        guest.write(name + " " + Number(down) + "\n")
      }
      Keys.onPressed: event => key(event, true)
      Keys.onReleased: event => key(event, false)

      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        enabled: display.hasFrame && guest.running
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.BlankCursor
        function send(mouse) {
          const x = Math.min(639, Math.max(0, Math.floor(mouse.x * 640 / width)))
          const y = Math.min(479, Math.max(0, Math.floor(mouse.y * 480 / height)))
          guest.write("mouse " + x + " " + y + " " + (mouse.buttons & 3) + "\n")
        }
        onPositionChanged: mouse => send(mouse)
        onPressed: mouse => send(mouse)
        onReleased: mouse => send(mouse)
      }
    }
    Text {
      visible: root.failed || !display.hasFrame
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: root.failed ? "TempleOS stopped. Start it again from God Tools." : "Starting TempleOS..."
      font.family: "monospace"
      font.pixelSize: 20
      color: "white"
    }
  }
}
