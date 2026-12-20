import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "reclip"

  readonly property bool hasSharedServiceHost: !!bar && !!bar.shell && typeof bar.shell.serviceFor === "function"
  readonly property var svc: hasSharedServiceHost ? bar.shell.serviceFor("reclip") : null
  property var registeredSvc: null

  readonly property string screenName: {
    var win = root.QsWindow.window
    return win && win.screen ? String(win.screen.name || "") : ""
  }

  readonly property var panelItem: panelLoader.item
  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false
  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false
  readonly property int historyCount: panelLoader.item ? panelLoader.item.historyCount : 0
  readonly property bool incognito: panelLoader.item ? panelLoader.item.incognito === true : false

  function syncServiceRegistration() {
    if (registeredSvc === svc) return
    if (registeredSvc && typeof registeredSvc.unregisterWidget === "function")
      registeredSvc.unregisterWidget(root)
    registeredSvc = svc
    if (registeredSvc && typeof registeredSvc.registerWidget === "function")
      registeredSvc.registerWidget(root)
    injectPanel()
  }

  function open(payload) {
    if (svc && typeof svc.closeOtherWidgets === "function") svc.closeOtherWidgets(root)
    if (panelLoader.item) panelLoader.item.open(payload)
  }

  function close(force) {
    if (panelLoader.item) panelLoader.item.close(force)
  }

  function toggle() {
    if (root.opened) {
      root.close(true)
    } else {
      root.open()
    }
  }

  function closeForPopoutSwitch() {
    if (panelLoader.item) panelLoader.item.closeForPopoutSwitch()
  }

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    if ("managedByService" in target) target.managedByService = !!root.svc
    if ("bar" in target) target.bar = root.bar
    if ("settings" in target) target.settings = root.settings
    if ("anchorItem" in target) target.anchorItem = button
    if ("hostWidget" in target) target.hostWidget = root
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  onSvcChanged: syncServiceRegistration()
  onBarChanged: injectPanel()
  onSettingsChanged: injectPanel()

  Component.onCompleted: syncServiceRegistration()
  Component.onDestruction: {
    if (registeredSvc && typeof registeredSvc.unregisterWidget === "function")
      registeredSvc.unregisterWidget(root)
    registeredSvc = null
  }

  Loader {
    id: panelLoader
    active: !!root.bar
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      if (root.svc && typeof root.svc.notifyWidgetReady === "function")
        root.svc.notifyWidgetReady()
      Qt.callLater(root.injectPanel)
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰅍"
    tooltipText: root.incognito ? "ReClip (Incognito: Paused)" : "ReClip Clipboard & Snippets"
    active: root.opened || root.incognito
    activeColor: root.incognito ? Commons.Color.urgent : Commons.Color.accent

    onPressed: function(b) {
      if (b === Qt.RightButton) {
        if (root.svc && typeof root.svc.toggleIncognitoAll === "function") root.svc.toggleIncognitoAll()
        else if (panelLoader.item) panelLoader.item.toggleIncognito()
      } else {
        root.toggle()
      }
    }

    Rectangle {
      visible: root.incognito
      width: Style.space(6)
      height: Style.space(6)
      radius: Style.space(3)
      color: Commons.Color.urgent
      anchors.top: parent.top
      anchors.right: parent.right
      anchors.margins: Style.space(3)
    }
  }
}
