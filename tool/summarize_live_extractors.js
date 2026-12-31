'use strict';

// Turns a `flutter test --file-reporter json:` report of the live extractor
// smoke checks into something a person can act on without opening the run log.
//
// The health workflow used to comment only "Scheduled public extractor checks
// failed" plus a link, so six consecutive failures were indistinguishable from
// each other and every one of them cost a trip into the logs. The failure kind
// is what says who is at fault: `tiktokServiceStatus` means the upstream
// service answered non-200, while `tiktokInvalidData` carries that service's
// own message, which means it answered and refused.

const fs = require('node:fs');

// Checks that YouTube, TikTok and Pinterest refuse when the request comes from
// GitHub's network. A failure here says nothing about the extractor and does
// not open the health issue by itself; it is reported on its own, so a change
// in what the site answers is still seen. What does speak for these checks is
// the record tool/check_live_extractors_from_home.js leaves (applyHomeCheck).
// Kept in step with the names in test/live_extractor_smoke_test.dart.
const REFUSED_FROM_GITHUB = new Map([
  ['YouTube Short from a share link', 'YouTube'],
  ['YouTube serves the end of every stream of a long video', 'YouTube'],
  // Answered without any subtitles from GitHub; English and German from a home
  // connection, checked 2026-11-29.
  ['YouTube video with captions has subtitles', 'YouTube'],
  ['TikTok video', 'TikTok'],
  ['TikTok slideshow', 'TikTok'],
  ['Pinterest video pin', 'Pinterest'],
  ['Pinterest picture pin', 'Pinterest'],
  ['Pinterest pin on a country domain', 'Pinterest'],
]);
// The failure the app itself gives when YouTube refuses the network a request
// came from. It says so for any video, also for a check that passes from
// GitHub on most days and so is not named above.
const NETWORK_REFUSAL = /\byoutubeTemporarilyUnavailable\b/;

// How long a check GitHub cannot make may go without passing from a home
// connection before nobody can be said to be looking at it.
const HOME_CHECK_MAX_AGE_DAYS = 30;

function parseEvents(reportText) {
  const events = [];
  for (const line of reportText.split('\n')) {
    const trimmed = line.trim();
    if (!trimmed) continue;
    try {
      events.push(JSON.parse(trimmed));
    } catch {
      // The reporter writes one JSON object per line; anything else is noise
      // from a crashing run and must not take the summary down with it.
    }
  }
  return events;
}

function tidyError(error) {
  return String(error)
    .split('\n')
    .map((part) => part.trim())
    .filter(Boolean)
    .join(' — ');
}

function escapeTableCell(value) {
  // The error can contain wording returned by a third-party extractor. Keep it
  // inert in the issue comment and prevent pipes from adding table columns.
  return String(value)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/\|/g, '&#124;');
}

function summarize(reportText, {refusedFromGithub = REFUSED_FROM_GITHUB} = {}) {
  const events = parseEvents(reportText);
  const names = new Map();
  const errors = new Map();
  const passed = [];
  const failed = [];
  const refused = [];
  const skipped = [];

  for (const event of events) {
    if (event.type === 'testStart' && event.test) {
      names.set(event.test.id, event.test.name);
    } else if (event.type === 'error' && !errors.has(event.testID)) {
      // Only the first error names the reason; later ones are usually the
      // teardown noise that follows it.
      errors.set(event.testID, tidyError(event.error));
    } else if (event.type === 'testDone') {
      if (event.hidden) continue;
      const name = names.get(event.testID) ?? `test ${event.testID}`;
      if (event.skipped) {
        skipped.push(name);
      } else if (event.result === 'success') {
        passed.push(name);
      } else {
        const error = errors.get(event.testID) ?? event.result;
        const isRefused =
          refusedFromGithub.has(name) || NETWORK_REFUSAL.test(error);
        (isRefused ? refused : failed).push({name, error});
      }
    }
  }

  // A suite run without --dart-define=RUN_LIVE_EXTRACTOR_TESTS skips every
  // case and still reports success. That run checked nothing, so it must not
  // be allowed to stand in for a healthy one.
  const checkedAnything =
    passed.length > 0 || failed.length > 0 || refused.length > 0;

  return {
    passed,
    failed,
    refused,
    skipped,
    checkedAnything,
    // What the workflow acts on: the issue opens when this is false and closes
    // when it is true. A check the site refuses from GitHub does not count.
    healthy: checkedAnything && failed.length === 0,
  };
}

// The record a home run leaves in a repository variable, or null when there is
// none that can be read.
function parseHomeCheck(text) {
  try {
    const record = JSON.parse(text);
    const readable =
      record?.passed &&
      typeof record.passed === 'object' &&
      Array.isArray(record.failed);
    return readable ? record : null;
  } catch {
    return null;
  }
}

function daysBetween(from, to) {
  return Math.round((Date.parse(to) - Date.parse(from)) / 86400000);
}

// Lets the home record answer for the checks GitHub was refused, and only for
// those: GitHub looks every day, so where it got an answer that one is newer.
function applyHomeCheck(summary, home, today) {
  if (!home) return summary;

  const failed = [...summary.failed];
  const refused = [];
  for (const {name, error} of summary.refused) {
    const atHome = home.failed.find((failure) => failure.name === name);
    if (atHome) {
      failed.push({name, error: atHome.error, homeDate: home.checkedAt});
      continue;
    }
    const lastPassed = home.passed[name] ?? null;
    refused.push({
      name,
      error,
      lastPassed,
      overdue:
        !lastPassed || daysBetween(lastPassed, today) >= HOME_CHECK_MAX_AGE_DAYS + 1,
    });
  }

  return {
    ...summary,
    failed,
    refused,
    healthy:
      summary.checkedAnything &&
      failed.length === 0 &&
      !refused.some((check) => check.overdue),
  };
}

function formatMarkdown(summary, runUrl) {
  const lines = [];

  if (summary.failed.length) {
    lines.push('Scheduled public extractor checks failed.', '');
    lines.push('| Check | Failure |', '| --- | --- |');
    for (const {name, error, homeDate} of summary.failed) {
      lines.push(
        `| ${escapeTableCell(name)} | ` +
          `<code>${escapeTableCell(error)}</code>` +
          (homeDate ? ` from a home connection on ${escapeTableCell(homeDate)}` : '') +
          ' |',
      );
    }
  } else if (summary.refused?.some((check) => check.overdue)) {
    lines.push(
      `Some checks have not passed anywhere for more than ${HOME_CHECK_MAX_AGE_DAYS} days.`,
      'GitHub is refused on them. From a home connection, run ' +
        '`node tool/check_live_extractors_from_home.js --publish <owner>/<repo>`.',
    );
  } else if (!summary.checkedAnything) {
    lines.push(
      'Scheduled public extractor checks ran without checking anything —',
      'every case skipped, so `RUN_LIVE_EXTRACTOR_TESTS` was probably unset.',
    );
  } else {
    lines.push('Public extractor checks are passing again.');
  }

  if (summary.passed.length) {
    lines.push('', `Passing: ${summary.passed.join(', ')}.`);
  }
  if (summary.refused?.length) {
    lines.push(
      '',
      "Refused from GitHub's network, which says nothing about the extractor:",
    );
    for (const {name, error, lastPassed} of summary.refused) {
      // Undefined without a home record: then there is nothing to say.
      const atHome =
        lastPassed === undefined
          ? ''
          : lastPassed
            ? `, passed from a home connection on ${escapeTableCell(lastPassed)}`
            : ', never passed from a home connection';
      lines.push(
        `- ${escapeTableCell(name)}: <code>${escapeTableCell(error)}</code>${atHome}`,
      );
    }
  }
  if (summary.skipped.length) {
    lines.push('', `Skipped: ${summary.skipped.join(', ')}.`);
  }
  if (runUrl) {
    lines.push('', `Run: ${runUrl}`);
  }

  return lines.join('\n');
}

module.exports = {
  summarize,
  applyHomeCheck,
  parseHomeCheck,
  formatMarkdown,
  REFUSED_FROM_GITHUB,
};

if (require.main === module) {
  const args = process.argv.slice(2);
  const toGithubOutput = args.includes('--github-output');
  const [reportPath, runUrl] = args.filter((arg) => !arg.startsWith('--'));
  if (!reportPath) {
    console.error(
      'usage: node tool/summarize_live_extractors.js <report.json> [runUrl]' +
        ' [--github-output]',
    );
    process.exit(2);
  }

  const summary = applyHomeCheck(
    summarize(fs.readFileSync(reportPath, 'utf8')),
    parseHomeCheck(process.env.HOME_CHECK),
    new Date().toISOString().slice(0, 10),
  );
  const markdown = formatMarkdown(summary, runUrl);

  if (!toGithubOutput) {
    process.stdout.write(markdown);
  } else {
    // A delimiter the body cannot contain, so a failure message carrying
    // newlines cannot break out of the heredoc and forge further outputs.
    const delimiter = `SUMMARY_${Date.now()}_${process.pid}`;
    fs.appendFileSync(
      process.env.GITHUB_OUTPUT,
      `markdown<<${delimiter}\n${markdown}\n${delimiter}\n` +
        `checked=${summary.checkedAnything}\n` +
        `healthy=${summary.healthy}\n`,
    );
  }
}
