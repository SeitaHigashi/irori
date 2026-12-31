import QtQuick
import qs
import qs.bar
import qs.services
import "../automation/fields.js" as Fields

// One row of an Automation trigger/action form: label at left, control at right, hint or validation
// error under it. Used by AutomationFields.qml; writes through valueChanged(key, value).
Item {
  id: root
  required property var field
  required property var config
  property Item focusSink: null
  signal valueChanged(string key, var value)
  signal chooseRequested(var field)

  readonly property var currentValue: config && Object.prototype.hasOwnProperty.call(config, field.key) ? config[field.key] : field.def
  readonly property string error: Fields.validateValue(field, currentValue)
  readonly property bool liveChoice: root.field.type === "choice" && !!root.field.source
  readonly property string choiceLabel: {
    if (root.liveChoice) return Automation.fieldLabel(root.field, root.currentValue);
    const o = (root.field.options ?? []).find(o => o.value === root.currentValue);
    return o ? o.label : "Choose";
  }
  readonly property int labelW: 140
  width: parent?.width ?? 0
  height: 46

  Label {
    x: 0
    y: 6
    width: root.labelW - 12
    elide: Text.ElideRight
    text: root.field.label
    font.pixelSize: Theme.textMd
    font.weight: Font.Medium
  }
  Label {
    visible: root.error !== "" || root.field.hint !== ""
    x: root.labelW
    y: 31
    width: parent.width - x
    elide: Text.ElideRight
    text: root.error !== "" ? root.error : root.field.hint
    font.pixelSize: Theme.textSm
    color: root.error !== "" ? Theme.danger : Theme.fgDim
  }

  // text / time
  Field {
    id: input
    visible: root.field.type === "text" || root.field.type === "time"
    x: root.labelW
    y: 0
    width: root.field.type === "time" ? 96 : parent.width - x
    height: 32
    inset: 10
    mono: root.field.type === "time" || root.field.mono === true
    placeholder: root.field.placeholder ?? ""
    error: root.error !== ""
    text: root.textValue()
    function commit() {
      if (text !== root.textValue()) root.valueChanged(root.field.key, text);
      text = Qt.binding(() => root.textValue());
    }
    onAccepted: commit()
    onEditingFinished: if (text !== root.textValue()) commit()
    onEscapePressed: {
      text = Qt.binding(() => root.textValue());
      if (root.focusSink) root.focusSink.forceActiveFocus();
    }
  }
  function textValue() { return String(root.currentValue ?? ""); }

  // number: − value +
  Row {
    visible: root.field.type === "number"
    x: root.labelW
    y: 2
    spacing: 4
    PillButton { text: "−"; pad: 16; height: 26; onClicked: root.step(-1) }
    Label {
      width: 66
      height: 26
      horizontalAlignment: Text.AlignHCenter
      verticalAlignment: Text.AlignVCenter
      text: root.numText()
      font.family: Theme.mono
      font.pixelSize: Theme.textMd
    }
    PillButton { text: "+"; pad: 16; height: 26; onClicked: root.step(1) }
  }
  function numText() {
    const v = Number(root.currentValue);
    if (!isFinite(v)) return "";
    if (!root.field.unit) return String(v);
    return root.field.unit === "%" ? v + "%" : v + " " + root.field.unit;
  }
  function step(dir) {
    const f = root.field;
    const cur = Number(root.currentValue);
    const next = (isFinite(cur) ? cur : 0) + dir * (f.step || 1);
    const lo = f.min !== undefined ? f.min : -Infinity;
    const hi = f.max !== undefined ? f.max : Infinity;
    root.valueChanged(f.key, Number(Math.min(hi, Math.max(lo, next)).toFixed(4)));
  }

  // switch
  Switch {
    visible: root.field.type === "switch"
    anchors { right: parent.right; top: parent.top; topMargin: 0 }
    on: root.currentValue === true
    onToggled: root.valueChanged(root.field.key, !on)
  }

  // choice: small static lists are a Segmented control; longer lists and live sources (monitors)
  // open the picker in AutomationPage.
  Segmented {
    visible: root.field.type === "choice" && !root.liveChoice && (root.field.options?.length ?? 0) <= 5
    x: root.labelW
    y: 0
    width: parent.width - x
    options: (root.field.options ?? []).map(o => o.label)
    value: (root.field.options ?? []).find(o => o.value === root.currentValue)?.label ?? ""
    onPicked: name => {
      const o = (root.field.options ?? []).find(o => o.label === name);
      if (o) root.valueChanged(root.field.key, o.value);
    }
  }
  PillButton {
    visible: root.field.type === "choice" && (root.liveChoice || (root.field.options?.length ?? 0) > 5)
    x: root.labelW
    y: 0
    text: root.choiceLabel + "  ›"
    onClicked: root.chooseRequested(root.field)
  }
}
