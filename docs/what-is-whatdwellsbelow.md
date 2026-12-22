# What is WhatDwellsBelow?

WhatDwellsBelow is a game: a dungeon-delving extraction RPG about a finite descent of 100 floors. You are a delver. Again and again you descend into a shifting dungeon — fight, gather, mine — and try to get back out with what you're carrying. Death loses almost all of it; a clean extraction banks permanent progress. Between runs, the guild hub of Vylenheim grows with your character: a forge, a vendor, a farm, a notice board, and a very long way down still to go. Something dwells below. The game won't tell you what — the mystery is the hook, and it stays unanswered here too.

The game is built in Godot 4.8 and is Xbox-first. It ships on itch.io: version 0.1.0 lands January 1, 2027, pay what you want with a $5 default — a donation, not a sale; the repo is public and the game can be built from it.

What stands in the repo: the Godot project itself — game code for combat, the dungeon, enemies, gathering, the hub, input, and inventory, with its assets and data; the design corpus, some thirty documents under `design/` organised as systems, world, content, and interface, which is where the game's specification lives; a test, build, and playtest apparatus; and the version and changelog records of a game approaching its first release.

Two sibling projects stand inside this one. Its content pipeline runs through DepthDriver — the repo carries the coupling at its root — and its project keeps GameRight's design-doc forms (routes, roadmap, code map) in its own design tree. The frozen demo it was rebuilt from stands in its own repo, as the reference base.
