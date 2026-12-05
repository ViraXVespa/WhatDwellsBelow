# Pipeline studio

Status: current plan
Read when: authoring phone studio
Code: `python tools/depthdriver/dd.py studio`, `tools/depthdriver/depthdriver/studio/`; this game's settings `depthdriver.toml` + `depthdriver/`

The game stays gamepad-first and web-exportable. The studio is DepthDriver's authoring page. No mesh, vision model, or Comfy run belongs in the game. Ship frames stay 128.

## Run

`python tools/depthdriver/dd.py studio --simulate` serves the practice studio (host and port come from the host file's `[studio]` table, default `0.0.0.0:8189`, optional pin) for a phone on the LAN; open the printed address. Simulate uses its own store and fakes every job; it needs no GPU. DepthDriver is at M2, so the studio runs in practice mode only: real-mode actions are the roadmap item `studio-drivers`, and until then a real run is `python tools/depthdriver/dd.py run KIND` or a driver function. How the studio works, its approval gates and its marks: DepthDriver's own docs under `tools/depthdriver/docs/`.

The first studio (the old studio on port 8189, with the old Character Studio at `/legacy/`) and its phone page were deleted on 2026-12-05 with the old pipeline. Its job file `depthdriver/wip/_studio/jobs.json` and its lock file stay local and unused.

Alerts: a finished job raises a browser notification only on a secure origin (https, or localhost). Plain `http://<lan-ip>` is not one, so the phone flashes the tab title and icon instead.

## Rules that stay

The first screen asks what to work on; the types are this game's `depthdriver/types/`. Do not default a subject id to female. Buttons use plain verbs; commands, paths and ids sit behind Details. Start-from-reference stores an upload path, an image URL or a post URL on the subject and does not ingest a post. Pictures show on the step that made them. The studio does not launch the game. A vision pass does not override proportion. Visuals are unverified until the User looks.

One model family at a time. The page does not start a second Comfy. Stop Comfy only with `stop_comfyui`. Do not kill a pid. Before a review or a tune, ask Comfy which weight file is loaded. Stop that weight only when the next workflow needs a different file, and leave it loaded when the call ends.

The export contract is unchanged: `wdb.export/1` under `data/pipeline/export/`, canvas 128, read by `scripts/data/content_pack.gd`. The export index lists no subjects, and an id missing from it keeps today's sprite paths.

## Leave alone

Do not run an edit, body, or smooth step on id `female` while building the studio. Do not queue a mesh refine. Do not overwrite `depthdriver/wip/gen/female-hunyuan-body.glb` (1915824 bytes). Do not present `female-hunyuan-body-digits.glb`. Do not overwrite `assets/sprites/player/female/`. Do not restore `_src/wip/modular-voxel-walk/`.
