# Pipeline survey notes

Reviewed 2026-12-01. Five repos, read for the whole pipeline and the shipped art, not only the female composite. Do not vendor the code, install the skills, or call a paid API. Ship frames stay 128. The finish stays an integer downscale on a grid we choose. Mixamo stays blocked. The gen job still publishes the maze.

## Gamedev agent skills

[awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) (`main`, Apache 2.0). 79 skills. Godot skills are written against 4.7 and were checked on 4.7.2 on 2026-11-11. The useful files are `skills/disciplines/create-game-assets`, `procedural-gen`, and `level-design`.

- Lock the frame before a batch: camera, ship size, world scale, alpha, filter, and frame count. One approved target, then the family. Each later still is an edit of that target. The last output is a bad reference.
- A generated picture is not an approval. The batch gets a contact sheet, and someone looks at it in the game at native size. Record source and licence on the subject.
- Image models paint a checkerboard or a flat backdrop instead of alpha. A real matte has to remove it. A semi-transparent fringe keeps the old background colour. Bleed the sprite colour out into the transparent pixels and look at the cut-out on a contrasting ground.
- Pseudo pixels have blended ramps, off-grid cells, and hundreds of near-duplicate colours. Nearest-downscale onto the true grid, then count colours. Their sample gate of 48 colours is their script, not our cap.
- A tile is approved on a 3×3 repeat. Pad or extrude 1–2 px so an atlas does not bleed. Block compression (BC, ETC2, ASTC) wants sizes that are multiples of 4. Pixel art in the engine is nearest, with no mipmaps, at an integer camera scale.
- UI words stay in code. A model’s letters are not labels.
- A generator owns one seeded RNG and passes it down. A child stream per system (layout, loot, dressing) so one new decoration roll does not reshuffle the rooms. Sort before picking from a set. If a seed is saved or shared, ship a small PRNG you own: Python `random` only promises `random()` across versions, and Godot’s PCG32 is documented as an implementation detail.
- Every layout is data first. Flood-fill from the spawn. Reject a map with an unreachable floor, a spawn in a hazard, or no path to the exit. Cap placement attempts. Sweep at least 200 seeds in two processes and compare digests. A person then plays a few named seeds.
- Connectivity is not order. A key can sit behind its own door on a fully connected map. The check walks `(room, keys held)`.
- Wave-function adjacency is symmetric. If B may sit east of A, A may sit west of B. Asymmetric rules contradict on every run.
- Elevation and moisture from the same noise seed stripe the biomes. Offset each field. Perlin is 0 at integer lattice points, so a tile sampled at whole coordinates with no frequency is flat.
- Dress last. Measure gaps and reaches from the running controller. A formula arc is a different number from the fixed physics step. Art on a blockout that has not been walked is the work most likely to be thrown away.

Leave the router, the other 76 skills, and their Unity, Unreal, and web-engine importers. Their example sizes (64×64, `--max-colors 48`) stay theirs. Audio, save, and UI skills were not extracted.

## Pixel art fixer

[pixel-art-fixer](https://github.com/Retro-Diffusion/pixel-art-fixer) (`main`, MIT). Classical image processing. No model. Their [pixel-bench](https://github.com/Retro-Diffusion/pixel-bench) (100 sources, 4,300 damaged inputs): exact native size 77%, within one pixel 84%, grid alignment 94%. When the size is right, mean CIELAB is about 1.6. The other tools they scored stayed under 5% exact. That is their bench.

- Use it on a picture whose pixels we did not place: an upload, the X post, a JPEG, an upscaler. A smooth plate we render and integer-downscale already has a grid. A fixer there is the wrong tool.
- Naive nearest assumes one integer cell, phase 0, and one scale. Fake pixel art breaks all three. A detector also locks onto the sprite, or onto double the true cell. Those two failures are why a single period guess is not enough.
- Three cheap detectors vote first (autocorrelation, run-length, shift self-similarity). They fail on different pictures, so agreement is the accept. Two of four is not enough. A heavier stack (spectrum, within-cell variance, a round-trip “what would this downscale destroy”) arbitrates, and the smallest step that still scores is kept. The `consensus` string says whether that was a fast agree or an arbitration. An arbitrated plate is a person look.
- Reconstruction separates structure from colour. An adaptive quantize (they clamp K to 16–48) is only the vote for which flat region a cell belongs to. The shipped colour is the center-weighted mean of the original pixels that cast that vote. A one-pixel accent survives. That split fits our finish: crisp edges, no shared index, no clamped highlight.
- Alpha is the per-cell majority. JPEG’s 8×8 blocks are notched out before the grid search, or the compressor becomes the art grid.
- Cells under about 3 px, extreme jitter, and heavy dither have no lattice left. Their neural fixer is a hosted product. Leave it.

## WaveFunctionCollapse

[WaveFunctionCollapse](https://github.com/mxgmn/WaveFunctionCollapse) (`master`, MIT). The sample images and tilesets are not part of the MIT code. Do not copy them.

- Overlapping model: read one approved bitmap, count its N×N patterns (N is often 3), write a larger bitmap that contains only those patterns. Raising N copies the example more closely. This is a decoration and a ground motif, grown from one plate we already accepted.
- Simple tiled model: tiles plus adjacency, propagated like constraints. Wang edge colours are the easy case. Circuit, rooms, and similar sets are not Wang: two tiles can share an edge colour and still be illegal neighbours, and a third tile can be the only legal bridge. Our wang packer covers the edge-colour case. A later tileset that needs “these two may not touch” is this model.
- Give each tile a symmetry class so a rotated copy is not a second description.
- A set where some tile is always legal (“easy”) goes bland a short distance from the seed. Interesting sets can contradict. A contradiction is a failed run. Retry. Do not ship a half-filled map.
- Lock the cells a person already placed, then fill the rest. One axis can be time, for a short loop that stays locally the same pattern.
- The gen job still publishes the maze. This does not replace it, and it does not decide the wang draw (world-position shader or a TileMap). That seam stays open.

## MarkovJunior

[MarkovJunior](https://github.com/mxgmn/MarkovJunior) (`main`, MIT). Rewrite rules plus constraint propagation. 153 examples. Do not take the interpreter or the XML language.

- A dressing is a short ordered program, not one picture of a dungeon. The Nystrom shape they encode: grid, place rooms, maze on what is left, connect the components, add a few cycles, delete dead ends. A dungeon with no cycles makes the player walk back through the same hall.
- When the first rule has no match, a later rule runs, and the first can run again after that. That is the backtracker. A stuck walk is not a crashed program.
- Name two cells that must join (entry and exit, stair and stair). Keep only the runs that can get there. If propagation says the join is impossible, the layout fails closed. Check again after a smoothing pass. Smoothing splits regions.
- Their open problem matches our art bar: a random path through every cell looks chaotic, and a short program with one idea looks designed. Prefer the short program.
- A WFC pass can run first, and rewrite rules can dress it after (columns, windows, lights in their apartment example). The palette they draw with is PICO-8. Leave that palette.

## SpriteCast

[spritecast](https://github.com/Sunghwan0112/spritecast) (`main`, MIT). A Claude plugin that redraws 3D renders with a paid image model. The contract is the useful part.

- One camera, one light, and one scale for the character, the props, the ground, and the pickups. A HUD icon may stay front-on. A front-on potion beside a top-down character is what makes a scene look assembled from packs.
- The 3D decides the pose, the proportions, and the timing. The image model only redraws that frame. A frame in a different pose is flagged and drawn again. It is never scaled or squeezed onto the render.
- They measured an image model asked for 8 px cells drawing anything from 7.4 to 10.8. Under about 64 cells the model cannot keep a feature. They draw larger and make the small size from that. That agrees with the fixer, and with our “generate larger, then integer-downscale.”
- Their pixel path pixelizes the render, asks the model to draw pixels, then reads the drawing back on the grid the model actually used, and places it by the render. Our finish does not ask the model to paint pixels. If a step ever does, the read-back is the check, and the deterministic downscale stays the ship path.
- A held object’s release is data from the 3D hand: which frame, where in the frame, which way, how fast. The projectile is its own picture. A second attack starts from the pose the first one ended on, and the feet are put back on the ground. A swing trail is a separate effect, cut so the far half draws behind the body.
- Props are one mesh shown from each needed side, at the character’s pixels per world unit. Block stand-ins put a cabinet’s screen on the wrong face. The mesh is the guide.
- Shadow, footprint, and cover come from that mesh, under the same light as the shading. A photographic shadow is too faint on a dark floor, so theirs is a bit stronger (they default 1.5). See-through cloth passes a fraction of the light. A trunk blocks a shot. The canopy above it does not. Wind moves whole 3D clumps by one pixel. The trunk stays. The sprite is not warped.
- Hand edits are stored and laid on again by the next build. Review a joined clip (walk into the action and back), not one frame. Head size is evened across actions before that review.
- An effect pack is recoloured and resized to the sprite. A foreign effect at another pixel size does not ship.

Leave OpenAI, Tripo, Mixamo clips, their isometric default (30° down, often 4 facings), their 96 px character and ~40 colour set, and their Godot scene export. Mirroring one drawn facing to make the other is their side-scroller shortcut. Our eight directions are eight cameras.

## Carry forward

These are the facts the next plan should use. They are not the plan.

- Loose references go through a grid detect. Our own renders keep the integer downscale.
- Characters, props, tiles, and effects share one camera, one light, and one world scale. Each is still its own subject.
- A frame that misses the 3D pose is redrawn. It is not fitted.
- Tiles that are pure Wang stay on the wang packer. A set with extra bans is a tiled constraint model. A motif from one accepted plate is the overlapping model. The maze generator stays the gen job.
- A layout is a short seeded program with a connectivity check and a key-order check, swept across seeds, and dressed after it plays.
