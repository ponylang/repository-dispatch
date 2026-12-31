"""Exercise the packaged action with a local HTTPS endpoint."""

import http.server
import json
import ssl
import subprocess
import threading
import unittest

import yaml


class Metadata(unittest.TestCase):
    def test_workflow_contract(self):
        with open("/action.yml", encoding="utf-8") as source:
            action = yaml.safe_load(source)
        inputs = action["inputs"]
        self.assertEqual(set(inputs), {
            "repository", "token", "event-type", "client-payload"})
        self.assertIs(inputs["event-type"]["required"], True)
        self.assertNotIn("default", inputs["event-type"])
        for key, default in {"token": "${{ github.token }}",
                             "repository": "${{ github.repository }}",
                             "client-payload": "{}"}.items():
            self.assertEqual(inputs[key]["default"], default)
            self.assertFalse(inputs[key].get("required", False))
        self.assertEqual(action["runs"], {"using": "docker", "image": "Dockerfile"})
        self.assertFalse(action.get("outputs"))


class Handler(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        data = self.rfile.read(int(self.headers["Content-Length"]))
        self.server.requests.append(
            (self.path, self.headers["Authorization"], json.loads(data)))
        body = b'' if self.server.status == 204 else b'{"message":"private-detail"}'
        self.send_response(self.server.status)
        if self.server.status == 429:
            self.send_header("Retry-After", "60")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


class Dispatch(unittest.TestCase):
    def setUp(self):
        server = http.server.HTTPServer(("127.0.0.1", 443), Handler)
        self.addCleanup(server.server_close)
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain("/tmp/cert", "/tmp/key")
        server.socket = context.wrap_socket(server.socket, server_side=True)
        server.requests = []
        self.server = server
        worker = threading.Thread(target=server.serve_forever)
        worker.start()
        self.addCleanup(worker.join)
        self.addCleanup(server.shutdown)

    def dispatch(self, status=204, **changes):
        self.server.status = status
        env = {"INPUT_TOKEN": "fixture-token", "INPUT_REPOSITORY": "org/project",
               "INPUT_EVENT-TYPE": "image-pushed", "INPUT_CLIENT-PAYLOAD": "{}",
               "SSL_CERT_FILE": "/tmp/cert"}
        env.update(changes)
        env = {key: value for key, value in env.items() if value is not None}
        result = subprocess.run(["/usr/local/bin/repository-dispatch"],
                                env=env, timeout=15, text=True, capture_output=True)
        for sensitive in ("fixture-token", "private-detail"):
            self.assertNotIn(sensitive, result.stderr + result.stdout)
        return result

    def test_dispatch(self):
        for payload in ({}, {"version": "0.1", "nested": [1, True, None, {"a": "b"}]}):
            result = self.dispatch(**{"INPUT_CLIENT-PAYLOAD": json.dumps(payload)})
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(len(self.server.requests), 1)
            path, auth, body = self.server.requests[0]
            self.assertEqual(path, "/repos/org/project/dispatches")
            self.assertEqual(auth, "Bearer fixture-token")
            expected = {"event_type": "image-pushed", "client_payload": payload}
            self.assertEqual(json.dumps(body, sort_keys=True),
                             json.dumps(expected, sort_keys=True))
            self.server.requests.clear()

    def test_rejection(self):
        for code in (404, 422, 500):
            result = self.dispatch(code)
            self.assertEqual(result.returncode, 1, result.stderr)
            self.assertIn(str(code), result.stderr)
            if code == 404:
                self.assertIn("permission", result.stderr)
            self.assertEqual(len(self.server.requests), 1)
            self.server.requests.clear()

    def test_rate_limit(self):
        result = self.dispatch(429)
        self.assertEqual(result.returncode, 1)
        self.assertIn("rate limit", result.stderr)
        self.assertEqual(len(self.server.requests), 1)

    def test_untrusted_server(self):
        result = self.dispatch(SSL_CERT_FILE=None)
        self.assertEqual(result.returncode, 1)
        self.assertIn("Check for delivery", result.stderr)
        self.assertEqual(self.server.requests, [])

    def test_missing_inputs(self):
        for name in ("token", "repository", "event-type", "client-payload"):
            with self.subTest(name=name):
                result = self.dispatch(**{"INPUT_" + name.upper(): None})
                self.assertEqual(result.returncode, 1)
                self.assertIn(name, result.stderr)
                self.assertEqual(self.server.requests, [])

    def test_local_failure(self):
        for changes, message in [
                ({"INPUT_CLIENT-PAYLOAD": "private-detail"}, "client-payload"),
                ({"SSL_CERT_FILE": "/missing"}, "certificate bundle")]:
            result = self.dispatch(**changes)
            self.assertEqual(result.returncode, 1)
            self.assertIn(message, result.stderr)
            self.assertEqual(self.server.requests, [])


if __name__ == "__main__":
    unittest.main()
