# Credits

Parts of this game come from open projects. Each keeps its own licence.

- Cessna 172P model and skins: the c172p team, FlightGear, GPL-2.0. https://github.com/c172p-team/c172p
- F-35A model and skins: Paolo Amoroso and earlier authors (VooDoo and the FGUK team, Petar Jedvaj, Detlef Faber, F-GTUX), FlightGear, GPL-2.0. https://github.com/PaoloAmoroso/F-35A
- F-16 model and skins: Nikolai V. Chr. and the FlightGear F-16 team, GPL-2.0. https://github.com/NikolaiVChr/f16
- F-22A model and skins: racerretrocoder and earlier FGUK authors, FlightGear, GPL-2.0. https://github.com/racerretrocoder/Flightgear-F-22A-Raptor
- A380 model, skins and the landing gear used on all three airliners: LincolnWorks A380-omega and Scott Hamilton's A380, FlightGear, GPL-2.0. https://github.com/LincolnWorks-FlightGear/A380-omega
- A350 and 777-300 models: Flightradar24's collection of FlightGear models, GPL-2.0. https://github.com/Flightradar24/fr24-3d-models (the navy 777 colours were added here)
- Airport buildings, vehicles, ground and cloud pictures: FlightGear data (fgdata) and its contributors, GPL-2.0. https://github.com/FGDATA/fgdata
- Sounds: recordings from the FlightGear c172p, F-35A, F-16 (https://github.com/NikolaiVChr/f16, including sets by GEED, Timi and FGUK) and A380 (https://github.com/LincolnWorks-FlightGear/A380-omega) projects, GPL-2.0, cut and levelled for this game
- Cockpits: the flight decks come from the same FlightGear projects, GPL-2.0: Cessna (c172p team), F-16 (Nikolai V. Chr. and team), F-22A (racerretrocoder), F-35A (Paolo Amoroso), A380 (LincolnWorks A380-omega) and 777 (the 777-VMD project). No free A350 flight deck exists, so the A350 borrows the A380's. The screens, the head-up display and the F-35 throttle were made for this game
- Trees in the apps (Godot): pictures taken here from tree models by Poly Haven (https://polyhaven.com), CC0: Jacaranda Tree, Island Tree 01, Fir Tree 01, Tree Small 02 (tools/bake_trees.gd, tools/trees_atlas.py).
- Trees: the branches, leaf clusters and far pictures were rebuilt here from trees grown with EZ-Tree by Daniel Greenheck, MIT. https://github.com/dgreenheck/ez-tree
- 3D drawing: three.js, MIT. https://github.com/mrdoob/three.js
- The new engine (WebGPU, in the folder gpu) is written for this game. It turns the shaders into the language of WebGPU with naga from the wgpu project, in the build naga-wasm by Ryan Suhartanto, MIT or Apache 2.0. https://github.com/gfx-rs/wgpu and https://github.com/kekkon-nexus/naga-wasm (licence text in gpu/LICENSE-naga.txt)
- SR-71 Blackbird: shape, wheels and skin pattern from the FlightGear SR71-BlackBird by Gerard Robin, changed by the Hangar team (l0k1, grtux), GPL-2.0. https://github.com/FGMEMBERS/sr71-blackbird . The cockpit, its dials, the fuel leaks, the green flash and the intakes were made for this game
- Concorde: shape, wheels, nose and visor from the FlightGear Concorde by the Concorde development team, GPL-2.0. https://github.com/FGMEMBERS/concorde . The cockpit, the cabin and the paint of our own airline were made for this game
- MiG-29: shape and wheels from the FlightGear MiG-29 by Detlef Faber, Gary R. Neely and others, GPL-2.0. https://github.com/FGMEMBERS/MiG-29 . The blue paint, the panels, the cockpit and the exhausts are ours.
- Su-27: shape, wheels and drawn panels from the FGUK team's Su-27, as kept in the FlightGear Su-27SK by yanes19, GPL-2.0. https://github.com/yanes19/Su-27SK . The blue of the paint and the cockpit are ours.
- Antonov An-225: shape and wheels from the FlightGear AN-225 Mrija by Lee Elliott (first model) and Herbert Wagner, GPL-2.0. https://github.com/HerbyW/AN-225-Mrija . The engine covers, the landing legs, the hold, the ramp, the flight deck and the paint of our own airline were made for this game.
- Boeing 787-9: shape, wheel doors and plain white skin from the FlightGear 787 family by IskenderWang, Marsdolphin, Pilot2938, Nicolás Castellán, Naviat, Omega95, Redneck and others, GPL-2.0. https://github.com/IskenderWang/787-family . The flight deck is from the same model, with our own screens. The landing legs, the cabin and the paint are ours.

The models were converted for the web: joined, thinned, resized, cleaned up (loose doors, gaps and upside-down pictures put right) and given baked shade. The converted files (in `m/` and `w/`) are shared under the same licences as their sources. GPL-2.0 text: https://www.gnu.org/licenses/old-licenses/gpl-2.0.txt
- Rain and thunder: recordings from the F-16 project above (GPL-2.0), cut and levelled for this game
- Pilots: body, face, hair, clothes and shoes from the MakeHuman project's asset packs, CC0-1.0 (http://www.makehumancommunity.org), read from the data files of the npm package ara3d-data. The flight suit, captain's uniform, helmet, headset, skeleton and movement were made for this game
- Engines of the 777 and the thrust reverser: recordings from the FlightGear Boeing 777 (https://github.com/D-FGFS/777, by Syd Adams, Justin Smithies and others), part of FlightGear under GPL-2.0, made into loops and levelled for this game
- Engines of the A350: recordings from the FlightGear A350XWB project (https://github.com/Ger272/A350XWB, by Sbyx, Jormapappa and others), GPL-2.0 or later, made into longer loops and levelled for this game. The growl of the big fans at take-off power is worked out in the game
- Radio voices (tower, ground and pilots): spoken with the open voice model Kokoro v0.19 by hexgrad (https://huggingface.co/hexgrad/Kokoro-82M), Apache-2.0. The clips were made for this game
- Cockpit voices (heights, V1, minimums, retard, sink rate, pull up, terrain, bank angle and the rest): the FlightGear A320-family project (https://github.com/legoboyvdlp/A320-family) and the FlightGear data package, mk-viii warning computer (https://sourceforge.net/projects/flightgear), GPL-2.0, cut and levelled for this game. "Rotate", "Positive climb" and the speed calls are spoken by the voice built into your device
- Parking stands (e/stands.json): the airport data file of the FlightGear data package (apt.dat by Robin Peel and the X-Plane community), GPL-2.0, cut down to the airports in this game. Where it has none, the game looks for a free place beside a taxiway on the OpenStreetMap drawing
- Footsteps: Kenney's RPG audio pack, CC0-1.0 (https://kenney.nl), from the npm package game-sound-effects

## The real Earth (web version)

Loaded piece by piece while you fly; none of it is stored in this folder except the airport list.

- Satellite pictures: Sentinel-2 cloudless, https://s2maps.eu by EOX IT Services GmbH (Contains modified Copernicus Sentinel data 2024). CC BY-NC-SA 4.0, for non-commercial use.
- Satellite and air pictures, map drawings and heights are served by VersaTiles, https://versatiles.org. Beyond Sentinel-2, its sharper air pictures come from the open data of national mapping agencies: https://versatiles.org/sources/
- Heights: Mapterhorn, https://mapterhorn.com (CC BY 4.0; sources at https://mapterhorn.com/attribution).
- Roads, water, buildings, runways and taxiways: © OpenStreetMap contributors, https://www.openstreetmap.org/copyright (ODbL).
- Pictures of the United States: U.S. Geological Survey, The National Map (public domain).
- Airport list (`e/ports.json`): OurAirports, https://ourairports.com/data (public domain).
- Live weather: airport reports (METAR) from the US National Weather Service, https://aviationweather.gov, and forecasts by Open-Meteo, https://open-meteo.com (CC BY 4.0).

Not for real navigation.

## Surfaces of buildings (folder t)
Scans from Poly Haven (https://polyhaven.com), CC0, made smaller and packed together (colour, bumps, roughness in one picture): concrete_wall_008, brushed_concrete, red_brick, marble_01, painted_plaster_wall, box_profile_metal_sheet, painted_metal_shutter, terrazzo_tiles, large_floor_tiles_02, oak_veneer_01, poly_wool_herringbone, clay_roof_tiles_02, clean_asphalt, leather_white, metal_plate, concrete_pavement, dirty_carpet, grey_roof_01.
Paint, panels, metal seams and roofing felt: made for this game. The terminals, hangars, the tower and the town walls are our own designs, grown by rules in arch.js and globe.js.

- Dhaka's Terminal 3: our own model after public news photos of the real building (Prothom Alo, The Daily Star; only looked at, none of them is in the game) and its outline on OpenStreetMap. The Bangla words on it are drawn from Hind Siliguri, © 2015 Indian Type Foundry, SIL Open Font License 1.1.
- Letters: Barlow Semi Condensed, © 2017 The Barlow Project Authors, SIL Open Font License 1.1 (ui/font/OFL.txt).
- People's movements (standing, walking, jogging, sprinting): "Universal Animation Library" by Quaternius, CC0 (https://quaternius.com/packs/universalanimationlibrary.html), fitted to our own skeleton with tools/bake_moves.py.
- Ground, runways, aprons, rock and seat leather in the apps (Godot): scans from Poly Haven (https://polyhaven.com), CC0: asphalt_pit_lane, aerial_asphalt_01, asphalt_04, leafy_grass, rock_face_03, fabric_leather_02 (tex/s_*), evened out and made smaller here.
- The airline captain's 3D body was made with AI (Higgsfield), from a picture of a person who does not exist; skeleton, hands and movement are our own work.
- The gun's sound: a recording from the FlightGear F-35A project named above, GPL-2.0, cut for this game
- The jet pilot and the small-plane pilot: made with an AI picture and 3D tool (Higgsfield), fitted to our own skeleton
- Far clouds and high streaks: our own sums (tools/bank.c, tools/cirrus.py)
