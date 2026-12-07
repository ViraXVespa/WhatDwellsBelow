# Boot, flow, and services

Status: not started.

How the game boots and moves between its major states (title, hub,
dungeon), and the services layout that replaces the demo's App state hub.
The architecture rules it works under are in `design/architecture.md` §1.

## Questions this doc must answer

- Which services exist, and what does each own? (Starting point: the
  services split the demo's App repair ended at.)
- Which services, if any, are autoloads — and how is each one's surface
  kept narrow?
- How is run state scoped and passed, if not through a shared hub?
- How does flow coordination (boot → title → hub → dungeon) work as a
  designed seam between services?

## Demo reference

The demo's App cluster and its repair (the services split from the
App-cycle work) — as a lesson in what to start from and what never to
rebuild.
