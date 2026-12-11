// The application: a request handler with no knowledge of ports or processes, so a unit test
// can call it directly and src/server.mjs or an end-to-end test can put it behind a real socket.

export function health() {
  return { status: 'ok' };
}

export function handle(req, res) {
  const { pathname } = new URL(req.url, 'http://localhost');
  if (req.method === 'GET' && pathname === '/health') return json(res, 200, health());
  if (req.method === 'GET' && pathname === '/') return json(res, 200, { name: '{{PROJECT_NAME}}' });
  return json(res, 404, { error: 'not found' });
}

function json(res, status, body) {
  const text = JSON.stringify(body);
  res.writeHead(status, { 'content-type': 'application/json', 'content-length': Buffer.byteLength(text) });
  res.end(text);
}
