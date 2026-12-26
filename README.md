# Flight

A flight simulator that runs in the browser. Early build: flight physics and controls first, simple graphics.

Play it: https://tawsikul.github.io/Flight/

- Seven aircraft, each flying from its published weight, wing and engine figures: Cessna 172S, Boeing 777-300ER, Airbus A380-800, Airbus A350-900, F-16C, F-22A, F-35A.
- Two on-screen sticks (left: power and rudder, right: roll and pitch), buttons for gear, spoilers, trim, flaps and brakes, and a status bar.
- A cockpit view with levers you can grab. They are linked to the buttons outside.

## Files

- `planes.js`: the aircraft figures and where they came from.
- `phys.js`: the flight model. `test_phys.mjs` checks every aircraft against its real stall, take-off and top speeds (`node test_phys.mjs`).
- `world.js`: the island and its runways.
- `plane.js`, `cockpit.js`, `game.js`, `index.html`: what you see and touch.
- `net.js`: other players.

Uses three.js (MIT licence), loaded from cdnjs.
