pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.bar
import qs.services
import qs.popups

// Settings > Automations: the list, the editor (When / Then) and the trigger / action / option picker.
// All edits are written to Config.s.automations through services/Automation.qml at once (no Save button).
Column {
  id: root
  property Item focusSink: null   // Settings' key handler, so Esc in a field can hand focus back
  signal scrollTopRequested()

  spacing: 8

  property string view: "list"   // list / edit / pick
  property string automationId: ""
  property string pickFor: ""    // trigger / action / addAction / option
  property bool pickOnTrigger: true
  property int pickAction: -1
  property string pickFieldKey: ""
  property string pickQuery: ""
  property string pickBack: "edit"

  readonly property var automations: Automation.automations
  readonly property var current: Automation.find(automationId)
  readonly property var currentTrigger: current ? Automation.triggerDef(current.trigger?.key) : null
  readonly property var currentActions: Automation.actionsOf(current)
  readonly property var lastRun: current ? (Automation.lastRuns[current.id] ?? null) : null
  readonly property bool busy: lastRun?.running === true

  onCurrentChanged: if (!current && (view === "edit" || view === "pick")) { view = "list"; pickFor = ""; }
  onViewChanged: root.scrollTopRequested()

  // ---- editor navigation ----
  function openList() {
    view = "list";
    automationId = "";
    pickFor = "";
  }
  function openEditor(id) {
    automationId = id;
    view = "edit";
  }
  function newAutomation() {
    automationId = Automation.add();
    view = "edit";
    openPick("trigger");
  }
  function openPick(what) {
    pickFor = what;
    pickQuery = "";
    pickAction = -1;
    pickFieldKey = "";
    pickOnTrigger = what === "trigger";
    pickBack = "edit";
    if (pickSearch) pickSearch.text = "";
    view = "pick";
  }
  function openTriggerPicker() { openPick("trigger"); }
  function openActionPicker(index) { openPick("action"); pickAction = index; }
  function openAddAction() { openPick("addAction"); }
  function openOptionPicker(field, onTrigger, index) {
    openPick("option");
    pickOnTrigger = onTrigger;
    pickAction = index;
    pickFieldKey = field.key;
  }
  function closePicker() {
    view = pickBack || "edit";
    if (view === "edit" && !root.current) view = "list";
    pickFor = "";
    pickQuery = "";
    if (pickSearch) pickSearch.text = "";
  }
  function finishPick() {
    pickFor = "";
    pickQuery = "";
    pickAction = -1;
    pickFieldKey = "";
    pickOnTrigger = false;
    if (pickSearch) pickSearch.text = "";
    view = root.current ? "edit" : "list";
  }
  function pickDef(def) {
    if (!root.current) return;
    if (pickFor === "trigger") Automation.setTrigger(automationId, def.key);
    else if (pickFor === "action") Automation.setAction(automationId, pickAction, def.key);
    else if (pickFor === "addAction") Automation.addAction(automationId, def.key);
    finishPick();
  }
  function pickOption(opt) {
    if (!root.current) return;
    if (pickOnTrigger) Automation.setTriggerConfig(automationId, pickFieldKey, opt.value);
    else Automation.setActionConfig(automationId, pickAction, pickFieldKey, opt.value);
    finishPick();
  }

  // ---- editor actions ----
  function saveName() {
    if (!root.current) return;
    Automation.setName(root.automationId, nameField.text);
    nameField.text = Qt.binding(() => root.current?.name ?? "");
  }
  function runCurrent() {
    if (root.current) Automation.run(root.current.id);
  }
  function deleteCurrent() {
    const a = root.current;
    if (!a) return;
    const index = Automation.indexOf(a.id);
    Automation.remove(a.id);
    Undo.automations.text = "Automation deleted";
    Undo.automations.start([{ commit: function() {}, restore: function() { Automation.restore(a, index); } }]);
    openList();
  }
  function lastRunText() {
    const r = root.lastRun;
    if (!r) return "";
    if (r.running) return "Running…";
    if (r.error) return "Failed: " + r.error;
    return r.text ? "Ran · " + r.text : "Ran";
  }

  // ---- picker ----
  function pickFieldDef() {
    const cur = root.current;
    if (!cur || root.pickFor !== "option") return null;
    if (root.pickOnTrigger) {
      const d = Automation.triggerDef(cur.trigger?.key);
      return (d?.fields ?? []).find(f => f.key === root.pickFieldKey) ?? null;
    }
    const a = root.currentActions[root.pickAction];
    const d = Automation.actionDef(a?.key);
    return (d?.fields ?? []).find(f => f.key === root.pickFieldKey) ?? null;
  }
  function pickFieldValue() {
    const cur = root.current, f = root.pickFieldDef();
    if (!cur || !f) return undefined;
    const cfg = root.pickOnTrigger ? (cur.trigger?.config ?? {}) : (root.currentActions[root.pickAction]?.config ?? {});
    return Object.prototype.hasOwnProperty.call(cfg, f.key) ? cfg[f.key] : f.def;
  }
  function pickDefSelected(key) {
    const cur = root.current;
    if (!cur) return false;
    if (root.pickFor === "trigger") return cur.trigger?.key === key;
    if (root.pickFor === "action") return root.currentActions[root.pickAction]?.key === key;
    return false;
  }
  function pickOptionSelected(value) { return root.pickFieldValue() === value; }
  readonly property var pickGroups: {
    if (root.pickFor !== "trigger" && root.pickFor !== "action" && root.pickFor !== "addAction") return [];
    const q = root.pickQuery.trim().toLowerCase();
    const stateful = root.current ? Automation.triggerIsStateful(root.current) : false;
    const src = root.pickFor === "trigger" ? Automation.triggerGroups
      : (stateful ? Automation.actionGroupsFor(true) : Automation.actionGroups);
    const match = d => !q || (d.title + " " + d.description + " " + d.key).toLowerCase().includes(q);
    const out = [];
    for (const g of src) {
      if (root.pickFor !== "trigger") {
        const defs = g.defs.filter(match);
        if (defs.length) out.push({ id: g.id, name: g.name, defs: defs });
        continue;
      }
      const when = g.defs.filter(d => d.state !== true && match(d));
      const wh = g.defs.filter(d => d.state === true && match(d));
      if (when.length) out.push({ id: g.id + ":when", name: g.id === "irori" ? "When" : g.name, defs: when });
      if (wh.length) out.push({ id: g.id + ":while", name: g.id === "irori" ? "While" : g.name + " · While", defs: wh });
    }
    return out;
  }
  readonly property var pickOptions: {
    if (root.pickFor !== "option") return [];
    const f = root.pickFieldDef();
    if (!f) return [];
    const q = root.pickQuery.trim().toLowerCase();
    const opts = f.source ? Automation.fieldOptionsFor(f, root.pickFieldValue()) : (f.options ?? []);
    return opts.filter(o => !q || o.label.toLowerCase().includes(q));
  }
  readonly property bool pickEmpty: root.pickFor === "option" ? root.pickOptions.length === 0 : root.pickGroups.length === 0
  readonly property string pickTitle: root.pickFor === "option" ? (root.pickFieldDef()?.label ?? "Choose an option")
    : root.pickFor === "trigger" ? "Choose a trigger" : "Choose an action"

  // ================= list =================
  Column {
    id: listView
    visible: root.view === "list"
    width: root.width
    spacing: 0

    Item {
      width: parent.width
      height: 44
      Label {
        visible: root.automations.length === 0
        anchors { left: parent.left; right: newBtn.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        wrapMode: Text.WordWrap
        text: "No automations yet. When something happens, run the actions you pick."
        font.pixelSize: Theme.textSm
        color: Theme.fgDim
      }
      PillButton {
        id: newBtn
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        text: "New automation"
        onClicked: root.newAutomation()
      }
    }

    Repeater {
      model: root.automations
      Item {
        id: arow
        required property var modelData
        required property int index
        readonly property var a: modelData
        width: listView.width
        height: 56
        Halo { area: rowHit; pad: 0; anchors { leftMargin: -6; rightMargin: -6 } radius: Theme.radiusMd }
        // allow-raw: automation list row, opens the editor
        MouseArea {
          id: rowHit
          anchors { fill: parent; rightMargin: 56 }
          cursorShape: Qt.PointingHandCursor
          onClicked: root.openEditor(arow.a.id)
        }
        Column {
          x: 0
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width - 64
          spacing: 2
          Label {
            width: parent.width
            elide: Text.ElideRight
            text: Automation.rowTitle(arow.a)
            font.pixelSize: Theme.textLg
            font.weight: Font.Medium
          }
          Label {
            visible: Automation.rowSummary(arow.a) !== ""
            width: parent.width
            elide: Text.ElideRight
            text: Automation.rowSummary(arow.a)
            font.pixelSize: Theme.textSm
            color: Theme.fgDim
          }
        }
        Switch {
          anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
          on: arow.a.enabled !== false
          onToggled: Automation.setEnabled(arow.a.id, !on)
        }
        Divider { anchors.bottom: parent.bottom; color: Theme.ink(0.06) }
      }
    }
  }

  // ================= editor =================
  Column {
    id: editView
    visible: root.view === "edit" && !!root.current
    width: root.width
    spacing: 6

    Item {
      width: parent.width
      height: 34
      IconButton {
        anchors.verticalCenter: parent.verticalCenter
        size: 28
        color: Theme.ink(0.05)
        code: 0xF0141   // back
        tip: "Back to automations"
        onClicked: root.openList()
      }
      Row {
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        spacing: 6
        PillButton {
          text: root.busy ? "Running…" : "Run"
          enabled: !root.busy
          onClicked: root.runCurrent()
        }
        IconButton {
          flat: true
          iconColor: Theme.danger
          code: 0xF0156   // close
          tip: "Delete automation"
          onClicked: root.deleteCurrent()
        }
      }
    }

    Label {
      visible: root.lastRun !== null
      width: parent.width
      elide: Text.ElideRight
      text: root.lastRunText()
      font.pixelSize: Theme.textSm
      color: root.lastRun?.error ? Theme.danger : Theme.fgDim
    }

    Row {
      width: parent.width
      spacing: 8
      Label {
        width: 92
        anchors.verticalCenter: parent.verticalCenter
        text: "Name"
        font.pixelSize: Theme.textMd
        font.weight: Font.Medium
      }
      Field {
        id: nameField
        width: parent.width - 100
        height: 32
        inset: 10
        mono: false
        placeholder: Automation.triggerSummary(root.currentTrigger, root.current?.trigger?.config ?? {}) || "New automation"
        text: root.current?.name ?? ""
        onAccepted: root.saveName()
        onEditingFinished: if (text !== (root.current?.name ?? "")) root.saveName()
        onEscapePressed: {
          text = Qt.binding(() => root.current?.name ?? "");
          if (root.focusSink) root.focusSink.forceActiveFocus();
        }
      }
    }

    Item {
      width: parent.width
      height: 34
      Label {
        anchors.verticalCenter: parent.verticalCenter
        text: "Enabled"
        font.pixelSize: Theme.textMd
        font.weight: Font.Medium
      }
      Switch {
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        on: root.current?.enabled !== false
        onToggled: Automation.setEnabled(root.automationId, !on)
      }
    }

    SectionLabel { text: root.currentTrigger?.state === true ? "While" : "When" }
    Rectangle {
      width: parent.width
      height: 36
      radius: Theme.radiusMd
      color: Theme.card
      StateLayer { area: trigHit }
      Label {
        x: 12
        width: parent.width - 52
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: root.currentTrigger ? root.currentTrigger.title : (root.current?.trigger?.key ? "Trigger unavailable" : "Choose a trigger")
        font.pixelSize: Theme.textMd
        font.weight: Font.Medium
        color: root.currentTrigger ? Theme.fg : root.current?.trigger?.key ? Theme.danger : Theme.fgDim
      }
      Icon {
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        code: 0xF0142
        font.pixelSize: Theme.iconMd
        color: Theme.fgDim
      }
      // allow-raw: trigger picker row
      MouseArea {
        id: trigHit
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.openTriggerPicker()
      }
    }
    Label {
      visible: !!root.current?.trigger?.key && !root.currentTrigger
      width: parent.width
      wrapMode: Text.WordWrap
      text: "This trigger's plugin is off. Turn it on in Settings > Plugins, or choose another trigger."
      font.pixelSize: Theme.textSm
      color: Theme.fgDim
    }
    Label {
      visible: !!root.currentTrigger && root.currentTrigger.description !== ""
      width: parent.width
      wrapMode: Text.WordWrap
      text: root.currentTrigger?.description ?? ""
      font.pixelSize: Theme.textSm
      color: Theme.fgDim
    }
    AutomationFields {
      visible: !!root.currentTrigger
      width: parent.width
      def: root.currentTrigger
      config: root.current?.trigger?.config ?? {}
      focusSink: root.focusSink
      onFieldChanged: (key, value) => Automation.setTriggerConfig(root.automationId, key, value)
      onChoiceRequested: field => root.openOptionPicker(field, true, -1)
    }

    SectionLabel { text: "Then" }
    Repeater {
      model: root.currentActions
      Column {
        id: ablock
        required property var modelData
        required property int index
        readonly property var adef: Automation.actionDef(modelData?.key)
        readonly property var acfg: modelData?.config ?? {}
        width: editView.width
        spacing: 0

        Item {
          width: parent.width
          height: 42
          Row {
            width: parent.width
            spacing: 6
            Rectangle {
              width: parent.width - 34
              height: 36
              radius: Theme.radiusMd
              color: Theme.card
              StateLayer { area: actHit }
              Label {
                x: 12
                width: parent.width - 48
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: ablock.adef ? ablock.adef.title : ("Action unavailable: " + String(ablock.modelData?.key ?? ""))
                font.pixelSize: Theme.textMd
                font.weight: Font.Medium
                color: ablock.adef ? Theme.fg : Theme.danger
              }
              Icon {
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                code: 0xF0142
                font.pixelSize: Theme.iconMd
                color: Theme.fgDim
              }
              // allow-raw: action picker row
              MouseArea {
                id: actHit
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openActionPicker(ablock.index)
              }
            }
            IconButton {
              y: 4
              size: 28
              flat: true
              iconColor: Theme.danger
              code: 0xF0156
              tip: "Remove action"
              onClicked: Automation.removeAction(root.automationId, ablock.index)
            }
          }
        }
        Label {
          visible: !ablock.adef
          width: parent.width
          wrapMode: Text.WordWrap
          text: "This action's plugin is off. Turn it on in Settings > Plugins, or choose another action."
          font.pixelSize: Theme.textSm
          color: Theme.fgDim
        }
        Label {
          visible: !!ablock.adef && ablock.adef.description !== ""
          width: parent.width
          wrapMode: Text.WordWrap
          text: ablock.adef?.description ?? ""
          font.pixelSize: Theme.textSm
          color: Theme.fgDim
        }
        AutomationFields {
          visible: !!ablock.adef
          width: parent.width
          def: ablock.adef
          stateful: root.currentTrigger?.state === true
          config: ablock.acfg
          focusSink: root.focusSink
          onFieldChanged: (key, value) => Automation.setActionConfig(root.automationId, ablock.index, key, value)
          onChoiceRequested: field => root.openOptionPicker(field, false, ablock.index)
        }
        Divider { color: Theme.ink(0.06) }
      }
    }
    PillButton {
      text: "Add action"
      flat: true
      onClicked: root.openAddAction()
    }
  }

  // ================= picker =================
  Column {
    id: pickView
    visible: root.view === "pick"
    width: root.width
    spacing: 6

    Item {
      width: parent.width
      height: 34
      IconButton {
        anchors.verticalCenter: parent.verticalCenter
        size: 28
        color: Theme.ink(0.05)
        code: 0xF0141   // back
        tip: "Back"
        onClicked: root.closePicker()
      }
      Label {
        x: 36
        width: parent.width - 36
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: root.pickTitle
        font.pixelSize: Theme.textLg
        font.weight: Font.DemiBold
      }
    }
    Field {
      id: pickSearch
      width: parent.width
      height: 32
      inset: 10
      placeholder: root.pickFor === "option" ? "Search" : "Search triggers and actions"
      onTextChanged: root.pickQuery = text
    }

    Repeater {
      model: root.pickFor === "option" ? [] : root.pickGroups
      Column {
        id: pgroup
        required property var modelData
        width: pickView.width
        spacing: 0
        SectionLabel {
          height: 30
          verticalAlignment: Text.AlignBottom
          bottomPadding: 4
          text: pgroup.modelData.name
        }
        Repeater {
          model: pgroup.modelData.defs
          Rectangle {
            id: prow
            required property var modelData
            required property int index
            readonly property bool selected: root.pickDefSelected(modelData.key)
            width: pgroup.width
            height: 52
            radius: Theme.radiusMd
            color: selected ? Theme.ink(0.05) : "transparent"
            StateLayer { area: defHit }
            Column {
              x: 10
              width: parent.width - 48
              anchors.verticalCenter: parent.verticalCenter
              spacing: 2
              Label {
                width: parent.width
                elide: Text.ElideRight
                text: prow.modelData.title
                font.pixelSize: Theme.textMd
                font.weight: prow.selected ? Font.DemiBold : Font.Normal
              }
              Label {
                width: parent.width
                elide: Text.ElideRight
                text: prow.modelData.description
                font.pixelSize: Theme.textSm
                color: Theme.fgDim
              }
            }
            Icon {
              visible: prow.selected
              anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
              code: 0xF012C
              font.pixelSize: Theme.iconMd
              color: Theme.accent
            }
            // allow-raw: picker list row
            MouseArea {
              id: defHit
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: root.pickDef(prow.modelData)
            }
          }
        }
      }
    }

    Repeater {
      model: root.pickFor === "option" ? root.pickOptions : []
      Rectangle {
        id: orow
        required property var modelData
        required property int index
        readonly property bool selected: root.pickOptionSelected(modelData.value)
        width: pickView.width
        height: 44
        radius: Theme.radiusMd
        color: selected ? Theme.ink(0.05) : "transparent"
        StateLayer { area: optHit }
        Label {
          x: 10
          width: parent.width - 48
          anchors.verticalCenter: parent.verticalCenter
          elide: Text.ElideRight
          text: orow.modelData.label
          font.pixelSize: Theme.textMd
          font.weight: orow.selected ? Font.DemiBold : Font.Normal
          color: orow.modelData.missing ? Theme.fgDim : Theme.fg
        }
        Icon {
          visible: orow.selected
          anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
          code: 0xF012C
          font.pixelSize: Theme.iconMd
          color: Theme.accent
        }
        // allow-raw: picker option row
        MouseArea {
          id: optHit
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: root.pickOption(orow.modelData)
        }
      }
    }

    Label {
      visible: root.pickEmpty
      width: parent.width
      topPadding: 8
      text: "Nothing matches."
      font.pixelSize: Theme.textMd
      color: Theme.fgDim
    }
  }
}
