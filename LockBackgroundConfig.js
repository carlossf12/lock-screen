var SCHEMA_VERSION = 2
var DEFAULT_FIXED_PRESET = "misty-torii-shrine"
var BACKGROUND_MODES = ["fixed", "current", "custom"]
var FITS = ["cover", "contain"]
var POSITIONS = [
  "top-left",
  "top",
  "top-right",
  "left",
  "center",
  "right",
  "bottom-left",
  "bottom",
  "bottom-right"
]
var CENTER_WIDGETS = ["clock", "arc-clock", "animated-lock", "none"]
var PRESET_CATALOG = [
  {
    id: "misty-torii-shrine",
    label: "Misty Torii Shrine",
    assetPath: "assets/wallpapers/misty-torii-shrine.png"
  },
  {
    id: "moonlit-mountain",
    label: "Moonlit Mountain",
    assetPath: "assets/wallpapers/moonlit-mountain.png"
  },
  {
    id: "celestial-torii",
    label: "Celestial Torii",
    assetPath: "assets/wallpapers/celestial-torii.png"
  },
  {
    id: "synthwave-torii-sunset",
    label: "Synthwave Torii Sunset",
    assetPath: "assets/wallpapers/synthwave-torii-sunset.png"
  }
]

function defaultFixedPreset() {
  return DEFAULT_FIXED_PRESET
}

function presetCatalog() {
  var result = []
  for (var i = 0; i < PRESET_CATALOG.length; i += 1) {
    var preset = PRESET_CATALOG[i]
    result.push({ id: preset.id, label: preset.label, assetPath: preset.assetPath })
  }
  return result
}

function isValidFixedPreset(value) {
  var id = String(value || "").trim()
  return isExactFixedPreset(id)
}

function isExactFixedPreset(value) {
  for (var i = 0; i < PRESET_CATALOG.length; i += 1) {
    if (PRESET_CATALOG[i].id === value) return true
  }
  return false
}

function normalizeFixedPreset(value) {
  var id = String(value || "").trim()
  return isValidFixedPreset(id) ? id : DEFAULT_FIXED_PRESET
}

function presetAssetPath(value) {
  var id = normalizeFixedPreset(value)
  for (var i = 0; i < PRESET_CATALOG.length; i += 1) {
    if (PRESET_CATALOG[i].id === id) return PRESET_CATALOG[i].assetPath
  }
  return PRESET_CATALOG[0].assetPath
}

function presetLabel(value) {
  var id = normalizeFixedPreset(value)
  for (var i = 0; i < PRESET_CATALOG.length; i += 1) {
    if (PRESET_CATALOG[i].id === id) return PRESET_CATALOG[i].label
  }
  return PRESET_CATALOG[0].label
}

function defaultConfig() {
  return {
    schemaVersion: SCHEMA_VERSION,
    backgroundMode: "fixed",
    backgroundPath: "",
    fixedPreset: DEFAULT_FIXED_PRESET,
    appearance: {
      fit: "cover",
      position: "center",
      blur: {
        enabled: true,
        amount: 0.46
      },
      overlay: {
        enabled: true,
        opacity: 0.44
      }
    },
    center: {
      widget: "clock"
    }
  }
}

function isObject(value) {
  return value !== null && typeof value === "object" && !Array.isArray(value)
}

function hasOwn(value, key) {
  return Object.prototype.hasOwnProperty.call(value, key)
}

function isFiniteNumber(value) {
  return typeof value === "number" && isFinite(value)
}

function isSchemaVersion2(value) {
  return isFiniteNumber(value) && Math.floor(value) === value && value === SCHEMA_VERSION
}

function isAllowed(value, allowed) {
  return typeof value === "string" && allowed.indexOf(value) !== -1
}

function isAbsoluteCustomPath(value) {
  return typeof value === "string"
    && value.length > 0
    && value.charAt(0) === "/"
    && !/[\x00-\x1f\x7f]/.test(value)
}

function issue(issues, path) {
  if (issues.indexOf(path) === -1) issues.push(path)
}

function normalizedEnum(source, key, allowed, fallback, path, issues) {
  if (!hasOwn(source, key)) {
    issue(issues, path)
    return fallback
  }
  if (isAllowed(source[key], allowed)) return source[key]
  issue(issues, path)
  return fallback
}

function normalizedBoolean(source, key, fallback, path, issues) {
  if (!hasOwn(source, key)) {
    issue(issues, path)
    return fallback
  }
  if (typeof source[key] === "boolean") return source[key]
  issue(issues, path)
  return fallback
}

function normalizedNumber(source, key, fallback, path, issues) {
  if (!hasOwn(source, key)) {
    issue(issues, path)
    return fallback
  }
  var value = source[key]
  if (isFiniteNumber(value) && value >= 0 && value <= 1) return value
  issue(issues, path)
  return fallback
}

function normalizeLegacy(parsed, issues) {
  var defaults = defaultConfig()
  var mode = String(parsed.backgroundMode || "fixed").trim()
  if (BACKGROUND_MODES.indexOf(mode) === -1) {
    issue(issues, "backgroundMode")
    return defaults
  }

  var fixedPreset = normalizeFixedPreset(parsed.fixedPreset)
  if (hasOwn(parsed, "fixedPreset") && !isValidFixedPreset(parsed.fixedPreset)) {
    issue(issues, "fixedPreset")
  }

  defaults.backgroundMode = mode
  defaults.backgroundPath = mode === "custom" ? String(parsed.backgroundPath || "").trim() : ""
  defaults.fixedPreset = fixedPreset
  return defaults
}

function normalizeV2(parsed, issues) {
  var config = defaultConfig()
  config.backgroundMode = normalizedEnum(
    parsed,
    "backgroundMode",
    BACKGROUND_MODES,
    config.backgroundMode,
    "backgroundMode",
    issues
  )

  if (!hasOwn(parsed, "backgroundPath")) {
    issue(issues, "backgroundPath")
  } else if (config.backgroundMode === "custom") {
    if (typeof parsed.backgroundPath === "string") {
      var path = parsed.backgroundPath.trim()
      if (isAbsoluteCustomPath(path)) config.backgroundPath = path
      else issue(issues, "backgroundPath")
    } else {
      issue(issues, "backgroundPath")
    }
  } else if (typeof parsed.backgroundPath !== "string") {
    issue(issues, "backgroundPath")
  }

  if (!hasOwn(parsed, "fixedPreset")) {
    issue(issues, "fixedPreset")
  } else if (typeof parsed.fixedPreset === "string" && isExactFixedPreset(parsed.fixedPreset)) {
    config.fixedPreset = parsed.fixedPreset
  } else {
    issue(issues, "fixedPreset")
  }

  if (!hasOwn(parsed, "appearance")) {
    issue(issues, "appearance")
  } else {
    if (!isObject(parsed.appearance)) {
      issue(issues, "appearance")
    } else {
      var appearance = parsed.appearance
      config.appearance.fit = normalizedEnum(
        appearance,
        "fit",
        FITS,
        config.appearance.fit,
        "appearance.fit",
        issues
      )
      config.appearance.position = normalizedEnum(
        appearance,
        "position",
        POSITIONS,
        config.appearance.position,
        "appearance.position",
        issues
      )

      if (!hasOwn(appearance, "blur")) {
        issue(issues, "appearance.blur")
      } else {
        if (!isObject(appearance.blur)) {
          issue(issues, "appearance.blur")
        } else {
          config.appearance.blur.enabled = normalizedBoolean(
            appearance.blur,
            "enabled",
            config.appearance.blur.enabled,
            "appearance.blur.enabled",
            issues
          )
          config.appearance.blur.amount = normalizedNumber(
            appearance.blur,
            "amount",
            config.appearance.blur.amount,
            "appearance.blur.amount",
            issues
          )
        }
      }

      if (!hasOwn(appearance, "overlay")) {
        issue(issues, "appearance.overlay")
      } else {
        if (!isObject(appearance.overlay)) {
          issue(issues, "appearance.overlay")
        } else {
          config.appearance.overlay.enabled = normalizedBoolean(
            appearance.overlay,
            "enabled",
            config.appearance.overlay.enabled,
            "appearance.overlay.enabled",
            issues
          )
          config.appearance.overlay.opacity = normalizedNumber(
            appearance.overlay,
            "opacity",
            config.appearance.overlay.opacity,
            "appearance.overlay.opacity",
            issues
          )
        }
      }
    }
  }

  if (!hasOwn(parsed, "center")) {
    issue(issues, "center")
  } else {
    if (!isObject(parsed.center)) {
      issue(issues, "center")
    } else {
      config.center.widget = normalizedEnum(
        parsed.center,
        "widget",
        CENTER_WIDGETS,
        config.center.widget,
        "center.widget",
        issues
      )
    }
  }

  return config
}

function parsedInput(raw) {
  if (raw === undefined || raw === null) return { format: "empty", value: null }

  if (typeof raw === "string") {
    var text = raw.trim()
    if (!text) return { format: "empty", value: null }
    try {
      return { format: "parsed", value: JSON.parse(text) }
    } catch (e) {
      return { format: "invalid", value: null }
    }
  }

  return { format: "parsed", value: raw }
}

function inspect(raw) {
  var input = parsedInput(raw)
  if (input.format === "empty") {
    return { config: defaultConfig(), format: "empty", supported: true, issues: [] }
  }
  if (input.format === "invalid" || !isObject(input.value)) {
    return { config: defaultConfig(), format: "invalid", supported: true, issues: ["$"] }
  }

  var parsed = input.value
  var issues = []
  if (!hasOwn(parsed, "schemaVersion")) {
    return {
      config: normalizeLegacy(parsed, issues),
      format: "legacy",
      supported: true,
      issues: issues
    }
  }
  if (!isSchemaVersion2(parsed.schemaVersion)) {
    return {
      config: defaultConfig(),
      format: "unsupported",
      supported: false,
      issues: ["schemaVersion"]
    }
  }
  return {
    config: normalizeV2(parsed, issues),
    format: "v2",
    supported: true,
    issues: issues
  }
}

function normalize(raw) {
  return inspect(raw).config
}

function invalidDraft(error) {
  return { valid: false, error: error, config: null }
}

function validateBackgroundFields(draft) {
  var mode = draft.backgroundMode
  if (!isAllowed(mode, BACKGROUND_MODES)) {
    return invalidDraft("Choose a valid background mode.")
  }

  if (!hasOwn(draft, "backgroundPath")) {
    return invalidDraft("Custom image path must be text.")
  }
  if (hasOwn(draft, "backgroundPath") && typeof draft.backgroundPath !== "string") {
    return invalidDraft("Custom image path must be text.")
  }
  var path = typeof draft.backgroundPath === "string" ? draft.backgroundPath.trim() : ""
  if (mode === "custom" && !path) {
    return invalidDraft("A custom image path is required.")
  }
  if (mode === "custom" && path.charAt(0) !== "/") {
    return invalidDraft("Custom image must use an absolute path.")
  }
  if (mode === "custom" && /[\x00-\x1f\x7f]/.test(path)) {
    return invalidDraft("Custom image path must not contain control characters.")
  }

  var fixedPreset = DEFAULT_FIXED_PRESET
  if (hasOwn(draft, "fixedPreset")) {
    var candidatePreset = typeof draft.fixedPreset === "string"
      ? draft.fixedPreset
      : ""
    if (!isExactFixedPreset(candidatePreset)) {
      return invalidDraft("Choose a valid fixed wallpaper preset.")
    }
    fixedPreset = candidatePreset
  } else {
    return invalidDraft("Choose a valid fixed wallpaper preset.")
  }

  return {
    valid: true,
    error: "",
    values: {
      backgroundMode: mode,
      backgroundPath: mode === "custom" ? path : "",
      fixedPreset: fixedPreset
    }
  }
}

function validateV2Draft(draft) {
  var background = validateBackgroundFields(draft)
  if (!background.valid) return background

  if (!isObject(draft.appearance)) return invalidDraft("Choose valid appearance settings.")
  if (!isAllowed(draft.appearance.fit, FITS)) return invalidDraft("Choose a valid wallpaper fit.")
  if (!isAllowed(draft.appearance.position, POSITIONS)) return invalidDraft("Choose a valid wallpaper position.")
  if (!isObject(draft.appearance.blur)) return invalidDraft("Choose valid blur settings.")
  if (typeof draft.appearance.blur.enabled !== "boolean") return invalidDraft("Blur enabled must be a boolean.")
  if (!isFiniteNumber(draft.appearance.blur.amount)
      || draft.appearance.blur.amount < 0
      || draft.appearance.blur.amount > 1) {
    return invalidDraft("Blur amount must be a number from 0 to 1.")
  }
  if (!isObject(draft.appearance.overlay)) return invalidDraft("Choose valid overlay settings.")
  if (typeof draft.appearance.overlay.enabled !== "boolean") return invalidDraft("Overlay enabled must be a boolean.")
  if (!isFiniteNumber(draft.appearance.overlay.opacity)
      || draft.appearance.overlay.opacity < 0
      || draft.appearance.overlay.opacity > 1) {
    return invalidDraft("Overlay opacity must be a number from 0 to 1.")
  }
  if (!isObject(draft.center)) return invalidDraft("Choose valid center settings.")
  if (!isAllowed(draft.center.widget, CENTER_WIDGETS)) return invalidDraft("Choose a valid center widget.")

  var config = defaultConfig()
  config.backgroundMode = background.values.backgroundMode
  config.backgroundPath = background.values.backgroundPath
  config.fixedPreset = background.values.fixedPreset
  config.appearance.fit = draft.appearance.fit
  config.appearance.position = draft.appearance.position
  config.appearance.blur.enabled = draft.appearance.blur.enabled
  config.appearance.blur.amount = draft.appearance.blur.amount
  config.appearance.overlay.enabled = draft.appearance.overlay.enabled
  config.appearance.overlay.opacity = draft.appearance.overlay.opacity
  config.center.widget = draft.center.widget
  return { valid: true, error: "", config: config }
}

function validateDraft(draft) {
  if (!isObject(draft)) return invalidDraft("Choose a background mode.")
  if (!hasOwn(draft, "schemaVersion")) return invalidDraft("Unsupported configuration schema.")
  if (!isSchemaVersion2(draft.schemaVersion)) return invalidDraft("Unsupported configuration schema.")
  return validateV2Draft(draft)
}

function serialize(config) {
  var result = validateDraft(config)
  if (!result.valid) throw new Error(result.error)
  return JSON.stringify(result.config, null, 2) + "\n"
}

function sameConfig(left, right) {
  var a = validateDraft(left)
  var b = validateDraft(right)
  if (!a.valid || !b.valid) return false
  return JSON.stringify(a.config) === JSON.stringify(b.config)
}

function primarySourceFor(config, currentPath) {
  var normalized = normalize(config || {})
  if (normalized.backgroundMode === "fixed") return presetAssetPath(normalized.fixedPreset)
  if (normalized.backgroundMode === "current") return String(currentPath || "")
  return normalized.backgroundPath
}

if (typeof module !== "undefined") {
  module.exports = {
    defaultFixedPreset: defaultFixedPreset,
    presetCatalog: presetCatalog,
    isValidFixedPreset: isValidFixedPreset,
    normalizeFixedPreset: normalizeFixedPreset,
    presetAssetPath: presetAssetPath,
    presetLabel: presetLabel,
    defaultConfig: defaultConfig,
    inspect: inspect,
    normalize: normalize,
    validateDraft: validateDraft,
    serialize: serialize,
    sameConfig: sameConfig,
    primarySourceFor: primarySourceFor
  }
}
