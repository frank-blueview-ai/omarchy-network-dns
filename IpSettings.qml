import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Column {
  id: page
  required property var host
  required property var strings
  property string uuid: host.editorUuid
  property var original: null
  property var profiles: ({})
  property string method: ""
  property string message: ""
  readonly property bool manual: method === "manual"
  readonly property bool dirty: original && (method !== original.method
      || (manual && (addresses.text !== original.addresses || gateway.text !== original.gateway || dns.text !== original.dns)))
  spacing: Style.space(14)

  function readProfile(value) {
    uuid = value
    original = null
    message = ""
    reader.command = [host.helperDirectory + "network-adapter", value ? "read" : "profiles", host.editorDevice, value]
    reader.running = true
  }

  Component.onCompleted: readProfile(host.editorUuid)
  Keys.onEscapePressed: event => { if (!host.editorSaving) host.finishEditor(); event.accepted = true }

  Process {
    id: reader
    stdout: StdioCollector { id: response; waitForEnd: true }
    stderr: StdioCollector { id: errorText; waitForEnd: true }
    onExited: function(code) {
      if (code) { page.message = errorText.text.trim(); return }
      try {
        const data = JSON.parse(response.text)
        if (!page.uuid) { page.profiles = data; return }
        page.original = data
        page.method = data.method
        addresses.text = data.addresses
        gateway.text = data.gateway
        dns.text = data.dns
        Qt.callLater(function() { (page.manual ? manualButton : dhcpButton).forceActiveFocus() })
      } catch (_) { page.message = strings.t("readFailed") }
    }
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: page.host.bar.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    wrapMode: Text.Wrap
  }
  component Action: Button {
    focusable: true
    bordered: true
    foreground: page.host.bar.foreground
    enabled: !page.host.editorSaving
  }
  component Input: TextField {
    width: parent.width
    selectByMouse: true
    enabled: !page.host.editorSaving
  }

  Column {
    width: parent.width
    spacing: Style.space(4)
    Label { text: strings.t("ipTitle"); font.pixelSize: Style.font.title; font.bold: true }
    Label {
      width: parent.width
      text: [page.original ? page.original.name : "", host.adapterNames[host.editorDevice] ? strings.t(host.adapterNames[host.editorDevice]) : "", host.editorDevice].filter(Boolean).join("  ·  ")
    }
  }
  PanelSeparator {}
  Column {
    width: parent.width
    visible: !page.uuid && !reader.running
    spacing: Style.spacing.labelGap
    PanelSectionHeader { text: strings.t("savedProfiles") }
    Repeater {
      model: Object.keys(page.profiles)
      Action {
        required property string modelData
        width: parent.width
        text: String(page.profiles[modelData]).replace(/</g, "‹").replace(/>/g, "›")
        onClicked: page.readProfile(modelData)
      }
    }
    Label { visible: !Object.keys(page.profiles).length; text: strings.t("noProfiles") }
  }
  Column {
    width: parent.width
    visible: !!page.original
    spacing: Style.space(6)
    PanelSectionHeader { text: strings.t("ipMode") }
    RowLayout {
      width: parent.width
      spacing: Style.space(6)
      Action {
        id: dhcpButton
        Layout.fillWidth: true
        selected: page.method === "auto"
        text: strings.t("dhcp")
        onClicked: page.method = "auto"
      }
      Action {
        id: manualButton
        Layout.fillWidth: true
        selected: page.manual
        text: strings.t("manual")
        onClicked: page.method = "manual"
      }
    }
  }
  Column {
    width: parent.width
    visible: !!page.original && !page.manual && page.original.active && host.info.ip && host.info.iface === host.editorDevice
    spacing: Style.space(3)
    PanelSectionHeader { text: strings.t("currentAddress") }
    Label { text: host.info.ip + "/" + host.info.prefix; font.pixelSize: Style.font.subtitle }
    Label { visible: !!host.info.gateway; text: strings.t("viaGateway").arg(host.info.gateway || "") }
  }
  Column {
    width: parent.width
    visible: page.manual
    spacing: Style.space(8)
    Column {
      width: parent.width
      Label { text: strings.t("addressPrefix") }
      Input { id: addresses; placeholderText: "192.168.1.20/24"; Accessible.name: strings.t("addressPrefix") }
    }
    Column {
      width: parent.width
      Label { text: strings.t("gatewayOptional") }
      Input { id: gateway; placeholderText: "192.168.1.1"; Accessible.name: strings.t("gatewayOptional") }
    }
    Column {
      width: parent.width
      Label { text: strings.t("dnsOptional") }
      Input { id: dns; placeholderText: "1.1.1.1, 9.9.9.9"; Accessible.name: strings.t("dnsOptional") }
    }
  }
  Label {
    width: parent.width
    text: host.editorError || page.message
    visible: text.length > 0
    color: host.bar.urgent
  }
  Label { visible: reader.running; text: strings.t("reading") }
  PanelSeparator {}
  RowLayout {
    width: parent.width
    Action { text: strings.t("back"); onClicked: host.finishEditor() }
    Item { Layout.fillWidth: true }
    Action {
      text: strings.t("advanced")
      bordered: false
      onClicked: host.advancedEditor(page.uuid)
    }
    Action {
      text: strings.t(host.editorSaving ? "saving" : "apply")
      selected: enabled
      enabled: page.dirty && !host.editorSaving && (!page.manual || addresses.text.trim() !== "")
      opacity: enabled ? 1 : 0.5
      onClicked: host.saveEditor(page.uuid, {original: page.original, method: page.method,
          addresses: addresses.text, gateway: gateway.text, dns: dns.text})
    }
  }
}
