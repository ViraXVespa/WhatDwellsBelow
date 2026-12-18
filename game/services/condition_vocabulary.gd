class_name ConditionVocabulary
extends RefCounted

## The condition tree's vocabulary — ONE source, consumed by
## both halves of the game's condition machinery (DepthDriver's
## interaction-history design, DD PR #297, and the dialogue
## decisions design, DD PR #315; design/world/
## story-and-dialogue.md).
##
## A condition tree node is exactly one shape; the shapes are
## DepthDriver's authored vocabulary, exported in the data
## document's `conditions` catalog. Two game systems speak it:
## the export reader's catalog set
## (game/services/export_catalogs.gd), which shape-checks each
## exported condition definition at load, and the story service
## (game/services/story.gd), whose evaluator
## validates and walks the trees. The list used to be
## hand-mirrored in both, and the mirrors had already drifted
## from DepthDriver's vocabulary: neither carried the `picked`
## leaf (DD PR #326), so a valid export whose condition was a
## bare `picked` node read as corruption to the reader and as
## an unknown key to the evaluator (DD-surface audit F2). One
## list, here, is the fix: when DepthDriver's vocabulary grows,
## this is the only game-side list that moves.

## The node shapes (the designs' table): the combinators, the
## flag / history / key leaves, and the picked leaf — what was
## picked at an authored dialogue decision.
const SHAPE_KEYS: Array[String] = [
	"all", "any", "not", "flag", "history", "key", "picked",
]

## Companions of the flag shape — `stage` (at-or-past) and
## `at` (exactly-at) ride a flag leaf; they are never shapes
## of their own.
const FLAG_COMPANIONS: Array[String] = ["stage", "at"]
