"""Unit tests: `make test`. They call the code directly, with no network and no running server."""

import unittest

from app.main import handle, health


class MainTest(unittest.TestCase):
    def test_health_reports_ok(self):
        self.assertEqual(health(), {"status": "ok"})

    def test_an_unknown_path_is_not_found(self):
        self.assertEqual(handle("GET", "/nope")[0], 404)


if __name__ == "__main__":
    unittest.main()
