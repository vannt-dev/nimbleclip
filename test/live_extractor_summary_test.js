'use strict';

const test = require('node:test');
const assert = require('node:assert');

const {
  summarize,
  applyHomeCheck,
  parseHomeCheck,
  formatMarkdown,
  REFUSED_FROM_GITHUB,
} = require('../tool/summarize_live_extractors.js');

// Most cases below use names that GitHub's network is refused on, so they pass
// an empty refusal list; the refusal itself has tests of its own further down.
const none = {refusedFromGithub: new Map()};

// Shapes taken from a real `flutter test --file-reporter json:` run of
// test/live_extractor_smoke_test.dart, trimmed to the fields the summary uses.
function report(lines) {
  return lines.map((line) => JSON.stringify(line)).join('\n');
}

const loadingStart = {
  test: {id: 1, name: 'loading test/live_extractor_smoke_test.dart'},
  type: 'testStart',
};
const loadingDone = {
  testID: 1,
  result: 'success',
  skipped: false,
  hidden: true,
  type: 'testDone',
};

test('names each failed case with the error that failed it', () => {
  const summary = summarize(
    report([
      loadingStart,
      loadingDone,
      {test: {id: 3, name: 'TikTok video'}, type: 'testStart'},
      {
        testID: 3,
        error: 'ExtractionException(tiktokServiceStatus)',
        isFailure: true,
        type: 'error',
      },
      {
        testID: 3,
        result: 'failure',
        skipped: false,
        hidden: false,
        type: 'testDone',
      },
      {success: false, type: 'done'},
    ]),
    none,
  );

  assert.deepStrictEqual(summary.failed, [
    {name: 'TikTok video', error: 'ExtractionException(tiktokServiceStatus)'},
  ]);
  assert.strictEqual(summary.healthy, false);
});

test('lists the cases that passed and ignores the hidden loading entry', () => {
  const summary = summarize(
    report([
      loadingStart,
      loadingDone,
      {test: {id: 3, name: 'X video'}, type: 'testStart'},
      {
        testID: 3,
        result: 'success',
        skipped: false,
        hidden: false,
        type: 'testDone',
      },
      {success: true, type: 'done'},
    ]),
  );

  assert.deepStrictEqual(summary.passed, ['X video']);
  assert.deepStrictEqual(summary.failed, []);
});

test('keeps a multi-line matcher failure on one line', () => {
  const summary = summarize(
    report([
      {test: {id: 2, name: 'TikTok slideshow'}, type: 'testStart'},
      {
        testID: 2,
        error: 'Expected: true\n  Actual: <false>\n',
        isFailure: true,
        type: 'error',
      },
      {
        testID: 2,
        result: 'failure',
        skipped: false,
        hidden: false,
        type: 'testDone',
      },
      {success: false, type: 'done'},
    ]),
    none,
  );

  assert.deepStrictEqual(summary.failed, [
    {name: 'TikTok slideshow', error: 'Expected: true — Actual: <false>'},
  ]);
});

// Without --dart-define=RUN_LIVE_EXTRACTOR_TESTS the whole suite skips and the
// runner still reports success. A run that checked nothing must not be able to
// close the health issue.
test('a run where every case skipped is not a passing run', () => {
  const summary = summarize(
    report([
      {test: {id: 3, name: 'TikTok video'}, type: 'testStart'},
      {
        testID: 3,
        result: 'success',
        skipped: true,
        hidden: false,
        type: 'testDone',
      },
      {success: true, type: 'done'},
    ]),
  );

  assert.deepStrictEqual(summary.skipped, ['TikTok video']);
  assert.strictEqual(summary.checkedAnything, false);
  assert.strictEqual(summary.healthy, false);
});

// YouTube, TikTok and Pinterest refuse requests from GitHub's network while the
// same checks pass from a home connection. Such a failure is reported on its
// own and must neither open the issue nor keep it open.
test('a check the site refuses from GitHub is reported apart and leaves the run healthy', () => {
  const summary = summarize(
    report([
      {test: {id: 2, name: 'X video'}, type: 'testStart'},
      {testID: 2, result: 'success', skipped: false, hidden: false, type: 'testDone'},
      {test: {id: 3, name: 'TikTok video'}, type: 'testStart'},
      {
        testID: 3,
        error: 'ExtractionException(tiktokInvalidData)',
        isFailure: true,
        type: 'error',
      },
      {testID: 3, result: 'failure', skipped: false, hidden: false, type: 'testDone'},
      {success: false, type: 'done'},
    ]),
  );

  assert.deepStrictEqual(summary.failed, []);
  assert.deepStrictEqual(summary.refused, [
    {name: 'TikTok video', error: 'ExtractionException(tiktokInvalidData)'},
  ]);
  assert.strictEqual(summary.healthy, true);

  const markdown = formatMarkdown(summary, '');
  assert.match(markdown, /passing again/);
  assert.match(markdown, /Refused from GitHub's network/);
  assert.match(markdown, /- TikTok video: <code>ExtractionException\(tiktokInvalidData\)<\/code>/);
});

test('a refused check alone is still a run that checked something', () => {
  const summary = summarize(
    report([
      {test: {id: 3, name: 'Pinterest video pin'}, type: 'testStart'},
      {testID: 3, error: 'ExtractionException(pinterestNoMedia)', isFailure: true, type: 'error'},
      {testID: 3, result: 'failure', skipped: false, hidden: false, type: 'testDone'},
      {success: false, type: 'done'},
    ]),
  );

  assert.strictEqual(summary.checkedAnything, true);
  assert.strictEqual(summary.healthy, true);
});

test('a real failure beside a refused one is still a failure', () => {
  const summary = summarize(
    report([
      {test: {id: 2, name: 'X video'}, type: 'testStart'},
      {testID: 2, error: 'ExtractionException(xNoMedia)', isFailure: true, type: 'error'},
      {testID: 2, result: 'failure', skipped: false, hidden: false, type: 'testDone'},
      {test: {id: 3, name: 'TikTok video'}, type: 'testStart'},
      {testID: 3, error: 'ExtractionException(tiktokInvalidData)', isFailure: true, type: 'error'},
      {testID: 3, result: 'failure', skipped: false, hidden: false, type: 'testDone'},
      {success: false, type: 'done'},
    ]),
  );

  assert.deepStrictEqual(summary.failed.map((f) => f.name), ['X video']);
  assert.strictEqual(summary.healthy, false);
});

test('the refusal list names only checks that exist in the smoke test', () => {
  const smoke = fs.readFileSync(
    path.join(__dirname, 'live_extractor_smoke_test.dart'),
    'utf8',
  );
  for (const name of REFUSED_FROM_GITHUB.keys()) {
    assert.ok(smoke.includes(`'${name}'`), `${name} is not a check in the smoke test`);
  }
});

test('the markdown carries every failed case, its error and the run link', () => {
  const markdown = formatMarkdown(
    {
      passed: ['X video'],
      failed: [
        {name: 'TikTok video', error: 'ExtractionException(tiktokServiceStatus)'},
      ],
      skipped: [],
      checkedAnything: true,
    },
    'https://github.com/o/r/actions/runs/1',
  );

  assert.match(markdown, /TikTok video/);
  assert.match(markdown, /tiktokServiceStatus/);
  assert.match(markdown, /X video/);
  assert.match(markdown, /actions\/runs\/1/);
});

test('the markdown keeps third-party failure text inside one inert cell', () => {
  const markdown = formatMarkdown(
    {
      passed: [],
      failed: [
        {
          name: 'TikTok | video',
          error: '<b>refused</b> | `details` & more',
        },
      ],
      skipped: [],
      checkedAnything: true,
    },
    '',
  );

  assert.match(markdown, /TikTok &#124; video/);
  assert.match(
    markdown,
    /<code>&lt;b&gt;refused&lt;\/b&gt; &#124; `details` &amp; more<\/code>/,
  );
  assert.doesNotMatch(markdown, /<b>/);
});

const {execFileSync} = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

// The auto-close step needs a machine-readable answer as well as the comment
// body, and it must come from the same parse — a run that skipped every case
// reports success but must not be allowed to close the health issue.
test('--github-output writes both the comment body and the checked flag', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'live-summary-'));
  const reportPath = path.join(dir, 'report.json');
  const outputPath = path.join(dir, 'github-output');
  fs.writeFileSync(
    reportPath,
    report([
      {test: {id: 3, name: 'TikTok video'}, type: 'testStart'},
      {
        testID: 3,
        error: 'ExtractionException(tiktokServiceStatus)',
        isFailure: true,
        type: 'error',
      },
      {
        testID: 3,
        result: 'failure',
        skipped: false,
        hidden: false,
        type: 'testDone',
      },
      {success: false, type: 'done'},
    ]),
  );
  fs.writeFileSync(outputPath, '');

  execFileSync(
    process.execPath,
    [
      path.join(__dirname, '..', 'tool', 'summarize_live_extractors.js'),
      reportPath,
      'https://github.com/o/r/actions/runs/1',
      '--github-output',
    ],
    {env: {...process.env, GITHUB_OUTPUT: outputPath}},
  );

  const written = fs.readFileSync(outputPath, 'utf8');
  assert.match(written, /^markdown<</m);
  assert.match(written, /tiktokServiceStatus/);
  assert.match(written, /^checked=true$/m);
  // TikTok video is on the refusal list, so this run is healthy all the same.
  assert.match(written, /^healthy=true$/m);
});

test('--github-output reports checked=false when every case skipped', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'live-summary-'));
  const reportPath = path.join(dir, 'report.json');
  const outputPath = path.join(dir, 'github-output');
  fs.writeFileSync(
    reportPath,
    report([
      {test: {id: 3, name: 'TikTok video'}, type: 'testStart'},
      {
        testID: 3,
        result: 'success',
        skipped: true,
        hidden: false,
        type: 'testDone',
      },
      {success: true, type: 'done'},
    ]),
  );
  fs.writeFileSync(outputPath, '');

  execFileSync(
    process.execPath,
    [
      path.join(__dirname, '..', 'tool', 'summarize_live_extractors.js'),
      reportPath,
      '',
      '--github-output',
    ],
    {env: {...process.env, GITHUB_OUTPUT: outputPath}},
  );

  const written = fs.readFileSync(outputPath, 'utf8');
  assert.match(written, /^checked=false$/m);
  assert.match(written, /^healthy=false$/m);
});

// YouTube answers the captions request from GitHub's network without any
// subtitles, while the same video gives English and German ones from a home
// connection (checked 2026-11-29 with the youtube_explode_dart the app locks).
test('YouTube captions refused from GitHub leave the run healthy', () => {
  const summary = summarize(
    report([
      {test: {id: 4, name: 'YouTube video with captions has subtitles'}, type: 'testStart'},
      {testID: 4, error: 'Expected: not null\n  Actual: <null>', isFailure: true, type: 'error'},
      {testID: 4, result: 'failure', skipped: false, hidden: false, type: 'testDone'},
      {success: false, type: 'done'},
    ]),
  );

  assert.deepStrictEqual(summary.failed, []);
  assert.strictEqual(summary.refused.length, 1);
  assert.strictEqual(summary.healthy, true);
});

// Small builders for the cases below: one finished check each.
function done(id, name, error) {
  return [
    {test: {id, name}, type: 'testStart'},
    ...(error ? [{testID: id, error, isFailure: true, type: 'error'}] : []),
    {
      testID: id,
      result: error ? 'failure' : 'success',
      skipped: false,
      hidden: false,
      type: 'testDone',
    },
  ];
}
const short = 'YouTube Short from a share link';
const refusedShort = 'ExtractionException(youtubeTemporarilyUnavailable)';
const today = '2026-12-31';
const shortRefused = () =>
  summarize(report([...done(2, 'X video'), ...done(3, short, refusedShort)]));

// The plain YouTube check passes from GitHub on most days, so it is not on the
// refusal list; on the others YouTube refuses the network, and says so.
test('YouTube refusing the network is not a failure of any YouTube check', () => {
  const summary = summarize(
    report([...done(2, 'X video'), ...done(3, 'YouTube video', refusedShort)]),
  );

  assert.deepStrictEqual(summary.failed, []);
  assert.deepStrictEqual(summary.refused.map((r) => r.name), ['YouTube video']);
  assert.strictEqual(summary.healthy, true);
});

test('any other YouTube failure still opens the issue', () => {
  const summary = summarize(
    report(done(3, 'YouTube video', 'ExtractionException(youtubeNoPlayerData)')),
  );

  assert.deepStrictEqual(summary.failed.map((f) => f.name), ['YouTube video']);
  assert.strictEqual(summary.healthy, false);
});

test('a refused check carries the day it last passed from a home connection', () => {
  const summary = applyHomeCheck(
    shortRefused(),
    {checkedAt: '2026-12-28', passed: {[short]: '2026-12-28'}, failed: []},
    today,
  );

  assert.strictEqual(summary.healthy, true);
  assert.match(
    formatMarkdown(summary, ''),
    /- YouTube Short from a share link: <code>.*<\/code>, passed from a home connection on 2026-12-28/,
  );
});

test('a refused check that fails from a home connection is a failure', () => {
  const summary = applyHomeCheck(
    shortRefused(),
    {
      checkedAt: '2026-12-28',
      passed: {[short]: '2026-12-21'},
      failed: [{name: short, error: 'Expected: at least 1'}],
    },
    today,
  );

  assert.strictEqual(summary.healthy, false);
  assert.deepStrictEqual(summary.refused, []);
  assert.match(
    formatMarkdown(summary, ''),
    /\| YouTube Short from a share link \| <code>Expected: at least 1<\/code> from a home connection on 2026-12-28 \|/,
  );
});

// GitHub asks every day and the home connection once a week, so for a check
// GitHub can make, its answer is the newer one.
test('a home failure says nothing about a check that passes from GitHub', () => {
  const summary = applyHomeCheck(
    summarize(report(done(2, 'X video'))),
    {checkedAt: '2026-12-28', passed: {}, failed: [{name: 'X video', error: 'timeout'}]},
    today,
  );

  assert.deepStrictEqual(summary.failed, []);
  assert.strictEqual(summary.healthy, true);
});

// "These pass from a home connection" once stood for eleven weeks after the
// last look, while one of the checks could no longer pass anywhere.
test('a refused check that has not passed at home for 30 days is not healthy', () => {
  const lastPassed = (day) =>
    applyHomeCheck(
      shortRefused(),
      {checkedAt: day, passed: {[short]: day}, failed: []},
      today,
    );

  assert.strictEqual(lastPassed('2026-12-01').healthy, true);
  const old = lastPassed('2026-11-30');
  assert.strictEqual(old.healthy, false);
  assert.match(formatMarkdown(old, ''), /not passed anywhere for more than 30 days/);
  assert.doesNotMatch(formatMarkdown(old, ''), /passing again/);
  // Without --publish the run would record nothing, and the issue would stay.
  assert.match(formatMarkdown(old, ''), /check_live_extractors_from_home\.js --publish/);
});

test('a refused check that never passed at home is not healthy', () => {
  const summary = applyHomeCheck(
    shortRefused(),
    {checkedAt: today, passed: {}, failed: []},
    today,
  );

  assert.strictEqual(summary.healthy, false);
  assert.match(formatMarkdown(summary, ''), /never passed from a home connection/);
});

test('without a home record nothing is claimed about a home connection', () => {
  const summary = applyHomeCheck(shortRefused(), parseHomeCheck(''), today);

  assert.strictEqual(summary.healthy, true);
  assert.doesNotMatch(formatMarkdown(summary, ''), /home connection/);
});

test('a home record that cannot be read counts as none', () => {
  assert.strictEqual(parseHomeCheck('{"passed":'), null);
  assert.strictEqual(parseHomeCheck('[]'), null);
  assert.strictEqual(parseHomeCheck(undefined), null);
});

test('--github-output takes the home record from the environment', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'live-summary-'));
  const reportPath = path.join(dir, 'report.json');
  const outputPath = path.join(dir, 'github-output');
  fs.writeFileSync(
    reportPath,
    report([...done(2, 'X video'), ...done(3, short, refusedShort)]),
  );
  fs.writeFileSync(outputPath, '');

  execFileSync(
    process.execPath,
    [
      path.join(__dirname, '..', 'tool', 'summarize_live_extractors.js'),
      reportPath,
      '',
      '--github-output',
    ],
    {
      env: {
        ...process.env,
        GITHUB_OUTPUT: outputPath,
        HOME_CHECK: JSON.stringify({
          checkedAt: '2026-12-28',
          passed: {},
          failed: [{name: short, error: 'no video'}],
        }),
      },
    },
  );

  const written = fs.readFileSync(outputPath, 'utf8');
  assert.match(written, /^healthy=false$/m);
  assert.match(written, /no video/);
});
