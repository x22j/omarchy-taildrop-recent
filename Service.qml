import QtQuick
import Quickshell
import Quickshell.Io

// Runs bin/watch for as long as the plugin is enabled.
//
// Receiving is left to Omarchy's own receiver (omarchy-tailscale-receive),
// which saves each file and announces it. bin/watch only notices which files
// that receiver delivered, and records them in the plugin's state folder,
// where the bar widget reads them. One service runs per session; the widget
// exists once per monitor, and the shared files keep every copy in step.
Item {
  id: service

  // Injected by omarchy-shell.
  property var shell: null
  property var manifest: null

  readonly property string pluginDir: decodeURIComponent(String(Qt.resolvedUrl(".")).replace(/^file:\/\//, "").replace(/\/$/, ""))
  readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/taildrop-recent"

  Process {
    id: watcher
    command: ["bash", service.pluginDir + "/bin/watch", service.stateDir]
    onExited: function(exitCode) {
      // A missing dependency won't fix itself quickly; anything else might.
      restartTimer.interval = exitCode === 3 ? 60000 : 5000
      restartTimer.restart()
    }
  }

  Timer {
    id: restartTimer
    repeat: false
    onTriggered: watcher.running = true
  }

  Component.onCompleted: watcher.running = true
}
