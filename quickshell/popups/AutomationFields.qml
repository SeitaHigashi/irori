pragma ComponentBehavior: Bound
import QtQuick

// The form rows of one trigger / action definition (AutomationField.qml, one per field).
Column {
  id: root
  property var def
  property bool stateful: false
  property var config
  property Item focusSink: null
  signal fieldChanged(string key, var value)
  signal choiceRequested(var field)
  width: parent?.width ?? 0
  spacing: 0

  Repeater {
    model: root.stateful && root.def?.whileFields ? root.def.whileFields : (root.def?.fields ?? [])
    AutomationField {
      required property var modelData
      width: root.width
      field: modelData
      config: root.config
      focusSink: root.focusSink
      onValueChanged: (key, value) => root.fieldChanged(key, value)
      onChooseRequested: field => root.choiceRequested(field)
    }
  }
}
