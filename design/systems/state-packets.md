# State packets (playtester contract)

Status: not started.

The machine-readable game-state info packets the game emits for the
local AI playtester. Settled stance (Vira): the playtester is rebuilt
around these packets plus **actual gameplay inputs**, replacing the demo
playtester's limited internal decision system. The playtester itself
lives in this repo, in a separated non-shipping area; this doc designs
the game's side of the contract.

## Questions this doc must answer

- What does a packet contain — player state, world state, available
  actions, goals — and at what cadence is it emitted?
- How is the packet schema versioned, and what happens when the game and
  the playtester disagree on version?
- How does the playtester drive real gameplay inputs through the game's
  normal input path (see `design/systems/input.md`)?
- What does the game expose for debugging the packet stream itself?

## Demo reference

The demo's playtest AI inside its debug tree — the system being
replaced, and the source of what the packets must cover.
