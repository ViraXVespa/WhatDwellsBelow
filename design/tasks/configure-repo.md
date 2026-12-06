# Interactive developer environment configure tool

id: configure-repo
owner: build
status: open
done-when: An interactive flag-driven configure tool exists that installs the post-checkout hook, creates the five .gdignore directories, detects and offers installs for Godot/Blender/Ollama/ComfyUI, provides a project-specific ComfyUI launcher and simple shims, warns on under 16 GB VRAM, and handles the two-phase Hugging Face gated-model approval flow including DINOv3.

## Notes
none yet

## Brief
Implement an interactive, flag-driven developer environment configuration tool (a new entry tool, `configure.py`) that turns a fresh clone or worktree into a fully usable development setup for WhatDwellsBelow. The tool must be idempotent, support both interactive use by a human developer and non-interactive use by agents (via flags such as `--yes`, `--skip-installs`, `--continue`, `--comfyui PATH`, etc.), and leave the repository in a clean state.

### Worktree hook and `.gdignore` directories
- Install a Git post-checkout hook (when the user agrees) that automatically creates the following empty directories and their `.gdignore` files whenever a new worktree is created:
  - `_cache/.gdignore`
  - `_logs/.gdignore`
  - `_old/.gdignore`
  - `_out/.gdignore`
  - `_pages/.gdignore`
- After the hook is installed and verified, remove these five tracked `.gdignore` files (and the empty directory entries) from the repository so they no longer appear in the repo view. The hook becomes the sole mechanism that creates them.

### Tool detection, installation, and shims
- Detect whether Godot, Blender, Ollama, and ComfyUI are already present on the system (using existing project helpers such as `tools/lib/godot_lib.py` where applicable, plus platform-appropriate searches).
- If any are missing, offer to install them (download official portable/installer builds for Godot and Blender; use official install methods for Ollama; git-clone + venv for a project-managed ComfyUI). Show download sizes and require confirmation in interactive mode.
- Create a project-specific launcher command `comfyui-wdb` that starts the ComfyUI server with the exact flags, model paths (`wdb-model-paths.yaml`), input/output directories, and settings required by the content pipeline (see `design/tools-media.md`).
- Create simple cross-platform shims (or equivalent PATH updates) so that `godot`, `blender`, `ollama`, and `comfyui-wdb` can be invoked directly from PowerShell, bash, and cmd after the user restarts their terminal.
- Ask the user whether they want a new project-managed ComfyUI environment or to point at an existing installation.

### Hardware and model checks
- Detect available VRAM and warn clearly if the system has less than the 16 GB minimum required to run the full content-pipeline model set.
- Support a two-phase Hugging Face gated-model flow:
  1. On the first run, open the Hugging Face pages for all gated models the pipeline needs (including DINOv3 and any others) in the user’s browser so they can accept the license agreements.
  2. On a subsequent run (or with an explicit continue flag), verify access with an authenticated Hugging Face token and download the models into the expected cache locations.
- Provide a way to skip model downloads or HF approval steps for agents and CI.

### General requirements
- The script must be safe to re-run at any time.
- Prefer user-level installs and PATH changes; avoid requiring admin rights where possible.
- Print clear progress, sizes, and next-step instructions.
- Prove with `tools/check.py tool-cli` plus a dry-run/`--help` of the new script and `py_compile` on any new Python files.
- Do not change live game systems, existing media runners, or content-pipeline behavior beyond what is required to locate paths and launch the server.

**Named job:** Implement interactive + flag-driven developer environment configure tool  
**Writer door:** tools  
**In-scope paths:**  
- `configure.py` (new)
- Supporting helpers under `tools/lib/` as needed  
- Post-checkout hook template (installed by the script)  

**Out-of-scope:**  
- Modifying game logic or existing content-pipeline workflows  
- Keeping the five `.gdignore` files in the repository after the hook is working  
- Downloading non-gated model assets beyond what the script orchestrates  

**Prove runner:** `tools/check.py tool-cli` (plus dry-run/`--help` and `py_compile`)

### Required behavior
- Interactive CLI that also supports non-interactive flags (`--yes`, `--skip-installs`, `--continue`, etc.).
- Installs a post-checkout hook that creates `_cache`, `_logs`, `_old`, `_out`, `_pages` and their `.gdignore` files.
- Detects existing Godot, Blender, Ollama, and ComfyUI; offers to install missing ones.
- Creates a project-specific `comfyui-wdb` launcher that starts the server with the project’s model paths and flags.
- Creates simple `godot` / `blender` / `ollama` shims (or equivalent PATH setup).
- Warns if available VRAM is under the 16 GB minimum required for the content pipeline.
- Two-phase Hugging Face flow: open gated model pages (DINOv3 and any others the pipeline needs) in the browser for license acceptance, then download on a subsequent run after access is granted.
- Idempotent and safe for both human developers and agents.

## Next Steps (User Only)
python tools/slice.py open tools --task configure-repo