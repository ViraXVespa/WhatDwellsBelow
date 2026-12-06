#!/usr/bin/env python3
"""Movie catalog + recording shared by `shots.py movie` (run_movie.py owns the CLI) and the --refs comparison
(movie_refs.py owns the two-ref worktrees, diff and reel). Neither imports the other: run_movie.py imports
movie_refs.py for --refs, movie_refs.py imports this module to record a movie at a ref, so the movie stack
is a DAG (run_movie -> movie_refs -> movie_lib, run_movie -> movie_lib).
"""
from __future__ import annotations

import json
import re
import shutil
from pathlib import Path

import agent_log
import clip_base
import clip_edit
import run_shot_flow
import run_shots
from agent_log import rel

JOB = "movie"
DATA = "tools/data/movies.json"
HEADER = ("scene", "hud", "zoom", "settle_ms", "seed", "floor", "px", "pz", "cx", "cz")
MARK = re.compile(r"SHOT: mark name=(\S+) frame=(\d+)")

def load(root: Path) -> dict:
    return json.loads((root / DATA).read_text(encoding="utf-8"))

def scenario_flow(root: Path, sc: dict) -> dict:
    """Header keys + setup steps of a scenario; a {flow, state} one is that flow cut at the state, its last shot dropped."""
    if sc.get("flow"):
        flows = run_shot_flow.list_flows(root)
        if sc["flow"] not in flows:
            raise SystemExit("scenario flow %r not in %s" % (sc["flow"], run_shot_flow.FLOW_DIR))
        cut = run_shot_flow.state_flow(flows[sc["flow"]], str(sc.get("state", "")), Path(sc["flow"]))
        if cut is None:
            raise SystemExit("flow %s has no state %r" % (sc["flow"], sc.get("state")))
        return {**{k: cut[k] for k in HEADER if k in cut}, "steps": cut["steps"][:-1] + list(sc.get("steps", []))}
    return {**{k: sc[k] for k in HEADER if k in sc}, "steps": list(sc.get("steps", []))}

def compose(data: dict, name: str, root: Path) -> dict:
    """One shot flow: scenario setup, mark start, timeline, mark end, a closing still (the shot tool needs one)."""
    mv = data["movies"].get(name)
    if mv is None:
        raise SystemExit("no movie %r (have: %s)" % (name, ", ".join(sorted(data["movies"]))))
    sc = data["scenarios"].get(mv.get("scenario", ""))
    if sc is None:
        raise SystemExit("movie %s: no scenario %r" % (name, mv.get("scenario")))
    base = scenario_flow(root, sc)
    head = {**{k: v for k, v in base.items() if k != "steps"}, **{k: mv[k] for k in HEADER if k in mv}}
    fps = int(mv.get("fps", 30))
    return {"about": "movie %s: %s" % (name, mv.get("about", "")), **head, "width": int(mv.get("width", 1280)),
            "height": int(mv.get("height", 720)), "fixed_fps": fps,
            "steps": base["steps"] + [{"op": "mark", "name": "start"}] + list(mv["timeline"])
            + [{"op": "mark", "name": "end"}, {"op": "shot", "name": "end"}]}

def marks(lines: list[str]) -> dict[str, int]:
    return {m.group(1): int(m.group(2)) for m in (MARK.search(x) for x in lines) if m}

def cut(raw: Path, at: dict[str, int], fps: int, out: Path, size: tuple[int, int] = (0, 0)) -> tuple[int, int]:
    """Encode raw/f%08d.png from the start mark to the end mark; returns (first frame, count)."""
    have = sorted(int(p.stem[1:]) for p in raw.glob("f[0-9]*.png"))
    if not have:
        raise SystemExit("movie maker wrote no frames in %s" % raw)
    first = max(have[0], min(at.get("start", have[0]), have[-1]))
    last = max(first, min(at.get("end", have[-1]), have[-1]))
    clip_base.encode_seq(raw / "f%08d.png", fps, first, last - first + 1, out, size)
    return first, last - first + 1

def record_movie(root: Path, data: dict, name: str, game: Path, out: Path, timeout_sec: int = 1800,
                 keep_raw: bool = False, args=None) -> int:
    """Record one movie with the shot tool and cut it between its marks (the `shots.py movie NAME` run).
    Returns the exit code (0 PASS). args is the CLI namespace when run from run_movie.main (for the log line)."""
    flow = compose(data, name, root)
    work = out.parent
    work.mkdir(parents=True, exist_ok=True)
    (work / "movie-flow.json").write_text(json.dumps(flow, indent=1) + "\n", encoding="utf-8")
    raw = work / "raw"
    shutil.rmtree(raw, ignore_errors=True)
    raw.mkdir()
    ns = run_shots.build_parser().parse_args(["--steps", str(work / "movie-flow.json"), "--frames-dir", str(work), "--out", str(work / "end.png"),
                                              "--movie", str(raw / "f.png"), "--timeout-sec", str(timeout_sec)])
    res = run_shots.capture(ns, game, set())
    at = marks(res.get("lines", []))
    lines = ["movie %s scenario=%s game=%s" % (name, data["movies"][name].get("scenario"), game)] + res.get("lines", [])[-12:] + res.get("errors", [])[:5]
    if not res.get("ok") or "end" not in at:
        return agent_log.finish(JOB, root, "\n".join(lines), "FAIL", args=args, movie=name, band=res.get("band"))
    first, n = cut(raw, at, int(flow["fixed_fps"]), out, (int(flow["width"]), int(flow["height"])))
    if not keep_raw:
        shutil.rmtree(raw)
    got = clip_edit.info(out)
    lines.append("frames %d..%d (%d) -> %s %s" % (first, first + n - 1, n, rel(root, out), json.dumps(got)))
    return agent_log.finish(JOB, root, "\n".join(lines), "PASS", args=args, movie=name, out=rel(root, out), frames=n, sec=got["sec"], mb=got["mb"])
