// Starts the app on a port. `start(0)` picks a free port, which is what the end-to-end test uses.
import { createServer } from 'node:http';
import { pathToFileURL } from 'node:url';
import { handle } from './app.mjs';

export function start(port = Number(process.env.PORT ?? 3000)) {
  return new Promise((resolve, reject) => {
    const server = createServer(handle);
    server.once('error', reject);
    server.listen(port, () => resolve(server));
  });
}

// Run directly (`npm run dev`, `npm start`), not when imported by a test.
if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const server = await start();
  console.log(`listening on http://localhost:${server.address().port}`);
}
