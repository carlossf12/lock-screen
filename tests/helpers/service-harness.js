// Test-only evaluation of production JS bodies. Never instantiate the QML
// Service: Component.onCompleted, PAM, processes and WlSessionLock must not run.
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const fingerprintModelPath = path.join(__dirname, '../../FingerprintModel.js');

const source = fs.readFileSync(path.join(__dirname, '../../Service.qml'), 'utf8');

function block(text, open) {
  let depth = 1;
  let quote = '';
  let comment = '';
  for (let i = open + 1; i < text.length; i++) {
    const c = text[i], next = text[i + 1];
    if (comment === '//') { if (c === '\n') comment = ''; continue; }
    if (comment === '/*') { if (c === '*' && next === '/') { comment = ''; i++; } continue; }
    if (quote) {
      if (c === '\\') i++;
      else if (c === quote) quote = '';
      continue;
    }
    if (c === '/' && (next === '/' || next === '*')) { comment = c + next; i++; continue; }
    if (c === '"' || c === "'" || c === '`') { quote = c; continue; }
    if (c === '{') depth++;
    if (c === '}' && --depth === 0) return text.slice(open + 1, i);
  }
  throw new Error('Unclosed production block');
}

function objectBody(id) {
  const at = source.indexOf('id: ' + id);
  if (at < 0) throw new Error('Missing production object: ' + id);
  return block(source, source.lastIndexOf('{', at));
}

function makeHarness(properties = {}, { exerciseWake = false } = {}) {
  const calls = [], deferred = [];
  let now = 100000;
  let screenCount = 2;
  const root = Object.assign({
    locked: false, lockRequested: false, pendingSessionLock: false,
    authenticatingPassword: false, fingerprintAuthenticating: false,
    passwordPamConfigured: true, fingerprintConfigured: false,
    enteredPassword: '', pendingPassword: '', failureMessage: '', failedAttempts: 0,
    strandedLock: false, strandedLockResolved: false,
    publishSessionLocked: null, fingerprintUnavailable: false, knownScreenCount: 2,
    fingerprintPaused: false, fingerprintSleptWhilePaused: false,
    fingerprintUnreachedStreak: 0, fingerprintProbeStreak: 0, fingerprintResumedAtMs: 0,
    fingerprintLastNudgeMs: 0, fingerprintLastSettleMs: 0,
    fingerprintRetryBackoffMs: 0, fingerprintRetryDueMs: 0,
    fingerprintAttemptReachedDevice: false, fingerprintAttemptPromptedAtMs: 0
  }, properties);
  for (const [key, label] of [['lockRequested', 'request'], ['pendingSessionLock', 'pending']]) {
    let value = root[key];
    Object.defineProperty(root, key, { configurable: true, enumerable: true,
      get: () => value, set: next => { value = next; calls.push(label + '=' + next); } });
  }
  let physicalLocked = false;
  const sessionLock = { secure: false };
  Object.defineProperty(sessionLock, 'locked', {
    get: () => physicalLocked,
    set: value => { physicalLocked = value; calls.push('session.locked=' + value); }
  });
  const timer = name => ({
    running: false, interval: 0,
    stop() { this.running = false; calls.push(name + '.stop'); },
    restart() { this.running = true; calls.push(name + '.restart'); }
  });
  const pam = name => ({ active: false, responseRequired: false, startResult: true,
    start() { calls.push(name + '.start'); this.active = this.startResult; return this.startResult; },
    abort() { this.active = false; calls.push(name + '.abort'); },
    respond(value) { this.response = value; calls.push(name + '.respond'); }
  });
  const scope = { root, sessionLock, remaining: 20, budget: 20,
    passwordPam: pam('password'), fingerprintPam: pam('fingerprint'),
    fingerprintRetryTimer: timer('fingerprint'), idleBlankTimer: timer('blank'),
    fingerprintRecheckTimer: timer('fingerprintRecheck'),
    fingerprintReachTimer: timer('fingerprintReach'),
    fingerprintResumeTimer: timer('fingerprintResume'),
    fingerprintSleepWatch: timer('fingerprintSleepWatch'),
    sessionLockStabilizeTimer: timer('stabilize'), pendingSessionLockTimer: timer('retry'),
    strandedLockCheckProc: { running: false },
    wakeProcess: { running: false }, blankProcess: { running: false },
    // Synthetic enum and localization. These stubs cannot invoke PAM or Qt.
    PamResult: { Success: 0, Error: 1 },
    I18n: { t: key => ({ arg: value => key + ':' + value }), formatNumber: String },
    FingerprintModel: fs.existsSync(fingerprintModelPath) ? require(fingerprintModelPath) : null,
    Date: { now: () => now },
    Qt: { callLater: callback => deferred.push(callback) }
  };
  Object.assign(scope.idleBlankTimer, { idleMs: 5000, resumeMs: 15000, armedAt: 0 });
  scope.fingerprintResumeTimer.interval = 1000;
  for (const key of Object.keys(root)) {
    Object.defineProperty(scope, key, { configurable: true,
      get: () => root[key], set: value => { root[key] = value; } });
  }
  const context = vm.createContext(scope);
  function compile(text, pattern, args = '') {
    const match = pattern.exec(text);
    if (!match) throw new Error('Missing production handler: ' + pattern);
    const body = block(text, match.index + match[0].lastIndexOf('{'));
    return vm.runInContext('(function(' + args + '){' + body + '\n})', context);
  }
  for (const name of ['currentlyLocked', 'lock', 'isLocked', 'status',
    'checkStrandedLock', 'recoverStrandedLock', 'finishUnlock', 'resetAuthenticationState',
    'submitPassword', 'respondToPasswordPrompt', 'handlePasswordFailure',
    'handleFingerprintFinished', 'onScreensChanged', 'rearm', 'syncSessionLocked',
    'wake', 'runWake', 'runBlank', 'armBlankTimer', 'pauseFingerprint',
    'resumeFingerprint', 'nudgeFingerprint', 'armFingerprintRetry',
    'noteSleepRequested', 'noteFingerprintResumed', 'restartFingerprintAfterSleep',
    'applyFingerprintProbe', 'startFingerprint', 'noteFingerprintReachedDevice',
    'timeoutFingerprintReach', 'settleFingerprintAttempt', 'lockWallpaperRequest']) {
    const pattern = new RegExp('function\\s+' + name + '\\(([^)]*)\\)(?:\\s*:\\s*\\w+)?\\s*\\{');
    const match = pattern.exec(source);
    // The old Service has no currentlyLocked; old decision bodies must still
    // execute so stale-binding regressions fail on behavior, not just absence.
    if (!match) continue;
    const fn = compile(source, pattern, match[1]);
    root[name] = fn;
    scope[name] = fn;
  }
  root.beginLock = scope.beginLock = () => { calls.push('begin'); return root.beginResult !== false; };
  root.logEvent = scope.logEvent = event => calls.push(event);
  if (!exerciseWake) root.runWake = scope.runWake = () => calls.push('wake');
  root.realScreenCount = () => screenCount;
  root.refreshFingerprintStatus = () => calls.push('fingerprint.probe');
  root.desktopStillEntry = () => null;
  scope.desktopStillEntry = (...args) => root.desktopStillEntry(...args);
  const reset = root.resetAuthenticationState;
  root.resetAuthenticationState = scope.resetAuthenticationState = () => { calls.push('reset'); reset(); };
  root.requestSessionLock = () => calls.push('requestSessionLock');
  scope.strandedLockRetryTimer = { rearm: root.rearm };
  const exit = compile(objectBody('strandedLockCheckProc'), /onExited:\s*function\(exitCode\)\s*\{/, 'exitCode');
  const tick = compile(objectBody('strandedLockRetryTimer'), /onTriggered:\s*\{/);
  const passwordComplete = compile(objectBody('passwordPam'), /onCompleted:\s*function\(result\)\s*\{/, 'result');
  const passwordError = compile(objectBody('passwordPam'), /onError:\s*function\(error\)\s*\{/, 'error');
  const pamReady = compile(source, /onPasswordPamConfiguredChanged:\s*\{/);
  const running = /running:\s*([^\n]+)/.exec(objectBody('strandedLockRetryTimer'))[1];
  return { root, scope, sessionLock, calls, deferred, tick, pamReady,
    passwordComplete, passwordError,
    setNow(value) { now = value; },
    setScreenCount(value) { screenCount = value; },
    retryRunning: () => vm.runInContext(running, context),
    exit(code) { scope.strandedLockCheckProc.running = false; exit(code); }
  };
}

module.exports = { source, objectBody, makeHarness };
