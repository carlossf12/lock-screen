const assert = require("node:assert/strict");
const test = require("node:test");

const Config = require("../LockBackgroundConfig.js");

const DEFAULT_PRESET = "misty-torii-shrine";
const FITS = ["cover", "contain"];
const POSITIONS = [
  "top-left",
  "top",
  "top-right",
  "left",
  "center",
  "right",
  "bottom-left",
  "bottom",
  "bottom-right",
];
const WIDGETS = ["clock", "arc-clock", "animated-lock", "none"];
const PRESETS = [
  { id: "misty-torii-shrine", label: "Misty Torii Shrine", assetPath: "assets/wallpapers/misty-torii-shrine.png" },
  { id: "moonlit-mountain", label: "Moonlit Mountain", assetPath: "assets/wallpapers/moonlit-mountain.png" },
  { id: "celestial-torii", label: "Celestial Torii", assetPath: "assets/wallpapers/celestial-torii.png" },
  { id: "synthwave-torii-sunset", label: "Synthwave Torii Sunset", assetPath: "assets/wallpapers/synthwave-torii-sunset.png" },
];
const DEFAULT_CONFIG = {
  schemaVersion: 2,
  backgroundMode: "fixed",
  backgroundPath: "",
  fixedPreset: DEFAULT_PRESET,
  appearance: {
    fit: "cover",
    position: "center",
    blur: { enabled: true, amount: 0.46 },
    overlay: { enabled: true, opacity: 0.44 },
  },
  center: { widget: "clock" },
};

function clone(value) {
  return structuredClone(value);
}

function validV2() {
  return clone(DEFAULT_CONFIG);
}

test("exposes the bundled preset catalog and default", () => {
  assert.equal(Config.defaultFixedPreset(), DEFAULT_PRESET);
  assert.deepEqual(Config.presetCatalog(), PRESETS);
  assert.equal(Config.presetLabel("celestial-torii"), "Celestial Torii");
  assert.equal(Config.presetLabel("invalid"), "Misty Torii Shrine");
  assert.equal(Config.presetAssetPath("invalid"), "assets/wallpapers/misty-torii-shrine.png");
});

test("returns fresh complete v2 defaults", () => {
  const first = Config.defaultConfig();
  const second = Config.defaultConfig();

  assert.deepEqual(first, DEFAULT_CONFIG);
  assert.deepEqual(second, DEFAULT_CONFIG);
  assert.notStrictEqual(first, second);
  assert.notStrictEqual(first.appearance, second.appearance);
  assert.notStrictEqual(first.appearance.blur, second.appearance.blur);
  assert.notStrictEqual(first.center, second.center);

  first.appearance.blur.amount = 0;
  first.center.widget = "none";
  assert.deepEqual(second, DEFAULT_CONFIG);
});

test("classifies absent and empty input without implying migration", () => {
  for (const raw of [undefined, null, "", "   "]) {
    assert.deepEqual(Config.inspect(raw), {
      config: DEFAULT_CONFIG,
      format: "empty",
      supported: true,
      issues: [],
    });
  }
});

test("classifies malformed JSON and non-object roots as invalid", () => {
  for (const raw of ["{", "null", "true", "1", "[]", [], true, 1]) {
    const result = Config.inspect(raw);
    assert.deepEqual(result.config, DEFAULT_CONFIG);
    assert.equal(result.format, "invalid");
    assert.equal(result.supported, true);
    assert.deepEqual(result.issues, ["$"]);
  }
});

test("normalizes a complete valid legacy config into v2 in memory", () => {
  const result = Config.inspect({
    backgroundMode: "custom",
    backgroundPath: " /tmp/wall.jpg ",
    fixedPreset: "celestial-torii",
  });

  assert.equal(result.format, "legacy");
  assert.equal(result.supported, true);
  assert.deepEqual(result.issues, []);
  assert.deepEqual(result.config, {
    ...DEFAULT_CONFIG,
    backgroundMode: "custom",
    backgroundPath: "/tmp/wall.jpg",
    fixedPreset: "celestial-torii",
  });
});

test("normalizes partial and empty legacy objects with compatible defaults", () => {
  assert.deepEqual(Config.normalize({}), DEFAULT_CONFIG);
  assert.deepEqual(Config.normalize({ backgroundMode: "current" }), {
    ...DEFAULT_CONFIG,
    backgroundMode: "current",
  });
  assert.deepEqual(Config.normalize({
    backgroundMode: "fixed",
    fixedPreset: "moonlit-mountain",
  }), {
    ...DEFAULT_CONFIG,
    fixedPreset: "moonlit-mountain",
  });
});

test("keeps the v1.4 fallback for an invalid legacy mode", () => {
  const result = Config.inspect({ backgroundMode: "NOPE", fixedPreset: "celestial-torii" });
  assert.deepEqual(result.config, DEFAULT_CONFIG);
  assert.equal(result.format, "legacy");
  assert.deepEqual(result.issues, ["backgroundMode"]);
});

test("keeps the v1.4 fallback for an invalid legacy preset", () => {
  const result = Config.inspect({
    backgroundMode: "current",
    fixedPreset: "unknown-preset",
  });
  assert.equal(result.config.backgroundMode, "current");
  assert.equal(result.config.fixedPreset, DEFAULT_PRESET);
  assert.deepEqual(result.issues, ["fixedPreset"]);
});

test("normalizes every valid legacy mode and fixed preset", () => {
  for (const mode of ["fixed", "current", "custom"]) {
    for (const preset of PRESETS) {
      const config = Config.normalize({
        backgroundMode: mode,
        backgroundPath: mode === "custom" ? "/tmp/wall.jpg" : "/ignored.jpg",
        fixedPreset: preset.id,
      });
      assert.equal(config.backgroundMode, mode);
      assert.equal(config.backgroundPath, mode === "custom" ? "/tmp/wall.jpg" : "");
      assert.equal(config.fixedPreset, preset.id);
      assert.deepEqual(config.appearance, DEFAULT_CONFIG.appearance);
      assert.deepEqual(config.center, DEFAULT_CONFIG.center);
    }
  }
});

test("accepts schemaVersion 2 and JSON integer-equivalent 2.0", () => {
  const decimalJson = JSON.stringify(validV2()).replace('"schemaVersion":2', '"schemaVersion":2.0');
  for (const raw of [validV2(), decimalJson]) {
    const result = Config.inspect(raw);
    assert.equal(result.format, "v2");
    assert.equal(result.supported, true);
    assert.deepEqual(result.issues, []);
    assert.deepEqual(result.config, DEFAULT_CONFIG);
  }
});

test("rejects every present schema value other than integer 2", () => {
  for (const schemaVersion of [1, 3, -1, "2", true, null, 2.01]) {
    const input = validV2();
    input.schemaVersion = schemaVersion;
    const result = Config.inspect(input);
    assert.equal(result.format, "unsupported");
    assert.equal(result.supported, false);
    assert.deepEqual(result.issues, ["schemaVersion"]);
    assert.deepEqual(result.config, DEFAULT_CONFIG);
  }
});

test("defaults an invalid appearance object without disturbing legacy fields", () => {
  for (const appearance of [null, [], true, "appearance"]) {
    const input = validV2();
    input.backgroundMode = "current";
    input.fixedPreset = "moonlit-mountain";
    input.appearance = appearance;
    const result = Config.inspect(input);
    assert.equal(result.format, "v2");
    assert.deepEqual(result.config.appearance, DEFAULT_CONFIG.appearance);
    assert.equal(result.config.backgroundMode, "current");
    assert.equal(result.config.fixedPreset, "moonlit-mountain");
    assert.deepEqual(result.issues, ["appearance"]);
  }
});

test("defaults invalid blur and overlay subtrees independently", () => {
  for (const value of [null, [], false, "invalid"]) {
    const blurInput = validV2();
    blurInput.appearance.blur = value;
    blurInput.appearance.overlay.opacity = 0.2;
    const blurResult = Config.inspect(blurInput);
    assert.deepEqual(blurResult.config.appearance.blur, DEFAULT_CONFIG.appearance.blur);
    assert.equal(blurResult.config.appearance.overlay.opacity, 0.2);
    assert.deepEqual(blurResult.issues, ["appearance.blur"]);

    const overlayInput = validV2();
    overlayInput.appearance.overlay = value;
    overlayInput.appearance.blur.amount = 0.2;
    const overlayResult = Config.inspect(overlayInput);
    assert.deepEqual(overlayResult.config.appearance.overlay, DEFAULT_CONFIG.appearance.overlay);
    assert.equal(overlayResult.config.appearance.blur.amount, 0.2);
    assert.deepEqual(overlayResult.issues, ["appearance.overlay"]);
  }
});

test("defaults invalid center objects without disturbing appearance", () => {
  for (const center of [null, [], false, "invalid"]) {
    const input = validV2();
    input.appearance.fit = "contain";
    input.center = center;
    const result = Config.inspect(input);
    assert.deepEqual(result.config.center, DEFAULT_CONFIG.center);
    assert.equal(result.config.appearance.fit, "contain");
    assert.deepEqual(result.issues, ["center"]);
  }
});

test("uses subtree defaults when nested structures are absent", () => {
  const noAppearance = validV2();
  delete noAppearance.appearance;
  const noAppearanceResult = Config.inspect(noAppearance);
  assert.deepEqual(noAppearanceResult.config.appearance, DEFAULT_CONFIG.appearance);
  assert.deepEqual(noAppearanceResult.issues, ["appearance"]);
  const noBlur = validV2();
  delete noBlur.appearance.blur;
  const noBlurResult = Config.inspect(noBlur);
  assert.deepEqual(noBlurResult.config.appearance.blur, DEFAULT_CONFIG.appearance.blur);
  assert.deepEqual(noBlurResult.issues, ["appearance.blur"]);
  const noOverlay = validV2();
  delete noOverlay.appearance.overlay;
  const noOverlayResult = Config.inspect(noOverlay);
  assert.deepEqual(noOverlayResult.config.appearance.overlay, DEFAULT_CONFIG.appearance.overlay);
  assert.deepEqual(noOverlayResult.issues, ["appearance.overlay"]);
  const noCenter = validV2();
  delete noCenter.center;
  const noCenterResult = Config.inspect(noCenter);
  assert.deepEqual(noCenterResult.config.center, DEFAULT_CONFIG.center);
  assert.deepEqual(noCenterResult.issues, ["center"]);
});

test("diagnoses every missing required top-level v2 field", () => {
  const result = Config.inspect({ schemaVersion: 2 });

  assert.deepEqual(result.config, DEFAULT_CONFIG);
  assert.equal(result.format, "v2");
  assert.equal(result.supported, true);
  assert.deepEqual(result.issues, [
    "backgroundMode",
    "backgroundPath",
    "fixedPreset",
    "appearance",
    "center",
  ]);
});

test("normalizes every allowed fit, position, and center widget", () => {
  for (const fit of FITS) {
    const input = validV2();
    input.appearance.fit = fit;
    assert.equal(Config.normalize(input).appearance.fit, fit);
  }
  for (const position of POSITIONS) {
    const input = validV2();
    input.appearance.position = position;
    assert.equal(Config.normalize(input).appearance.position, position);
  }
  for (const widget of WIDGETS) {
    const input = validV2();
    input.center.widget = widget;
    assert.equal(Config.normalize(input).center.widget, widget);
  }
});

test("defaults invalid enum values without coercion", () => {
  const invalidValues = ["", "COVER", "unknown", 1, true, null, [], {}];
  for (const value of invalidValues) {
    const fitInput = validV2();
    fitInput.appearance.fit = value;
    const fitResult = Config.inspect(fitInput);
    assert.equal(fitResult.config.appearance.fit, "cover");
    assert.ok(fitResult.issues.includes("appearance.fit"));
    const positionInput = validV2();
    positionInput.appearance.position = value;
    const positionResult = Config.inspect(positionInput);
    assert.equal(positionResult.config.appearance.position, "center");
    assert.ok(positionResult.issues.includes("appearance.position"));
    const widgetInput = validV2();
    widgetInput.center.widget = value;
    const widgetResult = Config.inspect(widgetInput);
    assert.equal(widgetResult.config.center.widget, "clock");
    assert.ok(widgetResult.issues.includes("center.widget"));
  }
});

test("defaults noncanonical v2 fixed preset strings", () => {
  const input = validV2();
  input.fixedPreset = " moonlit-mountain ";
  const result = Config.inspect(input);

  assert.equal(result.config.fixedPreset, DEFAULT_PRESET);
  assert.ok(result.issues.includes("fixedPreset"));
});

test("preserves valid numeric boundary and midpoint values", () => {
  for (const value of [0, 0.5, 1]) {
    const input = validV2();
    input.appearance.blur.amount = value;
    input.appearance.overlay.opacity = value;
    const config = Config.normalize(input);
    assert.equal(config.appearance.blur.amount, value);
    assert.equal(config.appearance.overlay.opacity, value);
  }
});

test("defaults invalid numeric values without clamping or coercion", () => {
  const invalidValues = [-0.01, 1.01, NaN, Infinity, -Infinity, "0.5", null, true, false, {}, []];
  for (const value of invalidValues) {
    const blurInput = validV2();
    blurInput.appearance.blur.amount = value;
    const blurResult = Config.inspect(blurInput);
    assert.equal(blurResult.config.appearance.blur.amount, 0.46);
    assert.ok(blurResult.issues.includes("appearance.blur.amount"));
    const overlayInput = validV2();
    overlayInput.appearance.overlay.opacity = value;
    const overlayResult = Config.inspect(overlayInput);
    assert.equal(overlayResult.config.appearance.overlay.opacity, 0.44);
    assert.ok(overlayResult.issues.includes("appearance.overlay.opacity"));
  }
});

test("preserves real boolean values", () => {
  for (const value of [true, false]) {
    const input = validV2();
    input.appearance.blur.enabled = value;
    input.appearance.overlay.enabled = value;
    const config = Config.normalize(input);
    assert.equal(config.appearance.blur.enabled, value);
    assert.equal(config.appearance.overlay.enabled, value);
  }
});

test("defaults invalid boolean values without coercion", () => {
  for (const value of [0, 1, "true", "false", null, [], {}]) {
    const blurInput = validV2();
    blurInput.appearance.blur.enabled = value;
    const blurResult = Config.inspect(blurInput);
    assert.equal(blurResult.config.appearance.blur.enabled, true);
    assert.ok(blurResult.issues.includes("appearance.blur.enabled"));
    const overlayInput = validV2();
    overlayInput.appearance.overlay.enabled = value;
    const overlayResult = Config.inspect(overlayInput);
    assert.equal(overlayResult.config.appearance.overlay.enabled, true);
    assert.ok(overlayResult.issues.includes("appearance.overlay.enabled"));
  }
});

test("ignores unknown fields instead of retaining them", () => {
  const input = validV2();
  input.unknownTopLevel = "ignored";
  input.appearance.zoom = 4;
  input.center.animation = "subtle";
  input.widgets = ["clock"];
  input.userPresets = [];
  assert.deepEqual(Config.normalize(input), DEFAULT_CONFIG);
});

test("does not mutate object input or share its nested references", () => {
  const input = validV2();
  input.backgroundMode = "custom";
  input.backgroundPath = " /tmp/wall.jpg ";
  input.extra = { keep: true };
  const before = clone(input);
  const result = Config.inspect(input);
  assert.deepEqual(input, before);
  assert.notStrictEqual(result.config, input);
  assert.notStrictEqual(result.config.appearance, input.appearance);
  assert.notStrictEqual(result.config.appearance.blur, input.appearance.blur);
  assert.notStrictEqual(result.config.center, input.center);
});

test("strict validation accepts a fully valid v2 draft", () => {
  const input = validV2();
  input.backgroundMode = "custom";
  input.backgroundPath = " /tmp/lock.webp ";
  input.fixedPreset = "synthwave-torii-sunset";
  input.appearance.fit = "contain";
  input.appearance.position = "bottom-right";
  input.appearance.blur.enabled = false;
  input.appearance.blur.amount = 0;
  input.appearance.overlay.enabled = false;
  input.appearance.overlay.opacity = 1;
  input.center.widget = "animated-lock";
  const result = Config.validateDraft(input);
  assert.equal(result.valid, true);
  assert.equal(result.error, "");
  assert.deepEqual(result.config, { ...input, backgroundPath: "/tmp/lock.webp" });
});

test("strict validation rejects schema-less legacy drafts", () => {
  const result = Config.validateDraft({
    backgroundMode: "current",
    backgroundPath: "/ignored.jpg",
    fixedPreset: "moonlit-mountain",
  });
  assert.equal(result.valid, false);
  assert.equal(result.config, null);
  assert.match(result.error, /schema/i);
});

test("strict validation rejects invalid enums and nested structures", () => {
  const mutations = [
    (input) => { delete input.backgroundPath; },
    (input) => { input.backgroundMode = "FIXED"; },
    (input) => { input.appearance = []; },
    (input) => { input.appearance.fit = "COVER"; },
    (input) => { input.appearance.position = "middle"; },
    (input) => { input.appearance.blur = null; },
    (input) => { input.appearance.overlay = []; },
    (input) => { input.center = null; },
    (input) => { input.center.widget = "lock"; },
  ];
  for (const mutate of mutations) {
    const input = validV2();
    mutate(input);
    const result = Config.validateDraft(input);
    assert.equal(result.valid, false);
    assert.equal(result.config, null);
  }
});

test("strict validation rejects invalid numeric and boolean values", () => {
  const mutations = [
    (input) => { input.appearance.blur.enabled = 1; },
    (input) => { input.appearance.overlay.enabled = "false"; },
    (input) => { input.appearance.blur.amount = -0.01; },
    (input) => { input.appearance.blur.amount = NaN; },
    (input) => { input.appearance.overlay.opacity = 1.01; },
    (input) => { input.appearance.overlay.opacity = "0.5"; },
  ];
  for (const mutate of mutations) {
    const input = validV2();
    mutate(input);
    const result = Config.validateDraft(input);
    assert.equal(result.valid, false);
    assert.equal(result.config, null);
  }
});

test("strict validation rejects unsupported schema values", () => {
  for (const schemaVersion of [1, 3, -1, "2", true, null]) {
    const input = validV2();
    input.schemaVersion = schemaVersion;
    const result = Config.validateDraft(input);
    assert.equal(result.valid, false);
    assert.equal(result.config, null);
    assert.match(result.error, /schema/i);
  }
});

test("strict validation accepts only trimmed absolute control-free custom paths", () => {
  const valid = Config.validateDraft({
    ...validV2(),
    backgroundMode: "custom",
    backgroundPath: " /tmp/lock screen.webp ",
  });
  assert.equal(valid.valid, true);
  assert.equal(valid.config.backgroundPath, "/tmp/lock screen.webp");

  for (const backgroundPath of ["", "   ", "Pictures/lock.jpg", "file:///tmp/lock.jpg", "/tmp/lock\n.jpg", 12, null]) {
    const input = validV2();
    input.backgroundMode = "custom";
    input.backgroundPath = backgroundPath;
    const result = Config.validateDraft(input);
    assert.equal(result.valid, false);
    assert.equal(result.config, null);
    assert.match(result.error, /path|absolute|control/i);
  }
});

test("strict validation canonicalizes fixed and current paths to empty", () => {
  for (const backgroundMode of ["fixed", "current"]) {
    const input = validV2();
    input.backgroundMode = backgroundMode;
    input.backgroundPath = "/ignored.jpg";
    const result = Config.validateDraft(input);
    assert.equal(result.valid, true);
    assert.equal(result.config.backgroundPath, "");
  }
});

test("strict validation rejects invalid fixed presets", () => {
  for (const fixedPreset of ["", "UNKNOWN", " moonlit-mountain ", 1, true, null, [], {}]) {
    const input = validV2();
    input.fixedPreset = fixedPreset;
    const result = Config.validateDraft(input);
    assert.equal(result.valid, false);
    assert.equal(result.config, null);
    assert.match(result.error, /preset/i);
  }
});

test("canonical serialization emits exact v2 JSON and a final newline", () => {
  const input = validV2();
  input.backgroundMode = "custom";
  input.backgroundPath = " /tmp/wall.jpg ";
  input.fixedPreset = "celestial-torii";
  input.appearance.fit = "contain";
  input.appearance.position = "top-left";
  input.appearance.blur.enabled = false;
  input.appearance.blur.amount = 0.5;
  input.appearance.overlay.enabled = true;
  input.appearance.overlay.opacity = 0;
  input.center.widget = "arc-clock";

  assert.equal(Config.serialize(input), `{
  "schemaVersion": 2,
  "backgroundMode": "custom",
  "backgroundPath": "/tmp/wall.jpg",
  "fixedPreset": "celestial-torii",
  "appearance": {
    "fit": "contain",
    "position": "top-left",
    "blur": {
      "enabled": false,
      "amount": 0.5
    },
    "overlay": {
      "enabled": true,
      "opacity": 0
    }
  },
  "center": {
    "widget": "arc-clock"
  }
}
`);
});

test("serialization refuses schema-less legacy drafts", () => {
  assert.throws(() => Config.serialize({
    backgroundMode: "fixed",
    backgroundPath: "/ignored.jpg",
    fixedPreset: DEFAULT_PRESET,
  }), /schema/i);
});

test("round-trips canonical v2 config through serialize and normalize", () => {
  const input = validV2();
  input.backgroundMode = "custom";
  input.backgroundPath = "/tmp/wall.jpg";
  input.appearance.position = "right";
  input.center.widget = "none";
  assert.deepEqual(Config.normalize(Config.serialize(input)), input);
});

test("serialize refuses invalid and unsupported drafts", () => {
  const invalid = validV2();
  invalid.appearance.blur.amount = 2;
  assert.throws(() => Config.serialize(invalid), /blur/i);
  const unsupported = validV2();
  unsupported.schemaVersion = 3;
  assert.throws(() => Config.serialize(unsupported), /schema/i);
});

test("compares complete canonical configs", () => {
  const base = validV2();
  const sameWithUnknown = validV2();
  sameWithUnknown.unknown = true;
  assert.equal(Config.sameConfig(base, sameWithUnknown), true);
  const differentBlur = validV2();
  differentBlur.appearance.blur.amount = 0.2;
  assert.equal(Config.sameConfig(base, differentBlur), false);
  assert.equal(Config.sameConfig(
    { backgroundMode: "fixed", backgroundPath: "", fixedPreset: DEFAULT_PRESET },
    base,
  ), false);
});

test("resolves primary source for fixed, current, and custom v2 or legacy config", () => {
  assert.equal(Config.primarySourceFor({ backgroundMode: "fixed", fixedPreset: "moonlit-mountain" }, "/state/current.jpg"), "assets/wallpapers/moonlit-mountain.png");
  assert.equal(Config.primarySourceFor({ ...validV2(), backgroundMode: "current" }, "/state/current.jpg"), "/state/current.jpg");
  assert.equal(Config.primarySourceFor({ ...validV2(), backgroundMode: "custom", backgroundPath: "/custom/lock.jpg" }, "/state/current.jpg"), "/custom/lock.jpg");
  assert.equal(Config.primarySourceFor({ ...validV2(), backgroundMode: "custom", backgroundPath: "relative.jpg" }, "/state/current.jpg"), "");
});
