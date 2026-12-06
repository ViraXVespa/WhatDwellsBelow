#!/usr/bin/env python3
"""Generate interactive dependency graphs for the game and tools.

Local: python tools/release.py graphs --out _out/graphs
CI:    called with --out site/graphs

Writes:
  index.html, game.html, tools.html
  game/          (full gdhealth bundle)
  tools/         (machine-readable tools health from py-code-visualizer + jscpd)
  tools.json     (simple import map)
"""

import argparse
import ast
import json
import os
import platform
import re
import shutil
import ssl
import subprocess
import sys
import tarfile
import urllib.request
import urllib.error
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))  # tools/lib; boot adds every area dir
import agent_log  # noqa: E402

CACHE_DIR = Path.home() / ".cache" / "wdb-graphs"
GDHEALTH_API = "https://api.github.com/repos/q-rault/gdhealth/releases/latest"
GDHEALTH_TAG_API = "https://api.github.com/repos/q-rault/gdhealth/releases/tags/{tag}"
GDHEALTH_FALLBACK_TAG = "v0.3.7"

JSCPD_API = "https://api.github.com/repos/kucherenko/jscpd/releases/latest"
JSCPD_FALLBACK_TAG = "v5.2.0"

# py-code-visualizer ships on PyPI, not as a GitHub release binary, so it is
# installed with pip into the cache (pinned to the version the Pages workflow
# uses). The command prefers a py-code-visualizer already on PATH (the Pages
# workflow installs it with `pip install --user`) and only installs its own
# copy when none is found.
PY_CODE_VISUALIZER_VERSION = "2.3.1"


def _urlopen(req: urllib.request.Request):
    """urlopen that falls back to unverified SSL on Windows cert problems."""
    try:
        return urllib.request.urlopen(req)
    except urllib.error.URLError as exc:
        if "CERTIFICATE_VERIFY_FAILED" in str(exc):
            print("warning: SSL verification failed; retrying without verification")
            ctx = ssl._create_unverified_context()
            return urllib.request.urlopen(req, context=ctx)
        raise


def _download(url: str, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    req = urllib.request.Request(url, headers={"User-Agent": "wdb-graphs"})
    with _urlopen(req) as resp, open(dest, "wb") as f:
        f.write(resp.read())


def _platform_asset(assets: list[dict]) -> dict | None:
    """Pick the release asset that matches the current OS/arch."""
    system = platform.system().lower()
    machine = platform.machine().lower()

    if machine in ("x86_64", "amd64"):
        arch = "x86_64"
    elif machine in ("aarch64", "arm64"):
        arch = "aarch64"
    else:
        arch = machine

    # Prefer the most specific match first
    prefer: list[str] = []
    if system == "windows":
        if arch == "x86_64":
            prefer = ["windows-x64", "x64-msvc", "win64"]
        else:
            prefer = ["windows-arm64", "arm64-msvc", "win-arm64"]
        prefer.append("windows")
    elif system == "linux":
        prefer = [f"{arch}-unknown-linux", "linux"]
    elif system == "darwin":
        prefer = [f"{arch}-apple-darwin", "darwin", "macos"]

    # The generic needles ("linux", "darwin", "windows") must not match an
    # asset built for another arch (a jscpd "linux" hit once picked the
    # arm64 archive on an x86_64 box, which then failed with Exec format
    # error). Skip assets naming the wrong arch.
    if arch == "x86_64":
        wrong_arch = ("arm64", "aarch64")
    elif arch == "aarch64":
        wrong_arch = ("x86_64", "amd64", "x64")
    else:
        wrong_arch = ()
    for needle in prefer:
        for a in assets:
            name = a.get("name", "").lower()
            if wrong_arch and any(w in name for w in wrong_arch):
                continue
            if needle in name and name.endswith((".tar.gz", ".zip", ".tgz")):
                return a
    return None


def _place_extracted(extracted: Path, dest_bin: Path) -> None:
    """Move an extracted member into place (shared by the zip and tar branches)."""
    dest_bin.parent.mkdir(parents=True, exist_ok=True)
    shutil.move(str(extracted), dest_bin)


def _extract_binary(archive: Path, dest_bin: Path, binary_name: str) -> None:
    """Extract a named binary from a tar.gz or zip into dest_bin."""
    if archive.name.endswith(".zip"):
        with zipfile.ZipFile(archive) as zf:
            for info in zf.infolist():
                if info.filename.endswith(binary_name) or info.filename.endswith(binary_name + ".exe"):
                    zf.extract(info, archive.parent)
                    _place_extracted(archive.parent / info.filename, dest_bin)
                    return
    else:
        with tarfile.open(archive, "r:gz") as tf:
            for member in tf.getmembers():
                if member.name.endswith(binary_name) or member.name.endswith(binary_name + ".exe"):
                    tf.extract(member, archive.parent)
                    _place_extracted(archive.parent / member.name, dest_bin)
                    return
    raise SystemExit(f"no {binary_name} binary found inside {archive.name}")


def ensure_binary(name: str, api: str, fallback_tag: str, binary_name: str) -> Path:
    """Generic downloader/cacher for a GitHub release binary."""
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    version_file = CACHE_DIR / f"{name}.version"
    bin_name = binary_name + (".exe" if platform.system().lower() == "windows" else "")
    dest_bin = CACHE_DIR / bin_name

    try:
        req = urllib.request.Request(api, headers={"User-Agent": "wdb-graphs"})
        with _urlopen(req) as resp:
            release = json.load(resp)
    except Exception as exc:  # noqa: BLE001
        if dest_bin.is_file():
            print(f"warning: could not check latest {name} ({exc}); using cached binary")
            return dest_bin
        raise SystemExit(f"could not fetch {name} release info: {exc}") from exc

    latest_tag = release.get("tag_name", "")
    cached_tag = version_file.read_text(encoding="utf-8").strip() if version_file.is_file() else ""

    if dest_bin.is_file() and cached_tag == latest_tag:
        if platform.system().lower() != "windows":
            dest_bin.chmod(0o755)
        return dest_bin

    asset = _platform_asset(release.get("assets", []))
    if asset is None:
        print(
            f"notice: {name} {latest_tag} has no binary for {platform.system()} {platform.machine()}; "
            f"falling back to pinned {fallback_tag}"
        )
        if dest_bin.is_file() and cached_tag == fallback_tag:
            if platform.system().lower() != "windows":
                dest_bin.chmod(0o755)
            return dest_bin
        try:
            tag_api = api.replace("/latest", f"/tags/{fallback_tag}")
            req = urllib.request.Request(tag_api, headers={"User-Agent": "wdb-graphs"})
            with _urlopen(req) as resp:
                release = json.load(resp)
        except Exception as exc:  # noqa: BLE001
            raise SystemExit(f"could not fetch {name} {fallback_tag} release info: {exc}") from exc
        latest_tag = release.get("tag_name", fallback_tag)
        asset = _platform_asset(release.get("assets", []))
        if asset is None:
            raise SystemExit(f"no suitable binary for {name} in {latest_tag}")

    print(f"downloading {name} {latest_tag} ({asset['name']})...")
    archive = CACHE_DIR / asset["name"]
    _download(asset["browser_download_url"], archive)
    _extract_binary(archive, dest_bin, binary_name)
    archive.unlink(missing_ok=True)
    if platform.system().lower() != "windows":
        dest_bin.chmod(0o755)
    version_file.write_text(latest_tag + "\n", encoding="utf-8")
    return dest_bin


def ensure_gdhealth() -> Path:
    return ensure_binary("gdhealth", GDHEALTH_API, GDHEALTH_FALLBACK_TAG, "gdhealth")


def ensure_jscpd() -> Path:
    return ensure_binary("jscpd", JSCPD_API, JSCPD_FALLBACK_TAG, "jscpd")


def ensure_py_code_visualizer() -> Path:
    """Return a py-code-visualizer console script to run.

    Prefers one already on PATH (the Pages workflow installs it with
    `pip install --user`); otherwise installs the pinned version with pip
    into the graphs cache, next to the gdhealth/jscpd binaries, and returns
    that script. Never touches the user's site-packages.

    A `pip install --target` console script only runs with its target dir on
    PYTHONPATH, so when the cached copy is used the callers must run it
    through `_run_pcv` (which sets that up); the PATH copy needs no setup.
    """
    global _PCV_TARGET
    found = shutil.which("py-code-visualizer")
    if found:
        _PCV_TARGET = None
        return Path(found)
    target = CACHE_DIR / f"py-code-visualizer-{PY_CODE_VISUALIZER_VERSION}"
    if platform.system().lower() == "windows":
        script = target / "Scripts" / "py-code-visualizer.exe"
    else:
        script = target / "bin" / "py-code-visualizer"
    if script.is_file():
        if platform.system().lower() != "windows":
            script.chmod(0o755)
        _PCV_TARGET = target
        return script
    print(f"installing py-code-visualizer {PY_CODE_VISUALIZER_VERSION} into {target} ...")
    cmd = [
        sys.executable,
        "-m",
        "pip",
        "install",
        "--target",
        str(target),
        f"py-code-visualizer=={PY_CODE_VISUALIZER_VERSION}",
    ]
    try:
        subprocess.run(cmd, check=True)
    except Exception as exc:  # noqa: BLE001
        raise SystemExit(
            f"could not install py-code-visualizer {PY_CODE_VISUALIZER_VERSION} "
            f"(pip failed: {exc}); install it yourself with "
            f"`pip install py-code-visualizer=={PY_CODE_VISUALIZER_VERSION}` "
            "and re-run"
        ) from exc
    if not script.is_file():
        raise SystemExit(
            f"pip installed py-code-visualizer but {script} is missing; "
            "install it yourself with "
            f"`pip install py-code-visualizer=={PY_CODE_VISUALIZER_VERSION}` "
            "and re-run"
        )
    if platform.system().lower() != "windows":
        script.chmod(0o755)
    _PCV_TARGET = target
    return script


_PCV_TARGET: Path | None = None


def _run_pcv(bin_path: Path, args: list[str], **kwargs) -> subprocess.CompletedProcess:
    """Run py-code-visualizer with the env its install needs.

    The cached `pip install --target` copy needs its target dir on
    PYTHONPATH (its console script imports pyvisualizer from there); a PATH
    copy (pip --user, venv) needs nothing extra.
    """
    env = dict(os.environ)
    if _PCV_TARGET is not None:
        old = env.get("PYTHONPATH", "")
        env["PYTHONPATH"] = str(_PCV_TARGET) + (os.pathsep + old if old else "")
    return subprocess.run([str(bin_path), *args], env=env, **kwargs)


def run_gdhealth(root: Path, out_dir: Path) -> None:
    """Run gdhealth health (default bundle location) and copy all artifacts."""
    bin_path = ensure_gdhealth()
    default_bundle = root / "reports" / "code-health"

    if default_bundle.exists():
        shutil.rmtree(default_bundle)

    cmd = [str(bin_path), "health", "--root", str(root)]
    subprocess.run(cmd, check=True, cwd=root)

    if not default_bundle.is_dir():
        raise SystemExit(f"gdhealth health did not produce {default_bundle}")

    game_dir = out_dir / "game"
    if game_dir.exists():
        shutil.rmtree(game_dir)
    shutil.copytree(default_bundle, game_dir)

    html = None
    for candidate in (
        game_dir / "browser" / "index.html",
        game_dir / "index.html",
        next(game_dir.rglob("index.html"), None),
        next(game_dir.glob("*.html"), None),
    ):
        if candidate and candidate.is_file():
            html = candidate
            break
    if html:
        shutil.copy2(html, out_dir / "game.html")
    else:
        html_tmp = out_dir / "_gdhealth_html"
        if html_tmp.exists():
            shutil.rmtree(html_tmp)
        html_tmp.mkdir(parents=True)
        subprocess.run(
            [str(bin_path), "graph", "--root", str(root), "--format", "emerge-html", "--output", str(html_tmp)],
            check=True,
            cwd=root,
        )
        for candidate in (
            html_tmp / "index.html",
            html_tmp / "browser" / "index.html",
            next(html_tmp.rglob("*.html"), None),
        ):
            if candidate and candidate.is_file():
                shutil.copy2(candidate, out_dir / "game.html")
                break
        shutil.rmtree(html_tmp)

    shutil.rmtree(default_bundle)
    print(f"game health bundle -> {game_dir} (and game.html)")


def _python_imports(path: Path) -> list[str]:
    try:
        tree = ast.parse(path.read_text(encoding="utf-8"), filename=str(path))
    except (SyntaxError, UnicodeDecodeError):
        return []
    imports: list[str] = []
    for node in ast.walk(tree):
        if isinstance(node, ast.Import):
            for alias in node.names:
                imports.append(alias.name)
        elif isinstance(node, ast.ImportFrom):
            if node.module:
                imports.append(node.module)
    return imports


def run_codegraph(tools_dir: Path, out_dir: Path) -> None:
    """Interactive tools graph + simple import map (unchanged)."""
    out_html = out_dir / "tools.html"
    bin_path = ensure_py_code_visualizer()
    _run_pcv(
        bin_path,
        [
            "visualize",
            str(tools_dir),
            "-o",
            str(out_html),
            "--max-nodes",
            "200",
        ],
        check=True,
    )

    import_map: dict[str, list[str]] = {}
    for py in tools_dir.rglob("*.py"):
        if "__pycache__" in py.parts:
            continue
        rel = py.relative_to(tools_dir).as_posix()
        import_map[rel] = _python_imports(py)
    (out_dir / "tools.json").write_text(
        json.dumps(import_map, indent=2) + "\n", encoding="utf-8"
    )
    print(f"tools graph -> {out_html} + tools.json")


def _scc_cycles(nodes: list[str], edges: list[tuple[str, str]]) -> list[list[str]]:
    """Strongly connected components that are cycles: >1 node, or a self-loop.

    Used for both the call graph (py-code-visualizer json edges) and the
    import graph. Each cycle is a sorted list of node ids, cycles sorted.
    """
    graph: dict[str, list[str]] = {n: [] for n in nodes}
    for a, b in edges:
        if a in graph and b in graph:
            graph[a].append(b)
    counter = [0]
    stack: list[str] = []
    lowlink: dict[str, int] = {}
    index: dict[str, int] = {}
    on_stack: dict[str, bool] = {}
    result: list[list[str]] = []
    for root in nodes:
        if root in index:
            continue
        work: list[tuple[str, int]] = [(root, 0)]
        while work:
            node, child_i = work[-1]
            if child_i == 0:
                index[node] = counter[0]
                lowlink[node] = counter[0]
                counter[0] += 1
                stack.append(node)
                on_stack[node] = True
            recursed = False
            neighbors = graph.get(node, [])
            for i in range(child_i, len(neighbors)):
                nxt = neighbors[i]
                if nxt not in index:
                    work[-1] = (node, i + 1)
                    work.append((nxt, 0))
                    recursed = True
                    break
                elif on_stack.get(nxt):
                    lowlink[node] = min(lowlink[node], index[nxt])
            if recursed:
                continue
            work.pop()
            if work:
                parent = work[-1][0]
                lowlink[parent] = min(lowlink[parent], lowlink[node])
            if lowlink[node] == index[node]:
                comp: list[str] = []
                while True:
                    w = stack.pop()
                    on_stack[w] = False
                    comp.append(w)
                    if w == node:
                        break
                if len(comp) > 1 or comp[0] in graph.get(comp[0], []):
                    result.append(sorted(comp))
    return sorted(result)


def _entry_mains(tools_dir: Path) -> set[str]:
    """Node ids of `main` functions the dispatcher calls.

    Parses every entry's COMMANDS table (subcommand -> lib module) and every
    MODULE assignment (single-module entry -> lib module). The call graph
    cannot see the dispatch (boot.entries / boot.forward), so without this
    every subcommand module's main would look dead.
    """
    mains: set[str] = set()

    def add_module(mod: str) -> None:
        # The graph names a function lib.<stem>.<func>, except when the stem
        # is ambiguous, when it keeps the area (lib.<area>.<stem>.<func>);
        # cover both forms.
        area, _, stem = mod.rpartition("/")
        mains.add("lib." + stem + ".main")
        if area:
            mains.add("lib." + area.replace("/", ".") + "." + stem + ".main")

    for path in tools_dir.rglob("*.py"):
        if "__pycache__" in path.parts:
            continue
        try:
            tree = ast.parse(path.read_text(encoding="utf-8"), filename=str(path))
        except (SyntaxError, UnicodeDecodeError):
            continue
        for node in ast.walk(tree):
            if isinstance(node, ast.Assign):
                names = [t.id for t in node.targets if isinstance(t, ast.Name)]
                if "COMMANDS" in names and isinstance(node.value, ast.List):
                    for elt in node.value.elts:
                        if isinstance(elt, (ast.Tuple, ast.List)) and len(elt.elts) >= 2:
                            mod = elt.elts[1]
                            if isinstance(mod, ast.Constant) and isinstance(mod.value, str):
                                add_module(mod.value)
                elif "MODULE" in names and isinstance(node.value, ast.Constant):
                    if isinstance(node.value.value, str):
                        add_module(node.value.value)
            elif isinstance(node, ast.Call):
                func = node.func
                if (
                    isinstance(func, ast.Attribute)
                    and func.attr == "forward"
                    and isinstance(func.value, ast.Name)
                    and func.value.id == "boot"
                    and len(node.args) >= 2
                    and isinstance(node.args[1], ast.Constant)
                    and isinstance(node.args[1].value, str)
                ):
                    add_module(node.args[1].value)
    return mains


def _load_allowlist(tools_dir: Path) -> dict:
    """Findings verified as legit, from tools/data/tools_health_allow.json.

    Missing file means nothing is allowlisted yet. An unreadable file warns
    and is treated as empty, so a bad edit fails open (the findings return)
    rather than failing the command.
    """
    path = tools_dir / "data" / "tools_health_allow.json"
    if not path.is_file():
        return {}
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (json.JSONDecodeError, UnicodeDecodeError):
        print(f"warning: tools health allowlist unreadable: {path}")
        return {}


def _allowlisted(finding: dict, allow: dict) -> dict | None:
    """The allowlist entry that covers this finding, or None.

    dead_code matches on the function id; cycles match on the sorted node
    list; clones match on the two file basenames and the line count, in
    either order (jscpd reports basenames, so a same-name pair in another
    directory could collide -- the reason field names the pair, and a
    collision would only hide a clone of the same shape).
    """
    kind = finding.get("kind")
    if kind == "dead_code":
        for entry in allow.get("dead_code", []):
            if entry.get("function") == finding.get("function"):
                return entry
    elif kind == "cycle":
        want = sorted(finding.get("cycle", []))
        for entry in allow.get("cycles", []):
            if sorted(entry.get("cycle", [])) == want:
                return entry
    elif kind == "import_cycle":
        want = sorted(finding.get("cycle", []))
        for entry in allow.get("import_cycles", []):
            if sorted(entry.get("cycle", [])) == want:
                return entry
    elif kind == "clone":
        names = {finding["firstFile"]["name"], finding["secondFile"]["name"]}
        lines = finding.get("lines")
        for entry in allow.get("clones", []):
            if entry.get("lines") == lines and {
                entry.get("first"),
                entry.get("second"),
            } == names:
                return entry
    return None


def _import_graph(tools_dir: Path) -> dict[str, list[str]]:
    """AST import map between tools files: {tools-relative path: [targets]}.

    An imported name resolves to a file only when it names exactly one file
    (bare stem, as boot.py's sys.path layout allows, or the tools-relative
    dotted path). Ambiguous or stdlib names are dropped, so this is
    conservative: it reports real edges, but can miss one that goes through
    a package import.
    """
    files = [p for p in tools_dir.rglob("*.py") if "__pycache__" not in p.parts]
    index: dict[str, list[Path]] = {}
    for f in files:
        rel = f.relative_to(tools_dir)
        dotted = rel.with_suffix("").as_posix().replace("/", ".")
        index.setdefault(dotted, []).append(f)
        index.setdefault(f.stem, []).append(f)
    graph: dict[str, list[str]] = {}
    for f in files:
        src = f.relative_to(tools_dir).as_posix()
        targets: set[str] = set()
        for name in _python_imports(f):
            cands = index.get(name, [])
            if len(cands) == 1:
                targets.add(cands[0].relative_to(tools_dir).as_posix())
        graph[src] = sorted(targets)
    return graph


def _tools_routes(tools_dir: Path) -> tuple[dict[str, list[str]], dict[str, str]]:
    """Route groups from design/tools-code-map.md.

    Reads the `| System | Live files |` table (same shape as the game code
    map, so code_map_lib.parse_rows reads it too) and returns (routes, file
    -> route) with repo-relative paths. A live tools file in no row, in two
    rows, or listed but missing on disk fails loudly: the map is the source
    of truth for routing, and the graphs command is its check.
    """
    repo_root = tools_dir.parent
    code_map = repo_root / "design" / "tools-code-map.md"
    if not code_map.is_file():
        raise RuntimeError(f"tools code map missing: {code_map}")
    routes: dict[str, list[str]] = {}
    for line in code_map.read_text(encoding="utf-8").splitlines():
        m = re.match(r"^\|\s*(.*?)\s*\|\s*(.*?)\s*\|\s*$", line)
        if not m:
            continue
        system, cell = m.group(1), m.group(2)
        if system in ("System", "") or set(system) <= {"-", " "}:
            continue
        # A path named twice in one row (file list plus a note) still counts
        # once; the check below catches a path claimed by two rows.
        files = sorted(
            {
                tok
                for tok in re.findall(r"`([^`]+)`", cell)
                if tok.startswith("tools/") and tok.endswith(".py")
            }
        )
        routes[system] = files
    live = sorted(
        str(p.relative_to(repo_root))
        for p in tools_dir.rglob("*.py")
        if "__pycache__" not in p.parts and "retired" not in p.parts
    )
    listed = [p for paths in routes.values() for p in paths]
    problems: list[str] = []
    dupes = sorted({p for p in listed if listed.count(p) > 1})
    if dupes:
        problems.append(f"in two rows: {', '.join(dupes)}")
    unrouted = sorted(set(live) - set(listed))
    if unrouted:
        problems.append(f"unrouted live files: {', '.join(unrouted)}")
    stale = sorted(p for p in set(listed) - set(live) if not (repo_root / p).is_file())
    if stale:
        problems.append(f"listed but missing: {', '.join(stale)}")
    if problems:
        raise RuntimeError(
            "tools code map does not cover the tools tree: " + "; ".join(problems)
        )
    route_of = {p: gate for gate, paths in routes.items() for p in paths}
    return routes, route_of


def run_tools_health(tools_dir: Path, out_dir: Path) -> None:
    """Produce a gdhealth-style machine-readable bundle for the Python tools side."""
    tools_out = out_dir / "tools"
    if tools_out.exists():
        shutil.rmtree(tools_out)
    tools_out.mkdir(parents=True)

    bin_path = ensure_py_code_visualizer()

    # 1. py-code-visualizer json graph: call cycles + dead-code candidates.
    # 2.3.1 has no --json flag on `check` (it prints prose), so the canonical
    # graph JSON is the `json` subcommand. Dead-code candidates are derived
    # from the graph: a function with no incoming call edge. Entry points,
    # tests and dynamically-called methods show up as candidates; triage
    # decides which are really dead.
    call_cycles: list[list[str]] = []
    dead_code: list[dict] = []
    try:
        proc = _run_pcv(
            bin_path,
            ["json", "--max-nodes", "10000", str(tools_dir)],
            capture_output=True,
            text=True,
            check=False,
        )
        if proc.returncode != 0:
            print(
                "warning: py-code-visualizer json failed "
                f"(exit {proc.returncode}): {proc.stderr.strip().splitlines()[-1] if proc.stderr.strip() else ''}"
            )
        elif proc.stdout.strip():
            data = json.loads(proc.stdout)
            nodes = data.get("nodes", [])
            edges = data.get("edges", [])
            call_cycles = _scc_cycles(
                [n["id"] for n in nodes],
                [(e["caller"], e["callee"]) for e in edges],
            )
            # A cycle entirely inside retired/ is not a live finding.
            node_file = {n["id"]: n.get("file", "") for n in nodes}
            call_cycles = [
                cycle
                for cycle in call_cycles
                if any(
                    not node_file.get(node, "").startswith("retired/")
                    for node in cycle
                )
            ]
            in_degree: dict[str, int] = {n["id"]: 0 for n in nodes}
            for e in edges:
                if e["callee"] in in_degree:
                    in_degree[e["callee"]] += 1
            entry_mains = _entry_mains(tools_dir)
            for n in nodes:
                if in_degree.get(n["id"], 0) == 0:
                    # A subcommand module's main is called by the dispatcher
                    # (boot.entries / boot.forward); the call graph cannot see
                    # that, so it is not a dead-code candidate. Retired files
                    # are not live code, and a constructor is called by
                    # instantiating its class, which the name graph does not
                    # resolve to __init__; neither is a candidate either.
                    if n["id"] in entry_mains:
                        continue
                    if (n.get("file") or "").startswith("retired/"):
                        continue
                    if n.get("kind") == "constructor":
                        continue
                    dead_code.append(
                        {
                            "function": n["id"],
                            "file": n.get("file"),
                            "lineno": n.get("lineno"),
                            "node_kind": n.get("kind"),
                        }
                    )
    except Exception as exc:  # noqa: BLE001
        print(f"warning: py-code-visualizer json failed: {exc}")

    # 2. py-code-visualizer health score (prose: "Architecture Health: D (65/100)").
    health_score = None
    health_grade = None
    try:
        proc = _run_pcv(
            bin_path,
            ["health", str(tools_dir)],
            capture_output=True,
            text=True,
            check=False,
        )
        if proc.returncode != 0:
            print(
                "warning: py-code-visualizer health failed "
                f"(exit {proc.returncode}): {proc.stderr.strip().splitlines()[-1] if proc.stderr.strip() else ''}"
            )
        m = re.search(r"Architecture Health:\s*([A-F][+-]?)\s*\((\d+)/100\)", proc.stdout)
        if m:
            health_grade = m.group(1)
            health_score = int(m.group(2))
    except Exception as exc:  # noqa: BLE001
        print(f"warning: py-code-visualizer health failed: {exc}")

    # 3. Import cycles from the AST import map (the call graph above is call
    # edges only; a circular import is a separate, real problem), plus the
    # route groups from design/tools-code-map.md and the import edges that
    # cross routes. The code map is the source of truth for routing: a live
    # tools file in no row, in two rows, or listed but missing on disk fails
    # the command loudly (see _tools_routes).
    import_graph = _import_graph(tools_dir)
    import_cycles = _scc_cycles(
        sorted(import_graph),
        [(a, b) for a, bs in import_graph.items() for b in bs],
    )
    routes, route_of = _tools_routes(tools_dir)
    cross_route_imports = []
    for src, targets in sorted(import_graph.items()):
        src_rel = "tools/" + src
        src_route = route_of.get(src_rel)
        if src_route is None:
            continue
        for tgt in sorted(targets):
            tgt_rel = "tools/" + tgt
            tgt_route = route_of.get(tgt_rel)
            if tgt_route is None or tgt_route == src_route:
                continue
            cross_route_imports.append(
                {
                    "from": src_rel,
                    "to": tgt_rel,
                    "from_route": src_route,
                    "to_route": tgt_route,
                }
            )

    # 4. jscpd for clones
    clones: list[dict] = []
    jscpd_out = tools_out / "_jscpd"
    try:
        jscpd_bin = ensure_jscpd()
        jscpd_out.mkdir(exist_ok=True)
        subprocess.run(
            [
                str(jscpd_bin),
                str(tools_dir),
                "--reporters",
                "json",
                "--output",
                str(jscpd_out),
                "--min-lines",
                "8",
                "--min-tokens",
                "50",
                "--ignore-identifiers",
                # Only live Python: data files are data, not code, and
                # retired/ is not live (see design/tools-code-map.md).
                "--format",
                "python",
                "--ignore",
                "**/retired/**",
            ],
            check=False,
        )
        report = jscpd_out / "jscpd-report.json"
        if report.is_file():
            data = json.loads(report.read_text(encoding="utf-8"))
            clones = data.get("duplicates", [])
    except Exception as exc:  # noqa: BLE001
        print(f"warning: jscpd failed: {exc}")
    finally:
        shutil.rmtree(jscpd_out, ignore_errors=True)

    # Build analogous reports
    findings = []
    for cycle in call_cycles:
        findings.append({"kind": "cycle", "severity": "critical", "cycle": cycle})
    for cycle in import_cycles:
        findings.append({"kind": "import_cycle", "severity": "critical", "cycle": cycle})
    for item in dead_code:
        findings.append({**item, "kind": "dead_code", "severity": "warning"})
    for clone in clones:
        size = clone.get("lines", 0)
        sev = "critical" if size >= 30 else "warning" if size >= 15 else "info"
        findings.append({**clone, "kind": "clone", "severity": sev})

    # Findings verified as legit live in the allowlist, with reasons; they
    # are excluded from the findings so the count drops as triage proceeds.
    allow = _load_allowlist(tools_dir)
    allowlisted = []
    kept = []
    for finding in findings:
        entry = _allowlisted(finding, allow)
        if entry is not None:
            allowlisted.append({"kind": finding["kind"], **entry})
        else:
            kept.append(finding)
    findings = kept

    summary = {
        "file_count": len(list(tools_dir.rglob("*.py"))),
        "cycle_count": len(call_cycles),
        "import_cycle_count": len(import_cycles),
        "dead_code_count": len(dead_code),
        "clone_count": len(clones),
        "health_score": health_score,
        "health_grade": health_grade,
        "finding_count": len(findings),
        "allowlisted_count": len(allowlisted),
        "route_count": len(routes),
        "routed_file_count": sum(len(paths) for paths in routes.values()),
        "cross_route_import_count": len(cross_route_imports),
    }

    (tools_out / "summary.txt").write_text(
        f"files: {summary['file_count']}\n"
        f"cycles: {summary['cycle_count']}\n"
        f"import cycles: {summary['import_cycle_count']}\n"
        f"dead code: {summary['dead_code_count']}\n"
        f"clones: {summary['clone_count']}\n"
        f"health score: {health_score}\n"
        f"health grade: {health_grade}\n"
        f"findings: {summary['finding_count']}\n"
        f"allowlisted: {summary['allowlisted_count']}\n"
        f"routes: {summary['route_count']} (routed live files: {summary['routed_file_count']}, cross-route imports: {summary['cross_route_import_count']})\n"
        + "".join(
            f"  {gate}: {len(paths)}\n" for gate, paths in sorted(routes.items())
        ),
        encoding="utf-8",
    )
    route_map = {
        gate: {"files": paths, "count": len(paths)}
        for gate, paths in sorted(routes.items())
    }
    (tools_out / "health.json").write_text(json.dumps({"summary": summary, "routes": route_map, "cross_route_imports": cross_route_imports, "allowlisted": allowlisted, "findings": findings}, indent=2) + "\n", encoding="utf-8")
    (tools_out / "policy.json").write_text(json.dumps({"findings": findings}, indent=2) + "\n", encoding="utf-8")
    (tools_out / "metrics.json").write_text(json.dumps({"clones": clones, "dead_code": dead_code}, indent=2) + "\n", encoding="utf-8")
    (tools_out / "graph.json").write_text(json.dumps({"cycles": call_cycles, "import_cycles": import_cycles, "routes": route_map, "cross_route_imports": cross_route_imports, "note": "call cycles from the py-code-visualizer json graph; import cycles from the AST import map (unique stem/dotted resolution only); routes from design/tools-code-map.md"}, indent=2) + "\n", encoding="utf-8")

    print(f"tools health bundle -> {tools_out}")


def write_index(out_dir: Path) -> None:
    (out_dir / "index.html").write_text(
        """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>What Dwells Below — Code graphs</title>
<style>
body { font-family: system-ui, sans-serif; max-width: 40rem; margin: 2rem auto; }
a { display: block; margin: 1rem 0; font-size: 1.2rem; }
</style>
</head>
<body>
<h1>Code graphs</h1>
<p>Interactive file-dependency graphs generated on each Pages deploy.</p>
<a href="game.html">Game (GDScript)</a>
<a href="tools.html">Tools (Python)</a>
<p>Machine-readable:</p>
<ul>
  <li><a href="game/">game/</a> (full gdhealth bundle)</li>
  <li><a href="tools/">tools/</a> (py-code-visualizer + jscpd health bundle)</li>
  <li><a href="tools.json">tools.json</a> (import map)</li>
</ul>
</body>
</html>
""",
        encoding="utf-8",
    )


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out", type=Path, default=Path("_out/graphs"), help="Output directory")
    p.add_argument("--root", type=Path, default=Path("."), help="Project root")
    args = p.parse_args(argv)

    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    root = args.root.resolve()

    run_gdhealth(root, out)
    run_codegraph(root / "tools", out)
    run_tools_health(root / "tools", out)
    write_index(out)
    return agent_log.finish("graphs", root, f"Graphs written to {out}", "PASS", args=args)


if __name__ == "__main__":
    raise SystemExit(main())