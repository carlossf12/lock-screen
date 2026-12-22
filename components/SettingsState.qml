import QtQuick
import "../LockBackgroundConfig.js" as LockBackgroundConfig

QtObject {
  id: root

  property var persistedConfig: LockBackgroundConfig.defaultConfig()
  property var draftConfig: LockBackgroundConfig.defaultConfig()
  property var pendingConfig: null
  property string sourceRaw: ""
  property string sourceFormat: "empty"
  property bool sourceSupported: true
  property var sourceIssues: []
  property bool ready: false
  property bool savePending: false
  property string saveError: ""

  readonly property var draftValidation: LockBackgroundConfig.validateDraft(draftConfig)
  readonly property bool applyEnabled: sourceSupported
    && draftValidation.valid
    && !savePending
  readonly property string statusMessage: {
    if (!sourceSupported)
      return "This configuration uses an unsupported schema. Apply is disabled to avoid overwriting it."
    if (sourceFormat === "invalid")
      return "The saved configuration is invalid. Safe defaults are shown; Apply will replace it with schema v2."
    if (sourceFormat === "legacy")
      return "Legacy configuration loaded in memory. Apply to migrate it to schema v2."
    if (sourceFormat === "v2" && sourceIssues.length > 0)
      return "Some saved values were invalid and use safe defaults. Apply to save the corrected schema v2 configuration."
    return ""
  }

  signal writeRequested(string serialized)
  signal closeRequested()

  function copyConfig(config) {
    return {
      schemaVersion: config.schemaVersion,
      backgroundMode: config.backgroundMode,
      backgroundPath: config.backgroundPath,
      fixedPreset: config.fixedPreset,
      appearance: {
        fit: config.appearance.fit,
        position: config.appearance.position,
        blur: {
          enabled: config.appearance.blur.enabled,
          amount: config.appearance.blur.amount
        },
        overlay: {
          enabled: config.appearance.overlay.enabled,
          opacity: config.appearance.overlay.opacity
        }
      },
      center: {
        widget: config.center.widget
      }
    }
  }

  function load(raw, replaceDraft) {
    var original = raw === undefined || raw === null ? "" : String(raw)
    var inspection = LockBackgroundConfig.inspect(original)
    sourceRaw = original
    sourceFormat = inspection.format
    sourceSupported = inspection.supported
    sourceIssues = inspection.issues.slice(0)
    persistedConfig = copyConfig(inspection.config)
    ready = true
    if (replaceDraft !== false) draftConfig = copyConfig(persistedConfig)
    pendingConfig = null
    savePending = false
    saveError = ""
  }

  function beginEditing() {
    draftConfig = copyConfig(persistedConfig)
    saveError = ""
  }

  function mutateDraft(mutator) {
    var next = copyConfig(draftConfig)
    mutator(next)
    draftConfig = next
    saveError = ""
  }

  function setDraftMode(mode) {
    mutateDraft(function(next) {
      next.backgroundMode = mode
      if (mode !== "custom") next.backgroundPath = ""
    })
  }

  function setDraftPath(path) {
    mutateDraft(function(next) {
      next.backgroundMode = "custom"
      next.backgroundPath = path
    })
  }

  function setDraftPreset(presetId) {
    mutateDraft(function(next) {
      next.backgroundMode = "fixed"
      next.backgroundPath = ""
      next.fixedPreset = presetId
    })
  }

  function setDraftFit(fit) {
    mutateDraft(function(next) { next.appearance.fit = fit })
  }

  function setDraftPosition(position) {
    mutateDraft(function(next) { next.appearance.position = position })
  }

  function setDraftBlurEnabled(enabled) {
    mutateDraft(function(next) { next.appearance.blur.enabled = enabled })
  }

  function setDraftBlurAmount(amount) {
    mutateDraft(function(next) { next.appearance.blur.amount = amount })
  }

  function setDraftOverlayEnabled(enabled) {
    mutateDraft(function(next) { next.appearance.overlay.enabled = enabled })
  }

  function setDraftOverlayOpacity(opacity) {
    mutateDraft(function(next) { next.appearance.overlay.opacity = opacity })
  }

  function setDraftCenterWidget(widget) {
    mutateDraft(function(next) { next.center.widget = widget })
  }

  function applyDraft() {
    if (!sourceSupported) {
      saveError = "Unsupported configuration schema. The existing file was not changed."
      return
    }

    var validation = LockBackgroundConfig.validateDraft(draftConfig)
    if (!validation.valid) {
      saveError = validation.error
      return
    }

    var sourceIsCanonical = sourceFormat === "v2" && sourceIssues.length === 0
    if (sourceIsCanonical
        && LockBackgroundConfig.sameConfig(validation.config, persistedConfig)) {
      draftConfig = copyConfig(validation.config)
      closeRequested()
      return
    }

    pendingConfig = copyConfig(validation.config)
    savePending = true
    saveError = ""
    writeRequested(LockBackgroundConfig.serialize(pendingConfig))
  }

  function saveSucceeded() {
    if (!savePending || pendingConfig === null) return
    persistedConfig = copyConfig(pendingConfig)
    draftConfig = copyConfig(persistedConfig)
    sourceRaw = LockBackgroundConfig.serialize(persistedConfig)
    sourceFormat = "v2"
    sourceSupported = true
    sourceIssues = []
    pendingConfig = null
    savePending = false
    saveError = ""
    closeRequested()
  }

  function saveFailed() {
    if (!savePending) return
    pendingConfig = null
    savePending = false
    saveError = "Could not save the lock screen configuration. Your edits are still available."
  }
}
