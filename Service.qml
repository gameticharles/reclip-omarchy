import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons

// ReClip shared service: one ShellIpc target and one pair of wl-paste watchers
// across all monitors.
//
// Each monitor's bar creates its own BarWidget.qml + Panel.qml. Keeping
// wl-paste --watch and IpcHandler inside BarWidget/Panel spawned duplicate
// watchers per screen that killed each other on startup, fought over
// clipboard-history.json, and opened keyboard-summoned panels on the wrong
// monitor. This service centralizes both and routes IPC to the focused screen.
Item {
  id: root

  // Injected by omarchy-shell when loaded as a service plugin.
  property var shell: null

  readonly property string home: Quickshell.env("HOME")
  readonly property string stateDir: home + "/.local/state/reclip"
  readonly property string pluginDir: home + "/.config/omarchy/plugins/reclip"
  readonly property string captureScript: pluginDir + "/capture.sh"
  readonly property string syncKeybindingsScript: pluginDir + "/sync-keybindings.sh"

  property var widgets: []
  property var pendingLines: []

  function registerWidget(widget) {
    if (!widget || widgets.indexOf(widget) !== -1) return
    widgets = widgets.concat([widget])
    flushPendingLines()
  }

  function unregisterWidget(widget) {
    var next = widgets.filter(function(w) { return w && w !== widget })
    if (next.length !== widgets.length) widgets = next
  }

  function notifyWidgetReady() {
    flushPendingLines()
  }

  function focusedScreenName() {
    var mon = Hyprland.focusedMonitor
    return mon ? String(mon.name || "") : ""
  }

  function focusedWidget() {
    var focused = focusedScreenName()
    var fallback = null
    for (var i = 0; i < widgets.length; i++) {
      var w = widgets[i]
      if (!w) continue
      if (!fallback) fallback = w
      if (focused && w.screenName === focused) return w
    }
    for (var j = 0; j < widgets.length; j++) {
      if (widgets[j] && widgets[j].opened) return widgets[j]
    }
    return fallback
  }

  function primaryPanel() {
    for (var i = 0; i < widgets.length; i++) {
      var w = widgets[i]
      if (w && w.panelItem && typeof w.panelItem.addClipboardJson === "function")
        return w.panelItem
    }
    return null
  }

  function closeOtherWidgets(exceptWidget) {
    for (var i = 0; i < widgets.length; i++) {
      var w = widgets[i]
      if (w && w !== exceptWidget && w.opened) w.close(true)
    }
  }

  function openOnFocused(payload) {
    var target = focusedWidget()
    if (!target) return
    closeOtherWidgets(target)
    target.open(payload)
  }

  function closeAll() {
    for (var i = 0; i < widgets.length; i++) {
      var w = widgets[i]
      if (w && w.opened) w.close(true)
    }
  }

  function toggleOnFocused() {
    var target = focusedWidget()
    if (!target) return
    if (target.opened) {
      target.close(true)
      return
    }
    closeOtherWidgets(target)
    target.open()
  }

  function toggleIncognitoAll() {
    var primary = primaryPanel()
    if (!primary || typeof primary.toggleIncognito !== "function") return
    primary.toggleIncognito()
    var nextState = primary.incognito
    for (var i = 0; i < widgets.length; i++) {
      var w = widgets[i]
      if (w && w.panelItem && w.panelItem !== primary) {
        w.panelItem.incognito = nextState
      }
    }
  }

  function deliverCapture(line) {
    var raw = String(line || "").trim()
    if (!raw) return
    var panel = primaryPanel()
    if (panel) {
      panel.addClipboardJson(raw)
      return
    }
    var queued = pendingLines.slice(-19)
    queued.push(raw)
    pendingLines = queued
  }

  function flushPendingLines() {
    if (!pendingLines.length) return
    var panel = primaryPanel()
    if (!panel) return
    var queued = pendingLines.slice()
    pendingLines = []
    for (var i = 0; i < queued.length; i++) {
      panel.addClipboardJson(queued[i])
    }
  }

  Process {
    id: initProc
    command: ["mkdir", "-p", root.stateDir]
    onExited: {
      wlInit.running = true
      currentProc.running = true
      syncKeybindingsProc.running = true
    }
  }

  Process {
    id: syncKeybindingsProc
    command: ["bash", root.syncKeybindingsScript]
  }

  Process {
    id: wlInit
    command: ["pkill", "-f", "wl-paste .*--watch .*/reclip/capture\\.sh"]
    onExited: {
      textWatch.running = true
      imageWatch.running = true
    }
  }

  Process {
    id: currentProc
    command: [root.captureScript]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.deliverCapture(text)
    }
  }

  Process {
    id: textWatch
    command: ["setpriv", "--pdeathsig", "TERM", "wl-paste", "--type", "text", "--watch", root.captureScript, "text"]
    stdout: SplitParser {
      onRead: function(data) { root.deliverCapture(data) }
    }
  }

  Process {
    id: imageWatch
    command: ["setpriv", "--pdeathsig", "TERM", "wl-paste", "--type", "image/png", "--watch", root.captureScript, "image/png"]
    stdout: SplitParser {
      onRead: function(data) { root.deliverCapture(data) }
    }
  }

  Component.onCompleted: initProc.running = true

  ShellIpc {
    target: "reclip"

    function open(payloadJson: string): void {
      var p = {}
      try { if (payloadJson) p = JSON.parse(payloadJson) } catch (e) {}
      root.openOnFocused(p)
    }
    function close(): void { root.closeAll() }
    function show(payloadJson: string): void { open(payloadJson) }
    function hide(): void { root.closeAll() }
    function toggle(): void { root.toggleOnFocused() }
    function colorStudio(subTabStr: string): void {
      var sTab = 0
      if (subTabStr) {
        var n = parseInt(subTabStr)
        if (!isNaN(n)) sTab = n
      }
      root.openOnFocused({ tab: 3, subTab: sTab })
    }
    function qr(tabStr: string, subTabStr: string): void {
      var t = 0
      if (tabStr) {
        var n = parseInt(tabStr)
        if (!isNaN(n)) t = n
      }
      var s = 0
      if (subTabStr) {
        var sn = parseInt(subTabStr)
        if (!isNaN(sn)) s = sn
      }
      root.openOnFocused({ qrOpen: true, qrTab: t, logoSubTab: s })
    }
    function qrCode(tabStr: string, subTabStr: string): void { qr(tabStr, subTabStr) }
    function fileShare(path: string): void {
      root.openOnFocused({ qrOpen: true, fileShareOpen: true, filePath: path || "" })
    }
    function image(path: string): void {
      root.openOnFocused({ annotatePath: path || "" })
    }
    function editImage(path: string): void { image(path) }
    function incognito(): void { root.toggleIncognitoAll() }
    function settings(sectionStr: string): void {
      var s = 0
      if (sectionStr !== undefined && sectionStr !== "") {
        var n = parseInt(sectionStr)
        if (!isNaN(n)) s = n
      }
      root.openOnFocused({ settingsOpen: true, settingsSection: s })
    }
  }
}
