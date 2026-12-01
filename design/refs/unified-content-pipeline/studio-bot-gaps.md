# Studio gaps for Grok Bot

Grok Bot owns the mobile studio page. This list is what Build found that the page, or the way the page reads a pipeline result, still has to handle. Build does not grow the page for these.

## Text RESULT lines

`python tools/media.py pipeline` prints one text line, `RESULT PASS k=v`. The studio reads that line in `Backend.parse_result`, which splits on spaces. A list value would break the line, so the text line stays scalars (`still=path`, `glb=path`).

`--json` already includes `stills`, `glbs`, `clips`, `sounds`, `review`, and `step`. Bot should read that object for artifact lists. Do not expect those lists on the text RESULT line, and do not print empty Python lists onto it.

## Later fields

Projectile trajectory (straight, arced, serpentine) and any later field the mobile page does not already show belong here when they land. The testbed may label a trajectory. Live combat flight stays as it is.

`defaults.capture_order` is the order captured sheets restack. `pipeline show` prints it. The traits table already holds the categories. The page has no capture-order field yet. Bulk is a picker of body sheets, not a scale. Skin tone is a colour recolor of the body sheet.

## Review filter

The review command accepts an OpenCV filter, `line` or `edge`, and its parameters. That setup is saved on the subject as `review.filter`. The next review of the subject uses the saved setup when the flags are omitted. The filtered image is what the review sends. The unfiltered crop and the full frame stay on disk.

The phone page does not have sliders for those parameters, a live preview, or a control that sends the filtered image. Those controls read and write the same `review.filter` field. Build does not add them to the page.
