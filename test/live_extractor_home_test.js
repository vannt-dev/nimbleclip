'use strict';

const test = require('node:test');
const assert = require('node:assert');

const {
  homeRecord,
  mergeRetries,
} = require('../tool/check_live_extractors_from_home.js');

const today = '2026-12-31';
const summary = (parts) => ({
  passed: [],
  failed: [],
  refused: [],
  skipped: [],
  checkedAnything: true,
  ...parts,
});

test('a check gets the date only on a day it passed', () => {
  const record = homeRecord(
    {
      checkedAt: '2026-12-24',
      passed: {'X video': '2026-12-24', 'YouTube video': '2026-12-24'},
      failed: [],
    },
    summary({
      passed: ['X video'],
      failed: [{name: 'YouTube video', error: 'no video'}],
    }),
    today,
  );

  assert.deepStrictEqual(record, {
    checkedAt: today,
    passed: {'X video': today, 'YouTube video': '2026-12-24'},
    failed: [{name: 'YouTube video', error: 'no video'}],
  });
});

// A home connection is refused as well after enough requests. That says as
// little about the extractor as it does from GitHub: not a failure, not a pass.
test('a check refused at home keeps its old date and is no failure', () => {
  const record = homeRecord(
    {checkedAt: '2026-12-24', passed: {'YouTube video': '2026-12-24'}, failed: []},
    summary({
      passed: ['X video'],
      refused: [{name: 'YouTube video', error: 'youtubeTemporarilyUnavailable'}],
    }),
    today,
  );

  assert.deepStrictEqual(record.passed, {
    'X video': today,
    'YouTube video': '2026-12-24',
  });
  assert.deepStrictEqual(record.failed, []);
});

test('a check that no longer exists leaves the record', () => {
  const record = homeRecord(
    {checkedAt: '2026-12-24', passed: {'Gone site': '2026-12-24'}, failed: []},
    summary({passed: ['X video']}),
    today,
  );

  assert.deepStrictEqual(record.passed, {'X video': today});
});

test('the first record starts from nothing', () => {
  assert.deepStrictEqual(
    homeRecord(null, summary({passed: ['X video']}), today),
    {checkedAt: today, passed: {'X video': today}, failed: []},
  );
});

// With no connection every check fails, which is not every site breaking.
test('a run where nothing passed makes no record', () => {
  assert.throws(
    () =>
      homeRecord(
        null,
        summary({failed: [{name: 'X video', error: 'SocketException'}]}),
        today,
      ),
    /nothing passed/i,
  );
});

test('a failed or refused check that passes the second time has passed', () => {
  const first = summary({
    passed: ['X video'],
    failed: [
      {name: 'YouTube video', error: 'timeout'},
      {name: 'Flickr photo', error: 'timeout'},
    ],
    refused: [{name: 'YouTube Short', error: 'refused'}],
  });
  const merged = mergeRetries(first, [
    // A name is matched as part of another one, so a retry can bring back more
    // checks than the one it was for.
    summary({
      passed: ['YouTube video'],
      failed: [{name: 'YouTube video with captions', error: 'null'}],
    }),
    summary({failed: [{name: 'Flickr photo', error: 'gone'}]}),
    summary({passed: ['YouTube Short']}),
  ]);

  assert.deepStrictEqual(merged.passed, ['X video', 'YouTube video', 'YouTube Short']);
  assert.deepStrictEqual(merged.failed, [{name: 'Flickr photo', error: 'gone'}]);
  assert.deepStrictEqual(merged.refused, []);
});
