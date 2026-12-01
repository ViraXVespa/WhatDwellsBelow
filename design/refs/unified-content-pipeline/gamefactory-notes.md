# GameFactory notes

Reviewed 2026-12-01 from [GameFactory-3A](https://github.com/OpenDCAI/GameFactory-3A) (`main`, Apache 2.0). These are the parts that match this pipeline. Do not vendor the code, install the skills, or call their paid APIs.

## What matches

- A figure is a host body, then pieces made apart from it. `operators/gen_3d_object/funcs/code_asset_templates/compose.py` builds the body first and then the worn list. `replace` swaps one part id for a generated file and keeps that part's parent. A worn piece whose parent is missing is refused by name. That is the composite: separate subjects, one scene, each piece still tunable on its own.
- Placement is a relation. `attach` puts one part's face against another's, because an absolute gap goes stale when a neighbour moves. `parent` stays a child so a later pose carries the piece. A mesh is scaled by one factor, not stretched to a box. A regenerated file can face the other way, so facing is recorded on that file.
- `figure_fit.py`, `armour_fit.py`, and `combine.py` measure the host and place each piece on a named slot. Sockets are metadata. They do not weld the piece into the body. The measure wants a T-pose, arms along one axis. This mannequin is not in that pose, so those slice numbers do not transfer. The contract does: measure the host, place the piece, write a report, leave both files.
- `wearable_fit.py` fits one clothing file onto a rigged body in a separate Blender process, keeps the clothing UVs and materials, and copies skin weights. It needs a humanoid armature. This pipeline does not have that rig yet.
- Facing is not in the glTF. `agent_skills/asset_qa/3d_object/orientation_review.md` renders five ortho views labeled by axis, finds the face, then checks a side view. A model that faces +Z shows that face on the right of the -X view. Overlap does not choose the camera. Record the axis once. Do not fix a mirror inside the compare.
- A prompt cannot delete a feature the model expects. They asked for a car with no wheels three ways and still got wheels. Ask for the piece, not for a whole figure with the clothes removed.
- Chirality: negating two axes is a rotation, so both sides become the same hand. Mirror on one axis. Their composed knight also failed because a left pauldron was copied onto both shoulders, a file named as a greave was a whole boot, and a foot landmark returned the top of the search window. The gate has to check what the file is, not only that the pair mirrors.
- A valid mesh can still face the wrong way or be the wrong object. Their review says a person, or a vision pass, looks at the render. Gates pass here, and visuals stay unverified until the user confirms.
- One image and one subject go into image-to-3D. A turnaround sheet becomes fused geometry. This pipeline already builds the body from one front plate.
- `mesh_cleanup.py` drops an inferred ground slab when that slab is under 40% of the triangles. A solid floor that would cost more is reported and kept.

## Leave

- Their conclusion to generate a clothed figure as one mesh. The knight took 8 rounds and about 12 hours, and they stopped composing figures. This composite stays separate subjects. Take the failure list, not that conclusion.
- Primitive bodies and primitive armour (`humanoid.py`, `plate_armour.py`). That is the clay-shell result already rejected.
- Cutting one armour mesh into regions (`segment.py`). Pieces are authored separately, not sliced off a fused volume.
- Tripo, Meshy, Seedream, and TRELLIS.2 as the body route, and their paid-cloud default. Hunyuan stays the body. One family at a time on 16 GB.
- Motion demos that use Mixamo. `pipeline rig` stays blocked. Their newer vibe executor (an agent writes a small motion program, and code solves the rig) is a later option for a walk, not this standing composite. Their own motion score on reference rigs is about 50 out of 100.
- The Godot, UE5, Unity, Blender, and three.js game adapters, plus their CG video and audio paths. Those build a different game.
