'use strict';

// Runs the live extractor checks from a home connection and records what
// passed, for the checks that YouTube, TikTok and Pinterest refuse when they
// come from GitHub's network.
//
//   node tool/check_live_extractors_from_home.js [--publish <owner>/<repo>]
//
// Without --publish the record is only printed. With it, it goes to the
// repository variable the `Live extractor health` workflow reads.

const {spawnSync} = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const {
  summarize,
  parseHomeCheck,
} = require('./summarize_live_extractors.js');

const VARIABLE = 'EXTRACTOR_HOME_CHECK';
const SMOKE_TEST = 'test/live_extractor_smoke_test.dart';
const RETRY_PAUSE_MS = 3 * 60 * 1000;
const RUN_LIMIT_MS = 15 * 60 * 1000;

// Each check's date is the last day it passed, never the day it was tried.
function homeRecord(previous, summary, today) {
  if (summary.passed.length === 0) {
    throw new Error('Nothing passed: is there a connection? No record was made.');
  }
  const passed = {};
  // Refused at home as well: neither a pass nor a failure, so the old date
  // stays and grows old.
  for (const {name} of [...summary.failed, ...summary.refused]) {
    const last = previous?.passed[name];
    if (last) passed[name] = last;
  }
  for (const name of summary.passed) passed[name] = today;
  return {
    checkedAt: today,
    passed,
    failed: summary.failed.map(({name, error}) => ({name, error})),
  };
}

// [retries] are the summaries of the second tries, one per check that did not
// pass; a check keeps its first outcome unless one of them says it passed.
function mergeRetries(first, retries) {
  const retried = new Map();
  for (const retry of retries) {
    for (const name of retry.passed) retried.set(name, {passed: true});
    for (const kind of ['failed', 'refused']) {
      for (const {name, error} of retry[kind]) retried.set(name, {kind, error});
    }
  }

  const merged = {...first, passed: [...first.passed], failed: [], refused: []};
  for (const kind of ['failed', 'refused']) {
    for (const check of first[kind]) {
      const second = retried.get(check.name);
      if (second?.passed) merged.passed.push(check.name);
      else if (second) merged[second.kind].push({name: check.name, error: second.error});
      else merged[kind].push(check);
    }
  }
  return merged;
}

function runChecks(name) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'live-home-'));
  const reportPath = path.join(dir, 'report.json');
  // The shell is needed on Windows, where flutter is a .bat, and it takes one
  // line of text: hence the quotes. The names come from our own test file.
  const quoted = (text) => `"${text}"`;
  const run = spawnSync(
    [
      `flutter test ${SMOKE_TEST}`,
      '--dart-define=RUN_LIVE_EXTRACTOR_TESTS=true',
      `--file-reporter=${quoted(`json:${reportPath}`)}`,
      ...(name ? [`--plain-name=${quoted(name)}`] : []),
    ].join(' '),
    {
      cwd: path.join(__dirname, '..'),
      shell: true,
      stdio: ['ignore', 'inherit', 'inherit'],
      timeout: RUN_LIMIT_MS,
    },
  );
  if (run.error) throw run.error;
  const report = fs.existsSync(reportPath) ? fs.readFileSync(reportPath, 'utf8') : '';
  fs.rmSync(dir, {recursive: true, force: true});
  // Only what the app itself calls a refused network counts as refused here;
  // the list of what GitHub is refused on is not about this connection.
  return summarize(report, {refusedFromGithub: new Map()});
}

function gh(args, input) {
  return spawnSync('gh', args, {encoding: 'utf8', input, timeout: 60 * 1000});
}

function main() {
  const args = process.argv.slice(2);
  const repo = args[0] === '--publish' ? args[1] : null;
  if (args.length && !(args.length === 2 && /^[\w.-]+\/[\w.-]+$/.test(repo ?? ''))) {
    console.error(
      'usage: node tool/check_live_extractors_from_home.js [--publish <owner>/<repo>]',
    );
    process.exit(2);
  }

  let summary = runChecks();
  // The first flutter command after a package changed can stop before any
  // test, asking for symlinks; the next one runs.
  if (!summary.checkedAnything) summary = runChecks();

  const again = [...summary.failed, ...summary.refused].map(({name}) => name);
  if (summary.passed.length && again.length) {
    console.log(`Trying again in ${RETRY_PAUSE_MS / 60000} minutes: ${again.join(', ')}`);
    Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, RETRY_PAUSE_MS);
    summary = mergeRetries(summary, again.map(runChecks));
  }

  const previous = repo ? parseHomeCheck(gh(['variable', 'get', VARIABLE, '-R', repo]).stdout) : null;
  const record = homeRecord(previous, summary, new Date().toISOString().slice(0, 10));
  console.log(JSON.stringify(record, null, 2));

  if (repo) {
    const set = gh(['variable', 'set', VARIABLE, '-R', repo], JSON.stringify(record));
    if (set.status !== 0) throw new Error(`gh variable set failed: ${set.stderr}`);
    console.log(`Recorded in ${VARIABLE} of ${repo}.`);
  }
}

module.exports = {homeRecord, mergeRetries};

if (require.main === module) {
  try {
    main();
  } catch (error) {
    console.error(error.message);
    process.exit(1);
  }
}
