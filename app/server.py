"""Tiny medicine-ordering service. An order fails if the supplier is slower than our timeout."""
import json, os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

def order_status(env):
    if env.get("INJECT_FAULT") == "true":          # deliberate bug for the rollback drill
        return 500
    timeout = float(env.get("ORDER_TIMEOUT_SECONDS", "5"))
    latency = float(env.get("SUPPLIER_LATENCY_SECONDS", "8"))
    return 201 if latency <= timeout else 503

class Handler(BaseHTTPRequestHandler):
    def reply(self, code, body):
        data = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == "/health":
            self.reply(200, {"ok": True})
        elif self.path == "/version":
            self.reply(200, {"version": os.getenv("VERSION", "dev")})
        else:
            self.reply(404, {})

    def do_POST(self):
        if self.path != "/order":
            return self.reply(404, {})
        code = order_status(os.environ)
        self.reply(code, {"accepted": code == 201})

if __name__ == "__main__":
    ThreadingHTTPServer(("", 8080), Handler).serve_forever()
