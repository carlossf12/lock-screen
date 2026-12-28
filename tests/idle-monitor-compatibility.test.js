// Evaluate actual QML handler bodies with simulated timers, never live PAM or a lock.
const test = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const { objectBody, makeHarness } = require('./helpers/service-harness');

function handlerBody(objectId, signal) {
  const source = objectBody(objectId);
  const match = new RegExp(signal + ':\\s*\\{').exec(source);
  assert.ok(match, `missing ${objectId}.${signal}`);
  const open = match.index + match[0].lastIndexOf('{');
  let depth = 1, quote = '', comment = '';
  for (let i = open + 1; i < source.length; i++) {
    const c = source[i], next = source[i + 1];
    if (comment === '//') { if (c === '\n') comment = ''; continue; }
    if (comment === '/*') { if (c === '*' && next === '/') { comment = ''; i++; } continue; }
    if (quote) { if (c === '\\') i++; else if (c === quote) quote = ''; continue; }
    if (c === '/' && (next === '/' || next === '*')) { comment = c + next; i++; continue; }
    if (c === '"' || c === "'" || c === '`') { quote = c; continue; }
    if (c === '{') depth++;
    if (c === '}' && --depth === 0) return source.slice(open + 1, i);
  }
  throw new Error('unclosed handler');
}
function fire(h, objectId, signal, idle) {
  Object.assign(h.scope, { isIdle: idle, lockIdleMonitor: { isIdle: idle },
    armedAt: h.scope.idleBlankTimer.armedAt, interval: h.scope.idleBlankTimer.interval,
    resumeMs: h.scope.idleBlankTimer.resumeMs });
  vm.runInNewContext('(function(){' + handlerBody(objectId, signal) + '\n})()', h.scope);
}
function harness(properties = {}) {
  const h = makeHarness({ lockRequested: true, fingerprintConfigured: true, ...properties }, { exerciseWake: true });
  h.scope.idleBlankTimer.armedAt = 95000;
  h.scope.idleBlankTimer.interval = 5000;
  return h;
}

test('expired timer never blanks during activity, but blanks when idle', () => {
  const active = harness(); fire(active, 'idleBlankTimer', 'onTriggered', false);
  assert.equal(active.scope.blankProcess.running, false);
  assert.equal(active.root.fingerprintPaused, false);
  const idle = harness(); fire(idle, 'idleBlankTimer', 'onTriggered', true);
  assert.equal(idle.scope.blankProcess.running, true);
  assert.equal(idle.root.fingerprintPaused, true);
});
test('active transition wakes and rearms a paused configured reader', () => {
  const h = harness({ fingerprintPaused: true, fingerprintRetryDueMs: 99000 });
  fire(h, 'lockIdleMonitor', 'onIsIdleChanged', false);
  assert.equal(h.scope.wakeProcess.running, true);
  assert.equal(h.root.fingerprintPaused, false);
  assert.equal(h.scope.fingerprintRetryTimer.running, true);
  assert.equal(h.scope.idleBlankTimer.running, true);
  assert.equal(h.root.lockRequested, true);
});
test('unconfigured reader has no retry, but pending discovery is nudged', () => {
  const h = harness({ fingerprintPaused: true, fingerprintConfigured: false });
  h.scope.fingerprintRecheckTimer.running = true;
  h.scope.fingerprintRecheckTimer.interval = 5000;
  fire(h, 'lockIdleMonitor', 'onIsIdleChanged', false);
  assert.equal(h.root.fingerprintPaused, false);
  assert.equal(h.scope.fingerprintRetryTimer.running, false);
  assert.equal(h.scope.fingerprintRecheckTimer.interval, 250);
});
test('idle and timer do not blank during password authentication', () => {
  const h = harness({ authenticatingPassword: true });
  fire(h, 'idleBlankTimer', 'onTriggered', true);
  fire(h, 'lockIdleMonitor', 'onIsIdleChanged', true);
  assert.equal(h.scope.blankProcess.running, false);
});
test('unlocked and unpaused activity never invokes wake', () => {
  for (const props of [{ lockRequested: false, fingerprintPaused: true }, { fingerprintPaused: false }]) {
    const h = harness(props); fire(h, 'lockIdleMonitor', 'onIsIdleChanged', false);
    assert.equal(h.scope.wakeProcess.running, false);
  }
});
test('rapid idle to active transitions blank and resume without losing lock', () => {
  const h = harness(); fire(h, 'lockIdleMonitor', 'onIsIdleChanged', true);
  assert.equal(h.root.fingerprintPaused, true);
  fire(h, 'lockIdleMonitor', 'onIsIdleChanged', false);
  assert.equal(h.root.fingerprintPaused, false);
  assert.equal(h.scope.wakeProcess.running, true);
  assert.equal(h.root.lockRequested, true);
});
test('simulated clock jump retains the 15 second resume protection', () => {
  const h = harness(); h.scope.idleBlankTimer.armedAt = 90000;
  fire(h, 'idleBlankTimer', 'onTriggered', false);
  assert.equal(h.scope.blankProcess.running, false);
  assert.equal(h.scope.idleBlankTimer.interval, 15000);
  assert.equal(h.scope.idleBlankTimer.running, true);
});
