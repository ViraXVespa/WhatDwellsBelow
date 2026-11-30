"""wdb__write: apply-by-default wrappers over doc_patch for small local agents.

Silent on success. Optional dry_run=true. Open to any non-refused repo path.
DRY is a process global in doc_patch; this module sets and restores it around
each call. Safe for the current single-threaded stdio server.
Stdout from doc_patch (the "would write" lines) is captured and discarded so
it cannot leak onto the MCP stdio stream.
Empty string is a valid replacement value (presence of the key is what matters).
"""
from __future__ import annotations

import io
import sys
from contextlib import redirect_stdout
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "docs"))
import doc_patch as dp  # noqa: E402

import mcp_core as core  # noqa: E402


_REQUIRED = {
    "replace_func": ("name", "body"),
    "upsert_func": ("name", "body"),
    "replace_once": ("old", "new"),
    "ensure_line": ("line",),
    "write_text": ("text",),
    "replace_file": ("body",),
}


def write(root: Path, op: str, path: str, dry_run: bool = False, **kwargs) -> str:
    """Dispatch one write op. Returns a STATUS: reply string."""
    why = core.denied(path)
    if why:
        return core.fail(why)

    needed = _REQUIRED.get(op)
    if needed is None:
        return core.fail(f"unknown op {op}")
    missing = [k for k in needed if k not in kwargs]  # empty string is a valid value
    if missing:
        return core.fail(f"missing required args for {op}: {', '.join(missing)}")

    target = root / path
    prev = dp.DRY
    sink = io.StringIO()
    try:
        dp.DRY = bool(dry_run)
        with redirect_stdout(sink):
            if op == "replace_func":
                dp.replace_func(target, kwargs["name"], kwargs["body"])
            elif op == "upsert_func":
                dp.upsert_func(target, kwargs["name"], kwargs["body"])
            elif op == "replace_once":
                text = target.read_text(encoding="utf-8-sig")
                new = dp.replace_once(text, kwargs["old"], kwargs["new"], path)
                if new != text:
                    dp.write_text(target, new)
            elif op == "ensure_line":
                dp.ensure_line(target, kwargs["line"], kwargs.get("after"))
            elif op == "write_text":
                dp.write_text(target, kwargs["text"])
            elif op == "replace_file":
                dp.replace_file(target, kwargs["body"])
    except (Exception, SystemExit) as exc:
        return core.fail(str(exc))
    finally:
        dp.DRY = prev

    tag = " (dry-run)" if dry_run else ""
    return "\n".join(core.header("PASS", f"wrote {op} {path}{tag}"))
