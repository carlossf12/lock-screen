const test = require('node:test');
const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { source, objectBody, makeHarness } = require('./helpers/service-harness');

test('Service outside the wallpaper and approved idle exceptions matches official 4.6.1-1', () => {
  let service = fs.readFileSync(path.join(__dirname, '../Service.qml'), 'utf8');
  const guard = '      if (!lockIdleMonitor.isIdle) return\n';
  const active = '      if (!root.lockRequested) return\n' +
    '      if (isIdle) {\n' +
    '        if (!root.authenticatingPassword && !idleBlankTimer.running) root.runBlank()\n' +
    '      } else if (root.fingerprintPaused) {\n' +
    '        root.runWake()\n' +
    '      }';
  assert.equal(service.split(guard).length, 2, 'exactly one idle guard');
  assert.equal(service.split(active).length, 2, 'exactly one active transition');
  service = service.replace(guard, '').replace(active,
    '      if (isIdle && root.lockRequested && !root.authenticatingPassword && !idleBlankTimer.running) root.runBlank()');
  const bytes = Buffer.from(service);
  const start = bytes.indexOf('  // Third-party lock clones cannot access');
  const end = bytes.indexOf('  Timer {\n    id: fingerprintRetryTimer', start);
  assert.ok(start >= 0 && end > start, 'wallpaper exception boundaries must exist');
  assert.equal(createHash('sha256').update(Buffer.concat([bytes.subarray(0, start), bytes.subarray(end)])).digest('hex'),
    '965132b4c45db8972df38ff8fe2fd40ad2cfcf1670dc73bd18db6804404af472');
});

const states = [
  [false, false, false, false], [true, false, false, true],
  [false, true, false, true], [false, false, true, true],
  [true, true, false, true], [true, false, true, true],
  [false, true, true, true], [true, true, true, true]
];
for (const [requested, physical, secure, expected] of states) {
  test(`fresh state and IPC for request=${requested}, physical=${physical}, secure=${secure}`, () => {
    const h = makeHarness({ lockRequested: requested, locked: !expected });
    h.sessionLock.locked = physical;
    h.sessionLock.secure = secure;
    assert.equal(typeof h.root.currentlyLocked, 'function');
    assert.equal(h.root.currentlyLocked(), expected);
    assert.equal(h.root.isLocked(), expected ? 'true' : 'false');
    assert.equal(JSON.parse(h.root.status()).locked, expected);
  });
}

test('stale true binding cannot omit the next lock request', () => {
  const h = makeHarness({ locked: true });
  assert.equal(h.root.lock(), 'ok');
  assert.deepEqual(h.calls, ['begin']);
});
for (const flag of ['lockRequested', 'physical', 'secure']) {
  test(`a real ${flag} state prevents duplicate beginLock despite stale false`, () => {
    const h = makeHarness({ locked: false });
    if (flag === 'physical') h.sessionLock.locked = true;
    else if (flag === 'secure') h.sessionLock.secure = true;
    else h.root.lockRequested = true;
    h.calls.length = 0;
    assert.equal(h.root.lock(), 'ok');
    assert.deepEqual(h.calls, []);
  });
}
test('fresh lock IPC propagates missing PAM and failed beginLock', () => {
  const h = makeHarness({ passwordPamConfigured: false });
  assert.equal(h.root.lock(), 'missing-pam');
  assert.deepEqual(h.calls, []);
  h.root.passwordPamConfigured = true;
  h.root.beginResult = false;
  assert.equal(h.root.lock(), 'failed');
});
test('status ignores a stale true aggregate while all components are false', () => {
  const h = makeHarness({ locked: true });
  assert.equal(h.root.isLocked(), 'false');
  assert.equal(JSON.parse(h.root.status()).locked, false);
});

test('finishUnlock does nothing with no real request or lock despite stale true', () => {
  const h = makeHarness({ locked: true });
  h.root.finishUnlock();
  assert.deepEqual(h.calls, []);
});
test('finishUnlock resets auth and tears down in the established order', () => {
  const h = makeHarness({ lockRequested: true, pendingSessionLock: true,
    enteredPassword: 'synthetic', pendingPassword: 'synthetic',
    authenticatingPassword: true, fingerprintAuthenticating: true,
    failureMessage: 'synthetic failure', failedAttempts: 2 });
  h.sessionLock.locked = true;
  h.scope.passwordPam.active = h.scope.fingerprintPam.active = true;
  h.calls.length = 0;
  h.root.finishUnlock();
  assert.deepEqual(h.calls, ['request=false', 'pending=false', 'stabilize.stop',
    'retry.stop', 'reset', 'fingerprintRecheck.stop', 'fingerprint.stop',
    'fingerprintReach.stop', 'fingerprintResume.stop', 'password.abort',
    'fingerprint.abort', 'blank.stop', 'session.locked=false', 'unlocked', 'wake']);
  assert.equal(h.root.enteredPassword, '');
  assert.equal(h.root.pendingPassword, '');
  assert.equal(h.root.authenticatingPassword, false);
  assert.equal(h.root.fingerprintAuthenticating, false);
  assert.equal(h.root.failureMessage, '');
  assert.equal(h.root.failedAttempts, 0);
});
test('physical lock permits teardown even if the derived aggregate is stale false', () => {
  const h = makeHarness();
  h.sessionLock.locked = true;
  h.calls.length = 0;
  h.root.finishUnlock();
  assert.equal(h.sessionLock.locked, false);
  assert.ok(h.calls.includes('unlocked'));
});

test('password success alone without a pending request never unlocks', () => {
  const h = makeHarness();
  h.passwordComplete(0);
  assert.deepEqual(h.calls, []);
});
test('password failure preserves the lock, clears pending data and enables retry', () => {
  const h = makeHarness({ lockRequested: true, authenticatingPassword: true, pendingPassword: 'synthetic' });
  h.sessionLock.locked = true;
  h.calls.length = 0;
  h.passwordComplete(1);
  assert.equal(h.sessionLock.locked, true);
  assert.equal(h.root.lockRequested, true);
  assert.equal(h.root.authenticatingPassword, false);
  assert.equal(h.root.pendingPassword, '');
  assert.equal(h.root.failedAttempts, 1);
  h.root.submitPassword('synthetic retry');
  assert.equal(h.root.authenticatingPassword, true);
  assert.ok(h.calls.includes('password.start'));
  assert.ok(!h.calls.includes('unlocked'));
});
test('successful password completion uses immediate production teardown', () => {
  const h = makeHarness({ lockRequested: true, authenticatingPassword: true });
  h.sessionLock.locked = true;
  h.passwordComplete(0);
  assert.equal(h.sessionLock.locked, false);
  assert.equal(h.root.lockRequested, false);
  assert.ok(h.calls.includes('unlocked'));
  assert.equal(h.deferred.length, 0);
});
test('PAM start/error paths never manufacture success', () => {
  const h = makeHarness({ lockRequested: true });
  h.scope.passwordPam.startResult = false;
  h.root.submitPassword('synthetic');
  assert.equal(h.root.authenticatingPassword, false);
  assert.equal(h.root.failedAttempts, 1);
  h.passwordError(1);
  assert.equal(h.root.failedAttempts, 1);
  assert.ok(!h.calls.includes('unlocked'));
});
test('fingerprint configuration and non-success cannot unlock; real success with request can', () => {
  const h = makeHarness({ fingerprintConfigured: true });
  h.root.handleFingerprintFinished(0);
  assert.ok(!h.calls.includes('unlocked'));
  h.root.lockRequested = true;
  h.sessionLock.locked = true;
  h.root.fingerprintAuthenticating = true;
  h.root.handleFingerprintFinished(1);
  assert.equal(h.sessionLock.locked, true);
  assert.ok(h.calls.includes('fingerprint.restart'));
  h.root.handleFingerprintFinished(0);
  assert.equal(h.sessionLock.locked, false);
});

test('password onError and onCompleted settle once, clear request data, and allow retry', () => {
  const h = makeHarness({ lockRequested: true });
  h.sessionLock.locked = true;
  h.root.submitPassword('synthetic attempt');
  h.passwordError(1);
  h.passwordComplete(1);
  assert.equal(h.root.failedAttempts, 1);
  assert.equal(h.root.pendingPassword, '');
  assert.equal(h.root.authenticatingPassword, false);
  assert.equal(h.sessionLock.locked, true);
  h.scope.passwordPam.active = false;
  h.root.submitPassword('synthetic retry');
  assert.equal(h.root.pendingPassword, 'synthetic retry');
  h.passwordComplete(0);
  assert.equal(h.sessionLock.locked, false);
  assert.equal(h.root.pendingPassword, '');
  assert.equal(h.calls.filter(call => call === 'unlocked').length, 1);
});

test('late password and fingerprint callbacks after unlock have no effect', () => {
  const h = makeHarness({ lockRequested: true, authenticatingPassword: true, pendingPassword: 'synthetic' });
  h.sessionLock.locked = true;
  h.passwordComplete(0);
  h.calls.length = 0;
  h.passwordError(1);
  h.passwordComplete(1);
  h.passwordComplete(0);
  h.root.handleFingerprintFinished(0);
  assert.deepEqual(h.calls, []);
  assert.equal(h.root.pendingPassword, '');
  assert.equal(h.root.failedAttempts, 0);
  assert.equal(h.root.currentlyLocked(), false);
});

test('password completion without an active lock clears a pending attempt', () => {
  const h = makeHarness({ authenticatingPassword: true, pendingPassword: 'synthetic' });
  h.passwordComplete(0);
  assert.equal(h.root.pendingPassword, '');
  assert.equal(h.root.authenticatingPassword, false);
  assert.deepEqual(h.calls, []);
});

test('host callback publishes actual lock or stranded state and clears on teardown', () => {
  const published = [];
  const h = makeHarness({ locked: true, publishSessionLocked: value => published.push(value) });
  h.root.syncSessionLocked();
  h.root.strandedLock = true;
  h.root.syncSessionLocked();
  h.root.strandedLock = false;
  h.root.lockRequested = true;
  h.sessionLock.locked = true;
  h.root.syncSessionLocked();
  h.root.finishUnlock();
  assert.deepEqual(published, [false, true, true, false]);
  for (const watched of ['SessionLocked', 'LockRequested', 'PublishSessionLocked']) {
    assert.match(source, new RegExp('on' + watched + 'Changed:\\s*syncSessionLocked\\(\\)'));
  }
});

test('lock IPC requests sleep tracking only when a lock already exists and fingerprints are paused', () => {
  const h = makeHarness({ lockRequested: true, fingerprintPaused: true }, { exerciseWake: true });
  assert.equal(h.root.lock(), 'ok');
  assert.equal(h.scope.fingerprintResumeTimer.running, true);
  assert.equal(h.scope.fingerprintResumeTimer.ticksLeft, 20);
  assert.equal(h.calls.includes('begin'), false);
});

test('lid wake IPC leaves an unlocked session alone and resumes a paused lock after sleep', () => {
  const h = makeHarness({ fingerprintConfigured: true }, { exerciseWake: true });
  assert.equal(h.root.wake(), 'unlocked');
  assert.equal(h.scope.wakeProcess.running, false);
  h.root.lockRequested = true;
  h.root.fingerprintUnreachedStreak = 4;
  h.root.runBlank();
  h.root.lock();
  h.setNow(105000);
  assert.equal(h.root.wake(), 'ok');
  assert.equal(h.scope.wakeProcess.running, true);
  assert.equal(h.scope.idleBlankTimer.interval, 15000);
  assert.equal(h.root.fingerprintPaused, false);
  assert.equal(h.root.fingerprintUnreachedStreak, 0);
  assert.equal(h.scope.fingerprintRetryTimer.interval, 250);
  assert.equal(h.root.lockRequested, true);
  assert.equal(h.calls.includes('unlocked'), false);
});

test('screen arrival resumes polling and a repeated notification keeps its retry', () => {
  const h = makeHarness({ fingerprintConfigured: true, lockRequested: true }, { exerciseWake: true });
  h.root.armFingerprintRetry(4000);
  h.root.runBlank();
  h.setNow(101000);
  h.setScreenCount(3);
  h.root.onScreensChanged();
  assert.equal(h.root.knownScreenCount, 3);
  assert.equal(h.root.fingerprintPaused, false);
  assert.equal(h.scope.fingerprintRetryTimer.interval, 3000);
  assert.equal(h.scope.idleBlankTimer.running, true);
  h.calls.length = 0;
  h.root.onScreensChanged();
  assert.equal(h.calls.includes('fingerprint.restart'), false);
});

test('fingerprint probe preserves enrollment on a transport error and paces unknown retries', () => {
  const h = makeHarness({ lockRequested: true });
  h.root.applyFingerprintProbe('transport error');
  assert.equal(h.root.fingerprintProbeStreak, 1);
  assert.equal(h.scope.fingerprintRecheckTimer.interval, 1000);
  h.root.fingerprintConfigured = true;
  h.root.applyFingerprintProbe('transport error');
  assert.equal(h.root.fingerprintConfigured, true);
  h.root.applyFingerprintProbe('no');
  assert.equal(h.root.fingerprintConfigured, false);
  assert.equal(h.scope.fingerprintRecheckTimer.running, false);
  assert.equal(h.calls.includes('unlocked'), false);
});

test('sleep discards a stale fingerprint conversation and bounds the retry during grace', () => {
  const h = makeHarness({ lockRequested: true, fingerprintConfigured: true, fingerprintUnreachedStreak: 4 });
  h.sessionLock.secure = true;
  h.root.startFingerprint();
  assert.equal(h.scope.fingerprintReachTimer.running, true);
  h.root.restartFingerprintAfterSleep();
  assert.equal(h.scope.fingerprintPam.active, false);
  assert.equal(h.root.fingerprintAuthenticating, false);
  assert.equal(h.root.fingerprintUnreachedStreak, 1);
  assert.equal(h.scope.fingerprintRetryTimer.interval, 1000);
  assert.equal(h.calls.includes('unlocked'), false);
});

test('both official surfaces pass the view contract, but the built-in Preview has no input handlers', () => {
  const lockView = objectBody('lockView');
  const preview = objectBody('previewWindow');
  for (const property of ['videoPosterPath', 'backgroundVersionPrefix', 'wallpaperDecodeSize', 'fingerprintUnavailable']) {
    const binding = new RegExp('^\\s*' + property + ':', 'm');
    assert.match(lockView, binding, property);
    assert.match(preview, binding, property);
  }
  assert.match(preview, /inputEnabled:\s*false/);
  assert.doesNotMatch(preview, /on(?:SubmitPassword|PasswordTextEdited|WakeRequested|ClearFailureRequested):/);
  const developmentPreview = fs.readFileSync(path.join(__dirname, '../Preview.qml'), 'utf8');
  assert.match(developmentPreview, /previewMode:\s*true/);
  assert.match(developmentPreview, /inputEnabled:\s*false/);
  assert.doesNotMatch(developmentPreview, /\b(?:WlSessionLock|PamContext|Service|publishSessionLocked)\b/);
});

test('own fresh lock is not classified stranded even with stale false aggregate', () => {
  const h = makeHarness();
  h.sessionLock.secure = true;
  h.root.checkStrandedLock();
  assert.equal(h.root.strandedLockResolved, true);
  assert.equal(h.scope.strandedLockCheckProc.running, false);
});
test('unlocked fresh components permit the startup probe despite stale true', () => {
  const h = makeHarness({ locked: true });
  h.root.checkStrandedLock();
  assert.equal(h.scope.strandedLockCheckProc.running, true);
  assert.equal(h.root.strandedLockResolved, false);
});
test('genuinely stranded result recovers once despite stale true aggregate', () => {
  const h = makeHarness({ locked: true });
  h.exit(0);
  assert.equal(h.root.strandedLockResolved, true);
  assert.equal(h.root.strandedLock, false);
  assert.deepEqual(h.calls, ['lock-stranded: recovering', 'begin']);
});
test('a lock acquired while the probe ran is not recovered again', () => {
  const h = makeHarness();
  h.sessionLock.secure = true;
  h.exit(0);
  assert.equal(h.root.strandedLock, false);
  assert.ok(!h.calls.includes('begin'));
});
test('unlocked helper result never begins recovery', () => {
  const h = makeHarness();
  h.exit(1);
  assert.equal(h.root.strandedLockResolved, true);
  assert.ok(!h.calls.includes('begin'));
});
test('undetermined is not resolved and another timer tick retries', () => {
  const h = makeHarness();
  h.exit(2);
  assert.equal(h.root.strandedLockResolved, false);
  assert.equal(h.retryRunning(), true);
  h.tick();
  assert.equal(h.scope.remaining, 19);
  assert.equal(h.scope.strandedLockCheckProc.running, true);
  assert.ok(!h.calls.includes('begin'));
});
test('retry stops at budget or resolution and screens rearm only unresolved checks', () => {
  const h = makeHarness();
  h.scope.remaining = 0;
  assert.equal(h.retryRunning(), false);
  h.root.onScreensChanged();
  assert.equal(h.scope.remaining, 20);
  assert.equal(h.retryRunning(), true);
  h.root.strandedLockResolved = true;
  h.scope.remaining = 0;
  h.root.onScreensChanged();
  assert.equal(h.scope.remaining, 0);
  assert.equal(h.retryRunning(), false);
});
test('late PAM readiness discards old orphan answer and probes again', () => {
  const h = makeHarness({ strandedLock: true, strandedLockResolved: true });
  h.pamReady();
  assert.equal(h.root.strandedLock, false);
  assert.equal(h.root.strandedLockResolved, false);
  assert.equal(h.scope.strandedLockCheckProc.running, true);
});
test('Service wires the host ownership-aware helper with its own parent PID', () => {
  assert.match(objectBody('strandedLockCheckProc'),
    /omarchy-hyprland-session-lock-stranded \\"\$PPID\\"/);
});

const resolved = spawnSync('bash', ['-c', 'command -v omarchy-hyprland-session-lock-stranded'], { encoding: 'utf8' });
const hostHelper = resolved.status === 0 ? resolved.stdout.trim() : '';
for (const [name, locked, lockers, expected] of [
  ['stranded without locker', 0, '', 0], ['own PID is excluded', 0, '100', 0],
  ['unlocked', 1, '', 1], ['undetermined compositor', 2, '', 2],
  ['other live locker', 0, '100\n200', 2]
]) {
  test(`host helper: ${name}`, { skip: !hostHelper && 'requires supported Omarchy host helper' }, () => {
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'lock-service-helper-test-'));
    try {
      fs.writeFileSync(path.join(dir, 'omarchy-hyprland-session-locked'),
        '#!/bin/bash\nexit "$SERVICE_TEST_LOCKED"\n', { mode: 0o700 });
      fs.writeFileSync(path.join(dir, 'pgrep'),
        '#!/bin/bash\n[[ $* == "-u $UID -x quickshell|qs|hyprlock" ]] || exit 3\n'
        + '[[ -n $SERVICE_TEST_LOCKERS ]] || exit 1\nprintf "%s\\n" "$SERVICE_TEST_LOCKERS"\n', { mode: 0o700 });
      const result = spawnSync('bash', [hostHelper, '100'], {
        env: { ...process.env, PATH: dir + ':/usr/bin:/bin',
          SERVICE_TEST_LOCKED: String(locked), SERVICE_TEST_LOCKERS: lockers },
        timeout: 2000, encoding: 'utf8'
      });
      assert.ifError(result.error);
      assert.equal(result.status, expected, result.stderr);
      const h = makeHarness();
      h.exit(result.status);
      assert.equal(h.calls.includes('begin'), expected === 0);
      assert.equal(h.root.strandedLockResolved, expected !== 2);
    } finally {
      fs.rmSync(dir, { recursive: true, force: true });
    }
  });
}
