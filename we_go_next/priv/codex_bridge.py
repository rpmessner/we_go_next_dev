#!/usr/bin/env python3
"""Question-local app-server transport. Credentials are owned exclusively by Codex.

stdin starts with configuration, then stays open as a lifetime pipe. EOF revokes
local work even if the BEAM task is killed. stdout is normalized JSONL, not CLI
stderr (which may contain private diagnostics).
"""
import json
import os
import queue
import signal
import subprocess
import sys
import tempfile
import threading
import time


def run(config):
    env = os.environ.copy()
    env.pop("OPENAI_API_KEY", None)
    env.pop("CHATGPT_API_KEY", None)
    if config.get("home"):
        env.update(HOME=config["home"], CODEX_HOME=config["home"])
    inbox = queue.Queue()
    with tempfile.TemporaryDirectory(prefix="wgn-question-") as cwd:
        args = [config.get("executable", "codex"), "app-server", "--stdio"]
        settings = {
            "model_provider": "openai", "forced_login_method": "chatgpt",
            "web_search": "disabled", "project_doc_max_bytes": 0,
            "developer_instructions": "", "agents.max_threads": 1, "agents.max_depth": 0,
            "mcp_servers": {
                "analysis": {"url": config["mcp_url"],
                             "default_tools_approval_mode": "approve"}},
        }
        # CLI and thread table overrides MERGE inherited MCP entries. Mask only
        # configuration inside a mount namespace; Codex still owns its normal
        # sign-in/refresh. Never inspect or copy credential files. Fail closed
        # if bwrap is unavailable rather than inheriting unscoped Tools.
        args += ["-c", 'mcp_servers={analysis={url=' + json.dumps(config["mcp_url"]) +
                 ',default_tools_approval_mode="approve"}}']
        for key, value in settings.items():
            # JSON objects are not TOML inline tables; the entire MCP table is
            # supplied through thread/start's config override below instead.
            if key != "mcp_servers":
                args += ["-c", key + "=" + json.dumps(value)]
        for feature in ["plugins", "shell_tool", "multi_agent", "multi_agent_v2", "apps"]:
            args += ["--disable", feature]
        args += config.get("overrides", [])  # Test-only isolated local provider.
        codex_home = env.get("CODEX_HOME", os.path.join(env["HOME"], ".codex"))
        empty_config = os.path.join(cwd, "empty.toml")
        with open(empty_config, "w", encoding="utf-8"):
            pass
        isolated = ["bwrap", "--bind", "/", "/", "--die-with-parent"]
        for path in [os.path.join(codex_home, "config.toml"), "/etc/codex/config.toml"]:
            if os.path.exists(path):
                isolated += ["--ro-bind", empty_config, path]
        args = isolated + ["--"] + args
        with subprocess.Popen(args, cwd=cwd, env=env, start_new_session=True,
                              stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                              stderr=subprocess.DEVNULL, text=True) as process:
            thread = turn = None
            finished = False

            def send(method, params, ident=None):
                message = {"method": method, "params": params}
                if ident is not None:
                    message["id"] = ident
                process.stdin.write(json.dumps(message) + "\n")
                process.stdin.flush()

            def read_output():
                for line in process.stdout:
                    try:
                        inbox.put(json.loads(line))
                    except ValueError:
                        pass
                inbox.put(None)

            def lifetime():
                # A cancel line or EOF means stop. No credentials on this pipe.
                sys.stdin.readline()
                inbox.put({"cancel": True})

            threading.Thread(target=read_output, daemon=True).start()
            threading.Thread(target=lifetime, daemon=True).start()

            def emit(event):
                print(json.dumps(event), flush=True)

            try:
                send("initialize", {"clientInfo": {"name": "wgn_analysis", "version": "1"}}, 1)
                while True:
                    event = inbox.get(timeout=config["timeout_ms"] / 1000)
                    if event is None or event.get("cancel"):
                        return
                    if "error" in event:
                        emit({"error": "Codex app-server request failed"})
                        return
                    ident = event.get("id")
                    result = event.get("result", {})
                    if ident == 1:
                        send("initialized", {})
                        thread_config = {"mcp_servers": settings["mcp_servers"]}
                        thread_config.update(config.get("thread_config", {}))
                        send("thread/start", {"model": config["model"], "ephemeral": True,
                             "approvalPolicy": "never", "sandbox": "read-only", "cwd": cwd,
                             "config": thread_config, "developerInstructions": config["system"]}, 2)
                    elif ident == 2:
                        thread = result["thread"]["id"]
                        send("turn/start", {"threadId": thread, "input": [
                            {"type": "text", "text": config["prompt"]}]}, 3)
                    elif ident == 3:
                        turn = result["turn"]["id"]
                    elif event.get("method"):
                        method = event["method"]
                        params = event.get("params", {})
                        if method == "item/agentMessage/delta":
                            emit({"delta": params["delta"]})
                        elif method == "thread/tokenUsage/updated":
                            usage = params["tokenUsage"]["total"]
                            emit({"usage": usage})
                            if usage["totalTokens"] >= config["token_budget"]:
                                emit({"budget_exceeded": True})
                                return
                        elif method in ["item/started", "item/completed"]:
                            emit({"item_event": method, "item": params.get("item", {})})
                        elif method == "turn/started":
                            turn = params["turn"]["id"]
                        elif method == "turn/completed":
                            finished = True
                            emit({"completed": params["turn"]["status"]})
                            return
                        elif ident is not None:
                            # Never approve shell, file, or other interactive work.
                            process.stdin.write(json.dumps({"id": ident, "error": {
                                "code": -32601, "message": "Unavailable in Analysis"}}) + "\n")
                            process.stdin.flush()
            finally:
                if thread and turn and not finished and process.poll() is None:
                    try:
                        send("turn/interrupt", {"threadId": thread, "turnId": turn}, 99)
                        deadline = time.monotonic() + 2
                        while time.monotonic() < deadline:
                            try:
                                event = inbox.get(timeout=max(0.001, deadline - time.monotonic()))
                            except queue.Empty:
                                break
                            if event is None or event.get("method") == "turn/completed":
                                break
                    except (BrokenPipeError, OSError):
                        pass
                if process.poll() is None:
                    os.killpg(process.pid, signal.SIGTERM)
                try:
                    process.wait(timeout=2)
                except subprocess.TimeoutExpired:
                    os.killpg(process.pid, signal.SIGKILL)
                    process.wait()


if __name__ == "__main__":
    try:
        run(json.loads(sys.stdin.readline()))
    except Exception:
        print(json.dumps({"error": "Codex transport failed"}), flush=True)
