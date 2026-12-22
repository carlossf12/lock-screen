const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

// Structural namespace checks, not a claim that the host Settings panel was
// rendered. Qt 6.12 UI smoke/regression coverage runs separately with QtTest.
for (const file of ['Service.qml', 'Settings.qml']) {
  test(`${file} qualifies the Omarchy palette instead of QtQuick Color`, () => {
    const source = fs.readFileSync(path.join(__dirname, '..', file), 'utf8');
    assert.match(source, /^import qs\.Commons as Commons$/m);
    assert.doesNotMatch(source, /(?<![\w.])Color\./);
    assert.match(source, /Commons\.Color\.background/);
  });
}

test('Settings retains the unqualified Commons import used by Style', () => {
  const source = fs.readFileSync(path.join(__dirname, '..', 'Settings.qml'), 'utf8');
  assert.equal(/^import qs\.Commons$/m.test(source), true,
    'Adding the palette alias must not remove the existing Style/Util import');
});
