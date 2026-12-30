# Flight, the Godot version

The same game as the browser one on the main branch, being moved to the Godot engine (4.8) so it can run as a real app on iPad, Android and PC as well as in a browser.

- `game/`: the Godot project. `src/phys.gd` is the flight model, ported line by line from `phys.js` and checked against it (`tools/phys_check.gd`).
- `tools/conv.py`: turns the browser game's plane files into `.glb` for Godot. `tools/scen.mjs`: writes the reference flights.
- Every push to this branch builds Windows, Android and iPad files (see Actions) and puts them in the release `godot-latest`.

Aircraft models: the FlightGear project (GPL 2). Full list in `game/CREDITS.md`.
