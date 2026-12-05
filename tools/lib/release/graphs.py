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
import platform
import shutil
import ssl
import subprocess
import sys
import tarfile
import urllib.request
import urllib.error
import zipfile
from pathlib import Path

CACHE_DIR = Path.home() / ".cache" / "wdb-graphs"
GDHEALTH_API = "https://api.github.com/repos/q-rault/gdhealth/releases/latest"
GDHEALTH_TAG_API = "https://api.github.com/repos/q-rault/gdhealth/releases/tags/{tag}"
GDHEALTH_FALLBACK_TAG = "v0.3.7"

JSCPD_API = "https://api.github.com/repos/kucherenko/jscpd/releases/latest"
JSCPD_FALLBACK_TAG = "v5.2.0"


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

    for needle in prefer:
        for a in assets:
            name = a.get("name", "").lower()
            if needle in name and name.endswith((".tar.gz", ".zip", ".tgz")):
                return a
    return None


def _extract_binary(archive: Path, dest_bin: Path, binary_name: str) -> None:
    """Extract a named binary from a tar.gz or zip into dest_bin."""
    if archive.name.endswith(".zip"):
        with zipfile.ZipFile(archive) as zf:
            for info in zf.infolist():
                if info.filename.endswith(binary_name) or info.filename.endswith(binary_name + ".exe"):
                    zf.extract(info, archive.parent)
                    extracted = archive.parent / info.filename
                    dest_bin.parent.mkdir(parents=True, exist_ok=True)
                    shutil.move(str(extracted), dest_bin)
                    return
    else:
        with tarfile.open(archive, "r:gz") as tf:
            for member in tf.getmembers():
                if member.name.endswith(binary_name) or member.name.endswith(binary_name + ".exe"):
                    tf.extract(member, archive.parent)
                    extracted = archive.parent / member.name
                    dest_bin.parent.mkdir(parents=True, exist_ok=True)
                    shutil.move(str(extracted), dest_bin)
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
    cmd = [
        "py-code-visualizer",
        "visualize",
        str(tools_dir),
        "-o",
        str(out_html),
        "--max-nodes",
        "200",
    ]
    subprocess.run(cmd, check=True)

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


def run_tools_health(tools_dir: Path, out_dir: Path) -> None:
    """Produce a gdhealth-style machine-readable bundle for the Python tools side."""
    tools_out = out_dir / "tools"
    if tools_out.exists():
        shutil.rmtree(tools_out)
    tools_out.mkdir(parents=True)

    # 1. py-code-visualizer check (cycles + dead code + health)
    cycles: list[list[str]] = []
    dead_code: list[dict] = []
    health_score = None
    try:
        check = subprocess.run(
            ["py-code-visualizer", "check", str(tools_dir), "--dead-code", "--json"],
            capture_output=True,
            text=True,
            check=False,
        )
        if check.stdout.strip():
            data = json.loads(check.stdout)
            cycles = data.get("cycles", [])
            dead_code = data.get("dead_code", [])
            health_score = data.get("health_score")
    except Exception as exc:  # noqa: BLE001
        print(f"warning: py-code-visualizer check failed: {exc}")

    # 2. jscpd for clones
    clones: list[dict] = []
    try:
        jscpd_bin = ensure_jscpd()
        jscpd_out = tools_out / "_jscpd"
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
            ],
            check=False,
        )
        report = jscpd_out / "jscpd-report.json"
        if report.is_file():
            data = json.loads(report.read_text(encoding="utf-8"))
            clones = data.get("duplicates", [])
        shutil.rmtree(jscpd_out, ignore_errors=True)
    except Exception as exc:  # noqa: BLE001
        print(f"warning: jscpd failed: {exc}")

    # Build analogous reports
    findings = []
    for cycle in cycles:
        findings.append({"kind": "cycle", "severity": "critical", "cycle": cycle})
    for item in dead_code:
        findings.append({"kind": "dead_code", "severity": "warning", **item})
    for clone in clones:
        size = clone.get("lines", 0)
        sev = "critical" if size >= 30 else "warning" if size >= 15 else "info"
        findings.append({"kind": "clone", "severity": sev, **clone})

    summary = {
        "file_count": len(list(tools_dir.rglob("*.py"))),
        "cycle_count": len(cycles),
        "dead_code_count": len(dead_code),
        "clone_count": len(clones),
        "health_score": health_score,
        "finding_count": len(findings),
    }

    (tools_out / "summary.txt").write_text(
        f"files: {summary['file_count']}\n"
        f"cycles: {summary['cycle_count']}\n"
        f"dead code: {summary['dead_code_count']}\n"
        f"clones: {summary['clone_count']}\n"
        f"health score: {health_score}\n"
        f"findings: {summary['finding_count']}\n",
        encoding="utf-8",
    )
    (tools_out / "health.json").write_text(json.dumps({"summary": summary, "findings": findings}, indent=2) + "\n", encoding="utf-8")
    (tools_out / "policy.json").write_text(json.dumps({"findings": findings}, indent=2) + "\n", encoding="utf-8")
    (tools_out / "metrics.json").write_text(json.dumps({"clones": clones, "dead_code": dead_code}, indent=2) + "\n", encoding="utf-8")
    (tools_out / "graph.json").write_text(json.dumps({"cycles": cycles, "note": "call graph available via py-code-visualizer visualize"}, indent=2) + "\n", encoding="utf-8")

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


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out", type=Path, default=Path("_out/graphs"), help="Output directory")
    p.add_argument("--root", type=Path, default=Path("."), help="Project root")
    args = p.parse_args()

    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    root = args.root.resolve()

    run_gdhealth(root, out)
    run_codegraph(root / "tools", out)
    run_tools_health(root / "tools", out)
    write_index(out)
    print(f"Graphs written to {out}")


if __name__ == "__main__":
    main()