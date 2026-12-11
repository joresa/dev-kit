// Unit tests: `make test`. They call the code directly, with no network and no running server.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { health } from '../src/app.mjs';

test('health reports ok', () => {
  assert.deepEqual(health(), { status: 'ok' });
});
