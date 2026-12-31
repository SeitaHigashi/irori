.pragma library

// Automation field schema: the form rows of an Automation's trigger / action, their defaults and
// validation. Trigger and action definitions (built-in in services/AutomationCore.qml and plugin
// plugin.json `triggers` / `actions`) use the same shape; see README "Automations".
// A field: { key, label, type, default, hint?, placeholder?, required?, mono?, min?, max?, step?,
//   unit?, options?, source? }. type: text / number / switch / choice / time.
// Normalized fields keep the default as `def` and static choices as [{ label, value }]. A choice
// with `source` gets its options live from services/Automation.qml instead (source "monitors").

var TIME_RE = /^([01]\d|2[0-3]):[0-5]\d$/;
var KEY_RE = /^[A-Za-z_][A-Za-z0-9_]*$/;

function normalizeOptions(raw) {
  if (!Array.isArray(raw) || raw.length === 0) return null;
  const out = [];
  for (const o of raw) {
    let item;
    if (Array.isArray(o)) {
      if (o.length !== 2) return null;
      item = { label: String(o[0]), value: o[1] };
    } else if (typeof o === "string" || typeof o === "number") {
      item = { label: String(o), value: o };
    } else {
      return null;
    }
    if (typeof item.value !== "string" && typeof item.value !== "number" && typeof item.value !== "boolean")
      return null;
    out.push(item);
  }
  return out;
}

function normalizeField(raw) {
  if (!raw || typeof raw !== "object") return { ok: false, error: "a field must be an object" };
  if (typeof raw.key !== "string" || !KEY_RE.test(raw.key))
    return { ok: false, error: "key must be letters, digits and _ (not starting with a digit)" };
  if (typeof raw.label !== "string" || !raw.label.trim())
    return { ok: false, error: raw.key + ": label is required" };
  const type = raw.type;
  if (!["text", "number", "switch", "choice", "time"].includes(type))
    return { ok: false, error: raw.key + ": unknown type \"" + type + "\"" };
  if (!Object.prototype.hasOwnProperty.call(raw, "default"))
    return { ok: false, error: raw.key + ": default is required" };
  const def = raw.default;
  if (raw.hint !== undefined && typeof raw.hint !== "string")
    return { ok: false, error: raw.key + ": hint must be text" };
  if (raw.placeholder !== undefined && typeof raw.placeholder !== "string")
    return { ok: false, error: raw.key + ": placeholder must be text" };
  if (raw.required !== undefined && typeof raw.required !== "boolean")
    return { ok: false, error: raw.key + ": required must be true or false" };
  if (raw.mono !== undefined && typeof raw.mono !== "boolean")
    return { ok: false, error: raw.key + ": mono must be true or false" };
  const field = {
    key: raw.key, label: raw.label.trim(), type: type, def: def,
    hint: raw.hint ?? "", placeholder: raw.placeholder ?? "", required: raw.required === true, mono: raw.mono === true,
    options: [], source: ""
  };
  if (type === "text") {
    if (typeof def !== "string") return { ok: false, error: raw.key + ": default must be text" };
  } else if (type === "switch") {
    if (typeof def !== "boolean") return { ok: false, error: raw.key + ": default must be true or false" };
  } else if (type === "time") {
    if (typeof def !== "string" || !TIME_RE.test(def)) return { ok: false, error: raw.key + ": default must be a time (HH:MM)" };
    field.required = true;
  } else if (type === "number") {
    if (typeof def !== "number" || !isFinite(def)) return { ok: false, error: raw.key + ": default must be a number" };
    for (const k of ["min", "max"]) {
      if (raw[k] !== undefined && (typeof raw[k] !== "number" || !isFinite(raw[k])))
        return { ok: false, error: raw.key + ": " + k + " must be a number" };
      if (raw[k] !== undefined) field[k] = raw[k];
    }
    if (raw.step !== undefined && (typeof raw.step !== "number" || !(raw.step > 0)))
      return { ok: false, error: raw.key + ": step must be a positive number" };
    field.step = raw.step ?? 1;
    if (raw.unit !== undefined && typeof raw.unit !== "string") return { ok: false, error: raw.key + ": unit must be text" };
    field.unit = raw.unit ?? "";
    if (field.min !== undefined && def < field.min) return { ok: false, error: raw.key + ": default is below min" };
    if (field.max !== undefined && def > field.max) return { ok: false, error: raw.key + ": default is above max" };
  } else if (type === "choice") {
    if (raw.source !== undefined) {
      if (typeof raw.source !== "string" || !/^[a-z][a-z0-9_]*$/.test(raw.source))
        return { ok: false, error: raw.key + ": source must be a name like monitors" };
      if (typeof def !== "string") return { ok: false, error: raw.key + ": default must be text" };
      field.source = raw.source;
    } else {
      const options = normalizeOptions(raw.options);
      if (!options) return { ok: false, error: raw.key + ": options must be a non-empty list of labels or [label, value] pairs" };
      if (!options.some(o => o.value === def)) return { ok: false, error: raw.key + ": default must be one of options" };
      field.options = options;
    }
  }
  return { ok: true, field: field };
}

function normalizeFields(raw) {
  if (raw === undefined || raw === null) return { ok: true, fields: [] };
  if (!Array.isArray(raw)) return { ok: false, error: "fields must be a list" };
  const out = [];
  const seen = {};
  for (const f of raw) {
    const r = normalizeField(f);
    if (!r.ok) return { ok: false, error: r.error };
    if (seen[r.field.key]) return { ok: false, error: "two fields use the key " + r.field.key };
    seen[r.field.key] = true;
    out.push(r.field);
  }
  return { ok: true, fields: out };
}

function defaults(fields) {
  const out = {};
  for (const f of fields ?? []) out[f.key] = f.def;
  return out;
}

// The saved config over the defaults, only for fields the definition still has.
function merge(fields, config) {
  const out = defaults(fields);
  if (config && typeof config === "object") {
    for (const f of fields ?? [])
      if (Object.prototype.hasOwnProperty.call(config, f.key)) out[f.key] = config[f.key];
  }
  return out;
}

function validateValue(field, value) {
  switch (field.type) {
    case "text":
      if (typeof value !== "string") return "Must be text";
      if (field.required && value.trim() === "") return "Required";
      return "";
    case "number":
      if (typeof value !== "number" || !isFinite(value)) return "Must be a number";
      if (field.min !== undefined && value < field.min) return "Must be at least " + field.min;
      if (field.max !== undefined && value > field.max) return "Must be at most " + field.max;
      return "";
    case "switch":
      return typeof value === "boolean" ? "" : "Must be on or off";
    case "time":
      return typeof value === "string" && TIME_RE.test(value) ? "" : "Use HH:MM";
    case "choice":
      // A live source can be empty while its device is away: keep any string, including "not connected".
      if (field.source) return typeof value === "string" ? "" : "Must be text";
      return field.options.some(o => o.value === value) ? "" : "Choose one of the options";
  }
  return "Unknown field";
}

function validateConfig(fields, config) {
  for (const f of fields ?? []) {
    const v = config && Object.prototype.hasOwnProperty.call(config, f.key) ? config[f.key] : f.def;
    const e = validateValue(f, v);
    if (e) return f.label + ": " + e;
  }
  return "";
}
