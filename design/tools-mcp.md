# Tools: wdb MCP

Status: protocol  
Read when: using, registering or changing the repo's own MCP (Grok Build)  

Entry: `wdb_mcp.py`; code: `tools/lib/wdb_mcp/`. A progressive front-end over the real commands in the other catalogs (plus write via doc_patch). Those stay the source of truth. Grok Build loads it from `.grok/config.toml` (server `wdb`, tools `wdb__lookup`, `wdb__check`, `wdb__protocol`, `wdb__write`) once the worktree is trusted. Install once per machine: `pip install -r tools/requirements-mcp.txt` (Python 3.10+). Check it on the PC: `grok mcp doctor wdb`, `grok inspect`.

## Contract

- Replies start `STATUS: PASS` or `STATUS: FAIL (N)`, plain text. A cut one adds `page: A-B of N; more: handle=H` (pages of about 60 lines, `budget=N`); `check` replies `summary:` and `handle:` only.
- `all=true` on a first `lookup` or `check` call returns the whole result in that one reply (no handle). `lookup reads=[{action, path, ...}, ...]` answers several independent reads (any action but `more` / `full`) in one reply, in order (identical reads run once); a bad read fails only itself and `STATUS: FAIL (N)` counts them.
- `lookup action=packet` with no `budget` returns the whole packet in that reply (Approach, core, candidates), not a 60-line page. An explicit `budget=N` still pages. A `reads` batch that includes a packet read does the same when `budget` is omitted. Other actions stay on the 60-line page.
- `xref` treats the pattern as literal text. A pattern that contains `|` fails unless `regex=true` (alternation). Split simple patterns across `reads` entries when each one should stay literal.
- `doc` without `#Heading` is always the outline with line spans (`all=true` only stops it paging); `doc path#Heading` is that full section; the whole file is `lines` with no `start`/`end`.
- The command runs once; a follow-up passes the handle (`action=more` the rest, `full`, `failures`, `files`).
- Handles last 2 hours, one file each in `_logs/gather/mcp/` (safe for several servers). Build runs a check at most 3 times per target per worktree; an explicit `--surface` (Grok Bot) has no limit.
- Refused: commands off the caller's catalog surface (Surf; Build is D), `_logs/` paths (use `action=summary`), images, `notes/`. lookup, check and protocol do not write repo files. wdb__write does (via doc_patch).
- When this server is connected, Build uses it for these jobs. When it is not, run the catalog command the tool wraps (`find.py`, `check.py`, `docs.py`, `session.py`, `slice.py`). `--no-gather` does not change that; it only turns slice gathering off.

## Catalog

| Tool | Does | Surf | Use | A |
|---|---|---|---|---|
| `wdb_mcp.py serve` | stdio MCP server `wdb`: `lookup` (`all=true`, `reads=[...]` batch; func with `pairs`, xref, names (every declared function), lines (no range: the whole file), doc `path#Heading` or no heading for the outline with line spans (also with `all=true`), route, scenes, facade, stat, changed, code_map (script path or system name), task, summary, packet (no budget: the whole packet, not a 60-line page)), `check` (`tool_cli`, `tool_docs`, `script_cap`, `load_graph`, `gd_load`; `all=true`), `protocol` (`now` phase and next actions, `doc situation=`, `suggest query=`, `packet`, `list`; situations in `tools/data/mcp_protocol.json`). `--surface`, `--selftest`. | D | `--help` | N |
| `wdb_mcp.py call` | One tool call from a shell with the same state: `call lookup action=func path=P name=N`, `call lookup handle=f3a9c1`, `reads='[...]'` as JSON; `--help` lists each tool's arguments. No `mcp` package needed. Summary: `mcp-call`. | BD | `--help` | Y |

## Libs and data

| File (under `tools/`) | Owns |
|---|---|
| `lib/wdb_mcp/mcp_core.py` | Handle files, paging, rerun counts, read refusals, running a real command |
| `lib/wdb_mcp/mcp_tools.py` | The four tools over the store; catalog Surf filter |
| `lib/wdb_mcp/mcp_read.py` | File reads for `lookup`: line ranges, doc sections and outlines, Python names |
| `lib/wdb_mcp/mcp_selftest.py` | Selftest cases (serve `--selftest`) |
| `lib/wdb_mcp/mcp_write.py` | wdb__write: apply-by-default doc_patch ops (replace_func, upsert_func, replace_once, ensure_line, write_text, replace_file); silent on success, dry_run=true optional. Empty strings are valid. |
| `data/mcp_protocol.json` | Situation -> `doc#Heading`, phase -> next actions (no rule text) |
| `requirements-mcp.txt` | Optional `mcp` install |
