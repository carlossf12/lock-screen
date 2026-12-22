const test = require('node:test');
const assert = require('node:assert/strict');
const { source, makeHarness } = require('./helpers/service-harness');

test('third-party lock uses its own wallpaper preload without cross-service access', () => {
  assert.doesNotMatch(source, /(?:serviceFor|firstPartyServiceFor)\s*\(\s*["']omarchy\.background["']/);
  assert.doesNotMatch(source, /\b(?:backgroundService|desktopStillEntry|desktopStillPending)\b/);
  assert.match(source, /model:\s*Quickshell\.screens/);
  assert.match(source, /source:\s*root\.lockWallpaperUrl/);
  assert.match(source, /sourceSize\.width:\s*modelData\.width/);
  assert.match(source, /sourceSize\.height:\s*modelData\.height/);
  assert.match(source, /asynchronous:\s*true/);
  assert.match(source, /cache:\s*true/);
});

test('each screen keeps the current local version and requested dimensions', () => {
  const h = makeHarness({ backgroundVersion: 42 });
  for (const [w, hgt] of [[1920, 1080], [1280, 720], [1, 1]]) {
    assert.deepEqual({ ...h.root.lockWallpaperRequest({}, w, hgt) },
      { version: 42, versionPrefix: 'lockv', width: w, height: hgt, shared: false });
  }
});

test('poster, invalidation and refresh points remain wired', () => {
  assert.match(source, /lockWallpaperPath:\s*videoBackground\s*\?\s*videoPosterPath\s*:\s*backgroundPath/);
  assert.match(source, /\?lockv=/);
  assert.match(source, /signature !== root\.backgroundSignature/);
  assert.match(source, /root\.backgroundVersion \+= 1/);
  assert.match(source, /sourcePath !== root\.backgroundPath/);
  assert.match(source, /exitCode === 0 \? String\(posterOutput\.text \|\| ""\)\.trim\(\) : ""/);
  assert.match(source, /Component\.onCompleted:\s*\{[\s\S]*?refreshBackground\(\)/);
  assert.match(source, /function beginLock\(\)\s*\{[\s\S]*?root\.refreshBackground\(\)/);
  assert.match(source, /function preview\(\):\s*string\s*\{\s*root\.refreshBackground\(\)/);
});

test('background refresh handles changes, overwrites and failed reads without stale posters', () => {
  const vm = require('node:vm');
  const { objectBody } = require('./helpers/service-harness');
  function handler(text, marker, args = '') {
    const start = text.indexOf(marker);
    assert.notEqual(start, -1);
    const open = text.indexOf('{', start);
    let depth = 1, i = open + 1;
    for (; depth && i < text.length; i++) {
      if (text[i] === '{') depth++;
      if (text[i] === '}') depth--;
    }
    assert.equal(depth, 0);
    return vm.runInNewContext('(function(' + args + '){' + text.slice(open + 1, i - 1) + '})', scope);
  }
  const root = { backgroundPath: '/old.png', backgroundSignature: 'old', backgroundVersion: 3,
    videoPosterPath: '/poster.png', refreshPoster() { this.refreshes++; }, refreshes: 0 };
  const scope = { root, text: '' };
  const update = handler(objectBody('readlinkProc'), 'onStreamFinished:');
  scope.text = '/new.png\nnew-signature\n'; update();
  assert.equal(root.backgroundPath, '/new.png');
  assert.equal(root.videoPosterPath, '');
  assert.equal(root.backgroundVersion, 4);
  scope.text = '/new.png\nchanged-signature\n'; update();
  assert.equal(root.backgroundVersion, 5);
  update();
  assert.equal(root.backgroundVersion, 5);
  scope.text = ''; update();
  assert.equal(root.backgroundPath, '');
  assert.equal(root.backgroundVersion, 6);
  assert.equal(root.refreshes, 4);
});
