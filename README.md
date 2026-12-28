# Flight

A flight simulator that runs in the browser, on an iPad or a PC.

Play it: https://tawsikul.github.io/Flight/

- Seven aircraft, each flying from its published weight, wing and engine figures: Cessna 172S, Boeing 777-300ER, Airbus A380-800, Airbus A350-900, F-16C, F-22A, F-35A.
- Working cockpits, moving landing gear, real recorded sounds, weather, and a pilot who gets up in the cockpit, leans over to reach a switch, and can climb out and walk.
- Start at a parking stand, push back, start the engines and follow the green line to the runway. Or start on the runway, on the approach, or just before landing.
- An autopilot that holds speed, heading and height, flies a route (NAV, VNAV), catches the runway beams (LOC, APP) and lands an airliner by itself.
- A co-pilot that tells you the next step, calls out speeds and heights, and shows you how to undo a wrong switch. It never blocks you.
- Airliners with a flight computer (MCDU) that is linked to the route buttons, and a passenger cabin you can walk through. The front door opens on to the stairs or the jet bridge.
- An airport to walk in: a departure hall with shops, coffee and food counters, a control tower with real stairs, a wash bay, and a small map and a full map.
- Things to drive: the push-back tug, the passenger stairs and the jet bridge. A push-back plan lets you place the plane where the tug should leave it.
- A radio with ready-made calls and spoken answers. A friend can work in the tower, with ready calls or with their own voice.
- Fly with friends: open the Friends menu and send them your link. You can sit in the same plane and hand over the controls.
- The real Earth: open the Map, pick any of 11,000 airports, and fly over real ground, roads, houses and runways in the weather that is there right now. Only the part around you is loaded. The first island works without internet.

`test_phys.mjs` checks every aircraft against its real stall, take-off and top speeds (`node test_phys.mjs`).

The aircraft models, cockpits, airport buildings and most sounds come from FlightGear projects under GPL-2.0, and the converted files here stay under the same licence. [CREDITS.md](CREDITS.md) lists every source.
