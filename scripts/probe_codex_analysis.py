#!/usr/bin/env python3
"""Offline Codex exec probe: real CLI, loopback model stub, isolated empty home.

Never uses the operator's credentials, provider, MCP config, or subscription.
Run: python3 scripts/probe_codex_analysis.py
"""
import http.server
import json
import os
import queue
import subprocess
import tempfile
import threading


class ModelStub(http.server.BaseHTTPRequestHandler):
    tool_calls = 0
    model_calls = 0
    hold = False
    request_started = threading.Event()
    release = threading.Event()

    def log_message(self, *_args):
        pass

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
        if self.path == "/mcp":
            self.mcp(body)
            return
        if self.path != "/v1/responses":
            self.send_error(404)
            return
        type(self).model_calls += 1
        type(self).request_started.set()
        if type(self).hold:
            type(self).release.wait(10)
        message = {
            "type": "message", "id": "msg_probe", "role": "assistant",
            "status": "completed", "content": [{
                "type": "output_text", "text": "Offline probe answer.", "annotations": []
            }]
        }
        if type(self).model_calls == 1:
            tools = body.get("tools", [])
            namespace = next((t for t in tools if t.get("name") == "mcp__analysis"), None)
            if namespace is not None:
                assert any(tool["name"] == "list_pulls" for tool in namespace["tools"])
                message = {"type": "function_call", "id": "fc_probe", "call_id": "call_probe",
                           "namespace": "mcp__analysis", "name": "list_pulls", "arguments": "{}"}
            else:
                # Astra carries Tool definitions in additional_tools and invokes
                # deferred MCP Tools through its CLI-owned JS orchestrator.
                assert any(x.get("type") == "additional_tools" for x in body["input"])
                message = {"type": "custom_tool_call", "id": "fc_probe", "call_id": "call_probe",
                           "namespace": "functions", "name": "exec",
                           "input": "text(await tools.mcp__analysis__list_pulls({}));"}
        events = [
            {"type": "response.created", "response": {"id": "resp_probe"}},
            {"type": "response.output_item.added", "output_index": 0, "item": message},
            {"type": "response.output_text.delta", "item_id": "msg_probe",
             "output_index": 0, "content_index": 0, "delta": "Offline probe answer."},
            {"type": "response.output_item.done", "output_index": 0, "item": message},
            {"type": "response.completed", "response": {
                "id": "resp_probe", "status": "completed", "output": [message],
                "usage": {"input_tokens": 100, "output_tokens": 10, "total_tokens": 110,
                          "input_tokens_details": {"cached_tokens": 20},
                          "output_tokens_details": {"reasoning_tokens": 3}}
            }}
        ]
        if message["type"] in ["function_call", "custom_tool_call"]:
            events = [event for event in events if event["type"] != "response.output_text.delta"]
        data = "".join("data: " + json.dumps(event) + "\n\n" for event in events).encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        try:
            self.wfile.write(data)
        except BrokenPipeError:
            pass  # Expected when the interrupted client closes its HTTP stream.

    def mcp(self, body):
        if "id" not in body:
            self.send_response(202)
            self.end_headers()
            return
        method = body["method"]
        if method == "initialize":
            result = {"protocolVersion": "2024-11-05", "capabilities": {"tools": {}},
                      "serverInfo": {"name": "offline-analysis-stub", "version": "1"}}
        elif method == "tools/list":
            result = {"tools": [{"name": "list_pulls", "description": "Offline fixture",
                                  "inputSchema": {"type": "object", "properties": {}}}]}
        elif method == "tools/call":
            type(self).tool_calls += 1
            result = {"content": [{"type": "text", "text": "{\"pulls\": []}"}]}
        else:
            result = {}
        data = json.dumps({"jsonrpc": "2.0", "id": body["id"], "result": result}).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


def app_server_probe(home, overrides, env):
    """Exercise real streaming and turn/interrupt against the loopback model."""
    ModelStub.model_calls = 0
    ModelStub.tool_calls = 0
    with subprocess.Popen(["codex", "app-server", "--stdio", *overrides], cwd=home,
                          env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL, text=True) as process:
        inbox = queue.Queue()

        def read_stdout():
            for line in process.stdout:
                inbox.put(json.loads(line))

        threading.Thread(target=read_stdout, daemon=True).start()

        def send(method, params, ident=None):
            message = {"method": method, "params": params}
            if ident is not None:
                message["id"] = ident
            process.stdin.write(json.dumps(message) + "\n")
            process.stdin.flush()

        def response(ident):
            while True:
                event = inbox.get(timeout=15)
                if event.get("id") == ident:
                    assert "error" not in event, event
                    return event["result"]

        def completion():
            events = []
            while True:
                event = inbox.get(timeout=15)
                events.append(event)
                if event.get("method") == "turn/completed":
                    return events

        try:
            send("initialize", {"clientInfo": {"name": "wgn_probe", "version": "1"}}, 1)
            response(1)
            send("initialized", {})
            send("thread/start", {"model": "offline-probe", "ephemeral": True,
                                  "approvalPolicy": "never", "sandbox": "read-only"}, 2)
            thread = response(2)["thread"]["id"]
            send("turn/start", {"threadId": thread, "input": [
                {"type": "text", "text": "Call list_pulls, then answer."}]}, 3)
            response(3)
            events = completion()
            methods = {e.get("method") for e in events}
            assert "item/agentMessage/delta" in methods, events
            assert "thread/tokenUsage/updated" in methods, events
            assert any(e.get("params", {}).get("item", {}).get("type") == "mcpToolCall"
                       for e in events), events
            assert events[-1]["params"]["turn"]["status"] == "completed", events
            assert ModelStub.tool_calls == 1

            ModelStub.hold = True
            ModelStub.request_started.clear()
            send("turn/start", {"threadId": thread, "input": [
                {"type": "text", "text": "Wait for cancellation."}]}, 4)
            turn = response(4)["turn"]["id"]
            assert ModelStub.request_started.wait(10)
            send("turn/interrupt", {"threadId": thread, "turnId": turn}, 5)
            assert response(5) == {}
            interrupted = completion()
            assert interrupted[-1]["params"]["turn"]["status"] == "interrupted", interrupted
            return {"stream_methods": sorted(m for m in methods if m),
                    "interrupt_status": "interrupted", "cost_usd": None}
        finally:
            ModelStub.release.set()
            process.terminate()
            process.wait(timeout=10)


def main():
    with tempfile.TemporaryDirectory(prefix="wgn-codex-probe-", ignore_cleanup_errors=True) as home:
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), ModelStub)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        try:
            env = {**os.environ, "CODEX_HOME": home, "HOME": home}
            env.pop("OPENAI_API_KEY", None)
            env.pop("CHATGPT_API_KEY", None)
            result = subprocess.run([
                "codex", "exec", "--json", "--ephemeral", "--skip-git-repo-check",
                "--ignore-rules", "--sandbox", "read-only", "--model", "offline-probe",
                "--disable", "plugins", "--disable", "tool_search",
                "--disable", "shell_tool", "--disable", "multi_agent",
                "--disable", "multi_agent_v2", "--disable", "apps",
                "-c", 'mcp_servers.analysis.default_tools_approval_mode="approve"',
                "-c", f'mcp_servers.analysis.url="http://127.0.0.1:{server.server_port}/mcp"',
                "-c", 'model_provider="wgn_stub"',
                "-c", 'model_providers.wgn_stub.name="Offline stub"',
                "-c", 'model_providers.wgn_stub.wire_api="responses"',
                "-c", 'model_providers.wgn_stub.requires_openai_auth=false',
                "-c", 'model_providers.wgn_stub.request_max_retries=0',
                "-c", 'model_providers.wgn_stub.stream_max_retries=0',
                "-c", f'model_providers.wgn_stub.base_url="http://127.0.0.1:{server.server_port}/v1"',
                "Call list_pulls once, then return the stubbed answer."
            ], cwd=home, env=env,
                capture_output=True, text=True, timeout=30, check=False)
            if result.returncode:
                raise RuntimeError(result.stderr + result.stdout)
            events = [json.loads(line) for line in result.stdout.splitlines()]
            assert any(e.get("type") == "item.completed" and
                       e.get("item", {}).get("text") == "Offline probe answer." for e in events)
            usage = next(e["usage"] for e in events if e.get("type") == "turn.completed")
            assert usage == {"input_tokens": 200, "cached_input_tokens": 40,
                             "cache_write_input_tokens": 0, "output_tokens": 20,
                             "reasoning_output_tokens": 6}, usage
            assert ModelStub.tool_calls == 1, events
            assert ModelStub.model_calls == 2
            assert any(e.get("item", {}).get("type") == "mcp_tool_call" for e in events)
            # Reuse only explicit isolated-provider overrides, never the operator config.
            overrides = result.args[result.args.index("--disable"): -1]
            app_server = app_server_probe(
                home, overrides, env)
            print(json.dumps({"offline": True, "exec_events": events,
                              "app_server": app_server, "cost_usd": None}, indent=2))
        finally:
            server.shutdown()
            server.server_close()


if __name__ == "__main__":
    main()
