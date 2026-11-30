# Sprite forge notes

Reviewed 2026-11-30 from [agent-sprite-forge](https://github.com/0x0funky/agent-sprite-forge). These are the parts that match this pipeline. Do not vendor the code or install the skills.

## What matches

- One approved master still drives the set.
- One image-to-video clip per action is a motion reference. Pick frames from it. Those frames are the keyframes for the 3D animation. Here that animation is MotionBricks, then a Blender direction pass, then the pixel step. The clip is not the shipped sprite.
- Do not ask the image model to paint pixel art. Their measurement: a picture that looked like pixels had 88,410 colours, and a nearest resize to sprite size still had 1,033 colours and soft pixels. Pixel is a deterministic finish on a smooth plate.
- Learn one palette from the approved master and reuse it on every later frame of that character.
- Finish choices that match our post step: a crisp integer downscale, or an 8×8 majority-vote cell that never blends, binary alpha, lone-pixel cleanup, and an outline colour taken from the sprite.
- Colour lock holds each design colour's OKLab chroma and keeps the lightness, so fast limbs do not shimmer. On their run loop, hue flips per frame pair fell from 352 to 170.
- Hysteresis cuts flicker. On their hibit run it removed 32–40% of the noise flicker on one character's clips.
- Time a walk from the contact foot so the feet do not slide.
- Register each frame by the inverse of the recorded transform so the body scale does not pump. Class framing pins the height.
- Draw later characters beside the approved master so pixel size and height match. That matters for the goblin and the wisp after the female.
- Numeric gates cover area, feet, identity, zoom, turning, edges, background, extra objects, motion, end pose, colour bleed, and timing. They do not approve anatomy or identity. A person looks at the review sheet. That matches the 50% overlay, and visuals stay unverified until the user confirms.
- JSON stays the contract. Their manifests are `master.json`, `animation.json`, `job.json`, and `ledger.jsonl`.

## Leave

- Shipping the video frames as the sprite.
- Their cloud provider router, Godot SpriteFrames export, TileMap path, and pixelfx effects. Their 0.4.0 note says the Godot, LDtk, and Aseprite exports are parse-level only. Nobody had opened them in the editors.
- Their ship sizes (33×55, 48×64, 80 px). Ours stay 128.
- Their soft-matte keyer. It was tuned on one clip. This pipeline keys with imglib.
- Treat their numbers as one character and one clip. Their flicker goal of 2.0 flips per frame pair was not met. The measured clip reached 3.6.
