import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "local.fastshot"

  readonly property string scriptPath: decodeURIComponent(
    Qt.resolvedUrl("fastshot.py").toString().replace(/^file:\/\//, "")
  )

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  Process {
    id: capture
    command: ["/usr/bin/python3", root.scriptPath,
              "--host=" + String(root.setting("host", "steamdeck.local")).trim()]
    stderr: StdioCollector { id: captureErrors }
    onExited: function(exitCode, exitStatus) {
      if (exitCode === 0 && exitStatus === 0)
        return

      console.warn("FastShot:", captureErrors.text.trim())
      Quickshell.execDetached([
        "omarchy", "notification", "send", "--app-name", "FastShot",
        "-u", "normal", strings.t("captureFailed"), strings.t("checkConnection")
      ])
    }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: capture.running ? "󰔟" : "󰄀"
    tooltipText: capture.running ? strings.t("capturing") : strings.t("capture")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton && !capture.running)
        capture.running = true
    }
  }
}
