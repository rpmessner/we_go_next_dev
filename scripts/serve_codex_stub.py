#!/usr/bin/env python3
"""Lifetime-pipe local HTTP fixture shared by adapter tests and the offline probe."""
import http.server
import json
import sys
import threading
from probe_codex_analysis import ModelStub

ModelStub.hold = "--hold" in sys.argv
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), ModelStub)
threading.Thread(target=server.serve_forever, daemon=True).start()
print(json.dumps({"port": server.server_port}), flush=True)
def report_started():
    ModelStub.request_started.wait()
    print(json.dumps({"request_started": True}), flush=True)

threading.Thread(target=report_started, daemon=True).start()
try:
    sys.stdin.read()
finally:
    ModelStub.release.set()
    server.shutdown()
    server.server_close()
