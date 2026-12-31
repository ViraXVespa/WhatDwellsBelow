bump: minor
ship: no
kind: added

The tree declares its platform sweep (GameRight #2291):
design/platform_cases.yaml names one on-demand case that
boots the game headlessly and exports both presets on
Linux, Windows and macOS through `gameright prove platform`.
The check-surface manifest records it as C8.
The generated checks workflow is regenerated from
GameRight main in the same act, so its classification
runs through `gameright prove classify`.
