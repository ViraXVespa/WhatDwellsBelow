bump: patch
ship: no
kind: changed

The smoke walk split out of the boot composer: game/main.gd's twenty boot-smoke walks and the data selftest moved whole into game/smoke_walk.gd, a composed piece the boot scene constructs and hands the services it walks, entered through the same boot-smoke and data-selftest doors. Behavior is unchanged — every walk's checks, order, wording, and verdicts stand as they were; the composer keeps construction, the boot sequence, and the door dispatch alone.
