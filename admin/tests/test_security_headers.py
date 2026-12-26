from __future__ import annotations

import unittest

from fastapi.testclient import TestClient

from admin.app import app


class AdminSecurityGuardTests(unittest.TestCase):
    def setUp(self) -> None:
        self.client = TestClient(app)

    def test_blocks_dns_rebinding_host_header(self) -> None:
        res = self.client.get(
            "/api/validation-summary",
            headers={"Host": "evil-rebinding.attacker.com:8765"},
        )
        self.assertEqual(res.status_code, 403)

    def test_blocks_cross_origin_csrf_on_post(self) -> None:
        res_origin = self.client.post(
            "/api/media/cancel",
            json={"batch_id": "none"},
            headers={"Origin": "https://evil.example.com"},
        )
        self.assertEqual(res_origin.status_code, 403)

        res_fetch_site = self.client.post(
            "/api/media/cancel",
            json={"batch_id": "none"},
            headers={"Sec-Fetch-Site": "cross-site"},
        )
        self.assertEqual(res_fetch_site.status_code, 403)

        res_referer = self.client.post(
            "/api/media/cancel",
            json={"batch_id": "none"},
            headers={"Referer": "https://evil.example.com/attack.html"},
        )
        self.assertEqual(res_referer.status_code, 403)

    def test_allows_localhost_origin_and_sets_security_headers(self) -> None:
        res = self.client.post(
            "/api/media/cancel",
            json={"batch_id": "none"},
            headers={
                "Host": "127.0.0.1:8765",
                "Origin": "http://127.0.0.1:8765",
            },
        )
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.headers.get("X-Frame-Options"), "DENY")
        self.assertEqual(res.headers.get("X-Content-Type-Options"), "nosniff")
        self.assertEqual(res.headers.get("Cache-Control"), "no-store")


if __name__ == "__main__":
    unittest.main()
