"""End-to-end tests: `make e2e`. They start the real server on a free port and call it over HTTP."""

import json
import threading
import unittest
from http.client import HTTPConnection

from app.server import create_server


class HealthTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = create_server(0)
        cls.thread = threading.Thread(target=cls.server.serve_forever)
        cls.thread.start()

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.thread.join()
        cls.server.server_close()

    def get(self, path):
        connection = HTTPConnection("127.0.0.1", self.server.server_port, timeout=10)
        try:
            connection.request("GET", path)
            response = connection.getresponse()
            return response.status, json.loads(response.read())
        finally:
            connection.close()

    def test_health_answers_200_with_status_ok(self):
        self.assertEqual(self.get("/health"), (200, {"status": "ok"}))

    def test_an_unknown_path_answers_404(self):
        self.assertEqual(self.get("/nope")[0], 404)


if __name__ == "__main__":
    unittest.main()
