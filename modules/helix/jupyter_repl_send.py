#!/usr/bin/env python3
"""Send code from stdin to a running Jupyter kernel.

Output is displayed in a persistent zellij floating pane that accumulates
across consecutive executions, with previous runs dimmed. Falls back to
zellij write-chars if no kernel is found.
"""

import json
import shlex
import subprocess
import sys
import tempfile
from datetime import datetime

OUTPUT_FILE = "/tmp/helix-repl-output.jsonl"


def send_to_kernel(code: str) -> None:
    from jupyter_client import find_connection_file, BlockingKernelClient, KernelManager

    try:
        cf = find_connection_file()
        kc = BlockingKernelClient(connection_file=cf)
        kc.load_connection_file()
        kc.start_channels()
        timeout = 5
    except Exception:
        km = KernelManager()
        km.start_kernel()
        kc = km.client()
        kc.start_channels()
        timeout = 15

    try:
        kc.wait_for_ready(timeout=timeout)
        msg_id = kc.execute(code)

        output_parts = []
        while True:
            try:
                msg = kc.get_iopub_msg(timeout=5)
            except Exception:
                break  # kernel blocking on interactive element (e.g. plt.show)
            if msg["parent_header"].get("msg_id") != msg_id:
                continue
            msg_type = msg["msg_type"]
            content = msg["content"]

            if msg_type == "stream":
                output_parts.append(content["text"])
            elif msg_type == "execute_result":
                output_parts.append(content["data"].get("text/plain", ""))
            elif msg_type == "error":
                output_parts.append("\n".join(content["traceback"]))
            elif msg_type == "status" and content["execution_state"] == "idle":
                break
    finally:
        kc.stop_channels()

    output = "".join(output_parts).strip()
    if output:
        show_output(output)


def render_entries() -> str:
    try:
        with open(OUTPUT_FILE) as f:
            entries = [json.loads(line) for line in f if line.strip()]
    except FileNotFoundError:
        return ""

    try:
        from io import StringIO
        from rich.console import Console

        buf = StringIO()
        console = Console(file=buf, force_terminal=True)

        for i, entry in enumerate(entries):
            is_last = i == len(entries) - 1
            if is_last:
                console.print("--------")
                console.print(
                    f"[bold magenta]OUTPUT[/bold magenta] [dim]{entry['ts']}[/dim]"
                )
                console.print(entry["output"])
            else:
                # Write dim ANSI directly to avoid rich overriding the style
                buf.write(
                    f"\033[2m--------\nOUTPUT {entry['ts']}\n{entry['output']}\n\033[0m"
                )

        return buf.getvalue()
    except Exception:
        return "\n\n".join(f"OUTPUT {e['ts']}\n{e['output']}" for e in entries)


def show_output(output: str) -> None:
    with open(OUTPUT_FILE, "a") as f:
        f.write(
            json.dumps(
                {"output": output, "ts": datetime.now().strftime("%Y-%m-%d %H:%M:%S")}
            )
            + "\n"
        )

    rendered = render_entries()

    with tempfile.NamedTemporaryFile(mode="w", suffix=".txt", delete=False) as f:
        f.write(rendered)
        display_file = f.name

    cmd = f"cat {shlex.quote(display_file)}; rm -f {shlex.quote(display_file)}; read"
    subprocess.run(
        [
            "zellij",
            "run",
            "--floating",
            "--close-on-exit",
            "--",
            "sh",
            "-c",
            cmd,
        ]
    )


def send_via_write_chars(code: str) -> None:
    subprocess.run(["zellij", "ac", "move-focus-or-tab", "right"], check=True)
    subprocess.run(["zellij", "ac", "write-chars", code + "\n"], check=True)
    subprocess.run(["zellij", "ac", "move-focus-or-tab", "left"], check=True)


def main() -> None:
    code = sys.stdin.read()
    if not code.strip():
        return

    try:
        send_to_kernel(code)
    except Exception:
        send_via_write_chars(code)


if __name__ == "__main__":
    main()
