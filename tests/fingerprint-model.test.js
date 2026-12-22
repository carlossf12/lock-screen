const test = require('node:test');
const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const model = require('../FingerprintModel.js');

test('the relative fingerprint module matches the upstream v4.6.1 bytes', () => {
  const bytes = readFileSync(join(__dirname, '../FingerprintModel.js'));
  assert.equal(createHash('sha256').update(bytes).digest('hex'),
    '6684762de3e3b88445a165344a9093e8faedb0647137199f16ffd1861db6f87c');
});

test('probe distinguishes enrollment, definitive absence and a transport error', () => {
  assert.equal(model.classifyProbe('  - #0: right-index-finger'), 'yes');
  assert.equal(model.classifyProbe('no'), 'no');
  assert.equal(model.classifyProbe('user has no fingers enrolled'), 'no');
  assert.equal(model.classifyProbe('Failed to open device'), 'unknown');
});

test('backoff caps and availability changes only across the official streak threshold', () => {
  assert.deepEqual([0, 1, 2, 3, 20].map(model.retryDelayMs), [250, 1000, 2000, 4000, 40000]);
  assert.equal(model.isUnavailable(2), false);
  assert.equal(model.isUnavailable(3), true);
  assert.equal(model.nextStreak(3, true, false), 0);
});

test('resume grace and daemon idle window bound retries and wake nudges', () => {
  assert.equal(model.spannedSleep(3000, 1000), false);
  assert.equal(model.spannedSleep(3001, 1000), true);
  assert.equal(model.inResumeGrace(10999, 6000), true);
  assert.equal(model.inResumeGrace(11000, 6000), false);
  assert.equal(model.nextStreak(7, false, true), 1);
  assert.equal(model.shouldNudge(100000, 40000, 99900, model.ERROR_RETRY_CAP_MS), false);
  assert.equal(model.shouldNudge(100000, 40000, 100000 - model.IDLE_CLEAR_MS, model.ERROR_RETRY_CAP_MS), true);
});
