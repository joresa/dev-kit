// End-to-end tests: `make e2e`. They start the real server on a free port and talk to it over HTTP.
import assert from 'node:assert/strict';
import { after, before, test } from 'node:test';
import { start } from '../src/server.mjs';

let server;
let base;

before(async () => {
  server = await start(0);
  base = `http://localhost:${server.address().port}`;
});

after(() => new Promise((resolve) => server.close(resolve)));

test('GET /health answers 200 with status ok', async () => {
  const res = await fetch(`${base}/health`);
  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), { status: 'ok' });
});

test('an unknown path answers 404', async () => {
  const res = await fetch(`${base}/nope`);
  assert.equal(res.status, 404);
});
