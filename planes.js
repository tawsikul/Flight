// The aircraft. For each one: published figures first, then the numbers the
// flight model works out from them. Nothing here is drawn or animated.
//
// Where the figures come from (looked up 26 Dec 2026):
//   Cessna 172S    Cessna Pilot's Operating Handbook: 2,550 lb, 174 sq ft wing, 180 hp,
//                  stall 53 KCAS flaps up and 48 KCAS flaps down, 126 kt maximum.
//   777-300ER      Boeing, Skybrary, Aerocorner: span 64.8 m, length 73.9 m, 2 x GE90-115B
//                  at 513 kN, maximum landing weight 251,290 kg, approach 149 kt, Mach 0.84.
//   A380-800       Airbus facts and figures: span 79.8 m, wing 845 sq m, sweep 33.5 deg,
//                  4 engines at 70,000 lb (311 kN), maximum landing weight 394 t, Mach 0.85.
//   A350-900       Airbus: span 64.75 m, length 66.8 m, maximum landing weight 207 t,
//                  2 x Trent XWB-84 at 374.5 kN, Mach 0.85 cruise, Mach 0.89 maximum.
//   F-16C Block 50 US Air Force fact sheet and published specifications: wing 27.87 sq m,
//                  8,570 kg empty, 76.3 kN dry and 129 kN with afterburner, Mach 2, 9 g.
//   F-22A          US Air Force fact sheet: span 13.56 m, wing 78.04 sq m, 19,700 kg empty,
//                  2 x 116 kN dry and 156 kN with afterburner, Mach 2.25.
//   F-35A          Lockheed Martin: span 10.7 m, wing 42.7 sq m, 13,290 kg empty,
//                  111 kN military and 178 kN maximum thrust, Mach 1.6, 9 g.
// Marked "estimate" below: figures the makers do not publish (clean maximum lift of the
// airliners, fighter maximum lift and roll rates other than the F-16's, drag at zero lift).

const DEG = Math.PI / 180, KT = 0.514444, GRAV = 9.81, RHO0 = 1.225;

const RAW = {
  c172: {
    name: 'Cessna 172S', short: 'Cessna 172', kind: 'prop', note: 'Light trainer. Slow, gentle, direct controls.',
    span: 11.0, length: 8.28, S: 16.2, sweep: 0, mass: 1157, body: 1.25, cgFrac: 0.28,
    power: 134e3, propEff: 0.8, staticThrust: 2200, spool: 1.5, idle: 0,
    vsClean: 53, vsLand: 48, stallMass: 1157,            // KCAS at this weight
    CL0: 0.30, oswald: 0.75, CD0: 0.032,
    fbw: false, gmax: 3.8, gmin: -1.5, rollRate: 55, rollAt: 100,
    Cma: -0.9, Cmq: -12, Cm0: 0.025, Cme: 0.26, Clp: -0.47, Clb: -0.07, Cnb: 0.07, Cnr: -0.1, Cnd: 0.02, Cna: -0.008, CYb: -0.9,
    gyr: [0.25, 0.38, 0.39],
    wheelbase: 1.65, track: 2.53, gearH: 1.2, noseShare: 0.18, fixedGear: true, tailStrike: 14, xwind: 15, crashVz: 5, steer: 30, pedal: 10, steerV: 5,
    flaps: [['Up', 0], ['10°', 0.45], ['20°', 0.8], ['30°', 1]], takeoffFlap: 0, CDflap: 0.05, CDgear: 0,
    spoilers: false, mcrit: 0.6, kwave: 0.05,
    eye: [-0.21, 0.489, 0.13], wingY: 0.75, dihedral: 1.7,
  },
  b77w: {
    name: 'Boeing 777-300ER', short: '777-300ER', kind: 'airliner', note: 'Heavy twin. Fly-by-wire, slow to roll, long take-off.',
    span: 64.8, length: 73.9, S: 436.8, sweep: 31.6, mass: 250000, body: 6.2, cgFrac: 0.44,
    thrust: 2 * 513e3, engines: 2, engineR: 1.9, podClear: 0.74, spool: 0.2, idle: 0.05,
    vref: 149, stallMass: 251290, CLmaxClean: 1.45,       // clean lift: estimate
    CL0: 0.2, oswald: 0.8, LD: 19,
    fbw: true, protect: 1, turnComp: true, gmax: 2.5, gmin: -1, rollRate: 20,
    Cmq: -22, margin: 0.25, Clp: -0.38, Clb: -0.08, Cnb: 0.12, Cnr: -0.25, Cnd: 0.035, Cna: -0.004, CYb: -0.9,
    gyr: [0.24, 0.36, 0.45],
    reverse: 0.38, wheelbase: 31.22, track: 10.97, gearH: 5.5, noseShare: 0.08, tailStrike: 9.5, xwind: 38, crashVz: 4.5, steer: 70, pedal: 7, steerV: 6,
    flaps: [['Up', 0], ['1', 0.15], ['5', 0.3], ['15', 0.5], ['20', 0.62], ['25', 0.82], ['30', 1]], takeoffFlap: 3, CDflap: 0.075, CDgear: 0.018,
    spoilers: true, mcrit: 0.87, kwave: 0.25,
    eye: [-0.53, 1.10, -31.55], wingY: -1.5, dihedral: 6,
  },
  a388: {
    name: 'Airbus A380-800', short: 'A380', kind: 'airliner', note: 'The heaviest. Four engines, huge wing, lands slowly for its size.',
    span: 79.75, length: 72.72, S: 845, sweep: 33.5, mass: 390000, body: 7.14, bodyTall: 1.18, cgFrac: 0.46,
    thrust: 4 * 311e3, engines: 4, engineR: 1.6, podClear: 1.1, spool: 0.2, idle: 0.05,
    vref: 138, stallMass: 394000, CLmaxClean: 1.5,
    CL0: 0.2, oswald: 0.82, LD: 19,
    fbw: true, protect: 0.9, turnComp: true, gmax: 2.5, gmin: -1, rollRate: 15,
    Cmq: -22, margin: 0.25, Clp: -0.36, Clb: -0.08, Cnb: 0.12, Cnr: -0.25, Cnd: 0.035, Cna: -0.004, CYb: -0.9,
    gyr: [0.24, 0.36, 0.45],
    reverse: 0.24, wheelbase: 31.9, track: 12.46, gearH: 6.3, noseShare: 0.08, tailStrike: 12, xwind: 35, crashVz: 4.5, steer: 70, pedal: 6, steerV: 6,
    flaps: [['0', 0], ['1', 0.3], ['2', 0.55], ['3', 0.78], ['Full', 1]], takeoffFlap: 2, CDflap: 0.075, CDgear: 0.018,
    spoilers: true, mcrit: 0.88, kwave: 0.25,
    eye: [-0.55, 0.98, -28.62], wingY: -1.9, dihedral: 5.6,
  },
  a359: {
    name: 'Airbus A350-900', short: 'A350', kind: 'airliner', note: 'Modern heavy twin. Smooth fly-by-wire, cannot be stalled.',
    span: 64.75, length: 66.8, S: 442, sweep: 31.9, mass: 205000, body: 5.96, cgFrac: 0.46,
    thrust: 2 * 374.5e3, engines: 2, engineR: 1.75, podClear: 0.8, spool: 0.2, idle: 0.05,
    vref: 140, stallMass: 207000, CLmaxClean: 1.45,
    CL0: 0.2, oswald: 0.82, LD: 20.5,
    fbw: true, protect: 0.9, turnComp: true, gmax: 2.5, gmin: -1, rollRate: 15,
    Cmq: -22, margin: 0.25, Clp: -0.38, Clb: -0.08, Cnb: 0.12, Cnr: -0.25, Cnd: 0.035, Cna: -0.004, CYb: -0.9,
    gyr: [0.24, 0.36, 0.45],
    reverse: 0.38, wheelbase: 28.66, track: 10.6, gearH: 5.2, noseShare: 0.08, tailStrike: 11, xwind: 40, crashVz: 4.5, steer: 72, pedal: 6, steerV: 6,
    flaps: [['0', 0], ['1', 0.3], ['2', 0.55], ['3', 0.78], ['Full', 1]], takeoffFlap: 2, CDflap: 0.075, CDgear: 0.018,
    spoilers: true, mcrit: 0.88, kwave: 0.43,
    pitK: 0.80, eye: [-0.54, 1.46, -28.28], wingY: -1.5, dihedral: 6,
  },
  f16: {
    name: 'F-16C Fighting Falcon', short: 'F-16', kind: 'fighter', note: 'Light fighter. Rolls almost instantly, pulls 9 g, afterburner above 85% power.',
    span: 9.45, length: 15.06, S: 27.87, sweep: 32, mass: 10800, body: 1.5, cgFrac: 0.57,
    thrust: 76.3e3, thrustAB: 129e3, engines: 1, spool: 0.5, idle: 0.06,
    CLmaxClean: 1.6, CLmaxLand: 1.75, CL0: 0.05, oswald: 0.85, CD0: 0.02,          // lift and drag: estimates
    fbw: true, protect: 0.97, turnComp: false, gmax: 9, gmin: -3, rollRate: 300,
    Cmq: -12, margin: 0.1, Clp: -0.3, Clb: -0.06, Cnb: 0.12, Cnr: -0.3, Cnd: 0.03, Cna: 0, CYb: -0.8,
    gyr: [0.23, 0.38, 0.52],
    wheelbase: 4.0, track: 2.36, gearH: 1.75, noseShare: 0.1, tailStrike: 14, xwind: 25, crashVz: 5.5, steer: 32, steerV: 12,
    autoFlap: true, flaps: [['Auto', 0], ['Auto', 1]], takeoffFlap: 1, CDflap: 0.03, CDgear: 0.02,
    chute: { CdA: 15, vmax: 101, at: [0, 0.93, 5.5] },      // brake parachute, about 7 m across. Above roughly 195 knots it tears off
    spoilers: true, mcrit: 0.92, kwave: 0.041, machMax: 2.0, fins: 1,
    eye: [0, 1.046, -4.266], wingY: 0, dihedral: 0,
  },
  f22: {
    name: 'F-22A Raptor', short: 'F-22', kind: 'fighter', note: 'Big twin-engine fighter. Enormous thrust, supersonic without afterburner.',
    span: 13.56, length: 18.92, S: 78.04, sweep: 32, mass: 26000, body: 2.2, cgFrac: 0.56,
    thrust: 2 * 116e3, thrustAB: 2 * 156e3, engines: 2, spool: 0.5, idle: 0.06,
    CLmaxClean: 1.8, CLmaxLand: 1.9, CL0: 0.05, oswald: 0.85, CD0: 0.017,
    fbw: true, protect: 0.97, turnComp: false, gmax: 9, gmin: -3, rollRate: 240,       // roll rate: estimate
    Cmq: -12, margin: 0.1, Clp: -0.28, Clb: -0.06, Cnb: 0.12, Cnr: -0.3, Cnd: 0.03, Cna: 0, CYb: -0.8,
    gyr: [0.23, 0.38, 0.52],
    wheelbase: 6.04, track: 3.23, gearH: 1.9, noseShare: 0.1, tailStrike: 15, xwind: 25, crashVz: 5.5, steer: 32, steerV: 12,
    autoFlap: true, flaps: [['Auto', 0], ['Auto', 1]], takeoffFlap: 1, CDflap: 0.03, CDgear: 0.02,
    spoilers: true, mcrit: 0.92, kwave: 0.031, machMax: 2.25, fins: 2,
    eye: [0, 1.19, -6.9], wingY: 0, dihedral: 0,
  },
  f35: {
    name: 'F-35A Lightning II', short: 'F-35', kind: 'fighter', note: 'Stealth fighter. Heavy for one engine, very strong at low speed.',
    span: 10.7, length: 15.7, S: 42.7, sweep: 24.2, mass: 18500, body: 2.0, cgFrac: 0.61,
    thrust: 111e3, thrustAB: 178e3, engines: 1, spool: 0.5, idle: 0.06,
    // oswald is set so the most g it can hold in a level turn at Mach 0.8 and 15,000 ft is the
    // published 4.6 g (Pentagon test report for 2012, as reported by Flight Global)
    CLmaxClean: 1.7, CLmaxLand: 1.8, CL0: 0.05, oswald: 0.655, CD0: 0.021,
    fbw: true, protect: 0.97, turnComp: false, gmax: 9, gmin: -3, rollRate: 200,       // Lockheed's Code One magazine: "around 200 degrees per second" in flight testing
    Cmq: -12, margin: 0.1, Clp: -0.3, Clb: -0.06, Cnb: 0.12, Cnr: -0.3, Cnd: 0.03, Cna: 0, CYb: -0.8,
    gyr: [0.23, 0.38, 0.52],
    wheelbase: 6.08, track: 4.28, gearH: 2.15, noseShare: 0.1, tailStrike: 14, xwind: 25, crashVz: 5.5, steer: 32, steerV: 12,
    autoFlap: true, flaps: [['Auto', 0], ['Auto', 1]], takeoffFlap: 1, CDflap: 0.03, CDgear: 0.02,
    spoilers: true, mcrit: 0.92, kwave: 0.043, machMax: 1.6, fins: 2,
    eye: [0, 1.05, -6.337], wingY: 0, dihedral: 0,
  },
  mig29: {
    name: 'MiG-29', short: 'MiG-29', kind: 'fighter', note: 'Bangladesh Air Force blue. Small, very strong, climbs like a rocket. Shuts its front doors on the ground.',
    span: 11.36, length: 17.32, S: 38, sweep: 42, mass: 14900, body: 1.7, cgFrac: 0.61,
    thrust: 2 * 50e3, thrustAB: 2 * 81.4e3, engines: 2, spool: 0.45, idle: 0.06,
    CLmaxClean: 1.65, CLmaxLand: 1.8, CL0: 0.05, oswald: 0.8, CD0: 0.021,          // lift and drag: estimates
    fbw: true, protect: 0.97, turnComp: false, gmax: 9, gmin: -3, rollRate: 250,
    Cmq: -11, margin: 0.1, Clp: -0.3, Clb: -0.06, Cnb: 0.12, Cnr: -0.3, Cnd: 0.03, Cna: 0, CYb: -0.8,
    gyr: [0.23, 0.38, 0.52],
    wheelbase: 3.54, track: 3.22, gearH: 1.80, noseShare: 0.1, tailStrike: 13, xwind: 25, crashVz: 5.5, steer: 32, steerV: 12,
    autoFlap: true, flaps: [['Auto', 0], ['Auto', 1]], takeoffFlap: 1, CDflap: 0.03, CDgear: 0.02,
    chute: { CdA: 17, vmax: 86, at: [0, 0.07, 4.7] },      // brake parachute, 17 square metres, from the tube between the engines
    spoilers: true, mcrit: 0.92, kwave: 0.0284, machMax: 2.25, fins: 2, doors: true,
    eye: [0, 1.21, -4.92], wingY: 0, dihedral: 0, cobra: 100,
  },
  su35: {
    name: 'Su-27 Flanker', short: 'Su-27', kind: 'fighter', note: 'Big, strong and the king of the cobra: slow to 220 knots and press Cobra.',
    span: 14.7, length: 21.94, S: 62.04, sweep: 42, mass: 23400, body: 2.2, cgFrac: 0.595,
    thrust: 2 * 76.2e3, thrustAB: 2 * 122.6e3, engines: 2, spool: 0.45, idle: 0.06,
    CLmaxClean: 1.8, CLmaxLand: 1.95, CL0: 0.05, oswald: 0.82, CD0: 0.020,          // lift and drag: estimates
    fbw: true, protect: 0.97, turnComp: false, gmax: 9, gmin: -3, rollRate: 240,
    Cmq: -11, margin: 0.08, Clp: -0.29, Clb: -0.06, Cnb: 0.12, Cnr: -0.3, Cnd: 0.03, Cna: 0, CYb: -0.8,
    gyr: [0.23, 0.38, 0.52],
    wheelbase: 5.83, track: 4.38, gearH: 2.50, noseShare: 0.1, tailStrike: 13, xwind: 25, crashVz: 5.5, steer: 32, steerV: 12,
    autoFlap: true, flaps: [['Auto', 0], ['Auto', 1]], takeoffFlap: 1, CDflap: 0.03, CDgear: 0.02,
    chute: { CdA: 34, vmax: 84, at: [0, 0.12, 8.6] },      // two parachutes of 25 square metres from the spike between the engines, drawn as one
    spoilers: true, mcrit: 0.92, kwave: 0.022, machMax: 2.35, fins: 2,
    eye: [0, 1.50, -7.68], wingY: 0, dihedral: 0, cobra: 115,
  },
  // SR-71A: US Air Force and NASA fact sheets: span 55 ft 7 in, length 107 ft 5 in, wing 1,800 sq ft, 67,500 lb empty, 2 x J58 at 34,000 lb with afterburner,
  // Mach 3.2 at 85,000 ft. It took off with about a third of its fuel, so that is its weight here. Estimates: maximum lift, drag, roll rate
  sr71: {
    name: 'SR-71A Blackbird', short: 'SR-71', kind: 'fighter', spy: true, note: 'The fastest jet ever. Leaks fuel on the ground, then outruns missiles at Mach 3.2.',
    span: 16.94, length: 32.74, S: 167.2, sweep: 60, mass: 47000, body: 1.7, cgFrac: 0.645,
    thrust: 2 * 111e3, thrustAB: 2 * 151e3, engines: 2, spool: 0.32, idle: 0.06,
    CLmaxClean: 0.96, CLmaxLand: 1.0, CL0: 0.03, oswald: 0.8, CD0: 0.0105,
    fbw: true, protect: 0.9, turnComp: true, gmax: 3, gmin: -1, rollRate: 70,
    Cmq: -9, margin: 0.06, Clp: -0.22, Clb: -0.05, Cnb: 0.10, Cnr: -0.3, Cnd: 0.03, Cna: 0, CYb: -0.7,
    gyr: [0.24, 0.38, 0.50],
    wheelbase: 10.69, track: 5.0, gearH: 2.643, noseShare: 0.1, tailStrike: 13.5, xwind: 25, crashVz: 5, steer: 45, steerV: 11,
    autoFlap: true, flaps: [['Auto', 0], ['Auto', 1]], takeoffFlap: 1, CDflap: 0.006, CDgear: 0.012,
    chute: { CdA: 42, vmax: 112, at: [0, 0.85, 3.9] },
    spoilers: false, mcrit: 0.94, kwave: 0.008, machMax: 3.2, vmo: 257, ram: 0.92, fins: 2, delta: true, dials: true, light: 0.36,
    eye: [0, 0.72, -14.36], wingY: 0, dihedral: 0,
  },
  // Boeing: 787-9 span 60.12 m, length 62.81 m, 2 x GEnx-1B or Trent 1000 at about 330 kN, landing weight at most 192,777 kg, 254,011 kg at take-off, Mach 0.85 cruise.
  // Estimates: maximum lift, roll rate, best glide
  b789: {
    name: 'Boeing 787-9', short: '787-9', kind: 'airliner', note: 'The Dreamliner. A carbon body and wings that bend up like a bow.',
    span: 60.12, length: 62.81, S: 377, sweep: 32.2, mass: 190000, body: 5.77, bodyTall: 1.03, cgFrac: 0.45,
    thrust: 2 * 330e3, engines: 2, engineR: 1.7, podClear: 0.72, spool: 0.2, idle: 0.05,
    vref: 144, stallMass: 192777, CLmaxClean: 1.45,
    CL0: 0.2, oswald: 0.83, LD: 20.5,
    fbw: true, protect: 1, turnComp: true, gmax: 2.5, gmin: -1, rollRate: 17,
    Cmq: -22, margin: 0.25, Clp: -0.38, Clb: -0.08, Cnb: 0.12, Cnr: -0.25, Cnd: 0.035, Cna: -0.004, CYb: -0.9,
    gyr: [0.24, 0.36, 0.45],
    reverse: 0.38, wheelbase: 25.96, track: 9.69, gearH: 5.0, noseShare: 0.08, tailStrike: 10.5, xwind: 38, crashVz: 4.5, steer: 70, pedal: 7, steerV: 6,
    flaps: [['Up', 0], ['1', 0.15], ['5', 0.3], ['15', 0.5], ['20', 0.62], ['25', 0.82], ['30', 1]], takeoffFlap: 3, CDflap: 0.072, CDgear: 0.018,
    spoilers: true, mcrit: 0.88, kwave: 0.35,
    eye: [-0.57, 1.69, -25.63], wingY: -1.0, dihedral: 6,
  },
  // An-225: span 88.4 m, length 84 m, wing 905 sq m, 285 t empty, 640 t at most, 6 x D-18T at 229.5 kN, cruise about 800 km/h and 850 at most, up to 11,000 m.
  // Its controls are moved by wire. Estimates: maximum lift, roll rate, best glide
  a225: {
    name: 'Antonov An-225', short: 'An-225', kind: 'airliner', cargo: true, note: 'The biggest plane ever built. Six engines, 32 wheels, and the nose opens.',
    span: 88.4, length: 84, S: 905, sweep: 33, mass: 420000, body: 7.6, bodyTall: 1.25, cgFrac: 0.44,
    thrust: 6 * 229.5e3, engines: 6, engineR: 1.5, podClear: 2.4, spool: 0.17, idle: 0.05,
    vref: 138, stallMass: 420000, CLmaxClean: 1.45,
    CL0: 0.25, oswald: 0.80, LD: 18,
    fbw: true, protect: 1, turnComp: true, gmax: 2.3, gmin: -0.8, rollRate: 11,
    Cmq: -22, margin: 0.25, Clp: -0.38, Clb: -0.07, Cnb: 0.11, Cnr: -0.25, Cnd: 0.035, Cna: -0.004, CYb: -0.9,
    gyr: [0.26, 0.36, 0.45],
    reverse: 0.34, wheelbase: 28.70, track: 6.17, gearH: 6.2, noseShare: 0.08, tailStrike: 11, xwind: 30, crashVz: 4.2, steer: 50, pedal: 6, steerV: 5,
    flaps: [['0', 0], ['10', 0.25], ['20', 0.5], ['30', 0.75], ['40', 1]], takeoffFlap: 3, CDflap: 0.08, CDgear: 0.022,
    spoilers: true, mcrit: 0.80, kwave: 0.25, dials: true, light: 0.8,
    eye: [-0.52, 3.23, -28.90], wingY: 3.2, dihedral: -3,
  },
  // Concorde: span 25.6 m, length 62.1 m, wing 358 sq m, 78,700 kg empty, 185 t at take-off, 4 x Olympus 593 at 169 kN with reheat, Mach 2.04 at up to 60,000 ft,
  // lift-off about 217 kt, landing about 162 kt with the nose 11 degrees up (aerospaceweb.org, British Airways). No flaps: six elevons do everything
  conc: {
    name: 'Concorde', short: 'Concorde', kind: 'airliner', note: 'Mach 2 with a hundred people. The nose bends down so the pilots can see the runway.',
    span: 25.6, length: 62.1, S: 358.25, sweep: 57, mass: 128000, body: 2.9, bodyTall: 1.15, cgFrac: 0.575,
    thrust: 4 * 139e3, thrustAB: 4 * 169.3e3, engines: 4, engineR: 0.6, podClear: 1.6, spool: 0.26, idle: 0.05, reheat: 0.9,
    vref: 165, stallMass: 111000, CLmaxClean: 1.0,
    CL0: 0.02, oswald: 0.62, CD0: 0.0086,
    fbw: true, protect: 0.92, turnComp: true, gmax: 2.5, gmin: -1, rollRate: 28,
    Cmq: -9, margin: 0.08, Clp: -0.22, Clb: -0.06, Cnb: 0.11, Cnr: -0.25, Cnd: 0.035, Cna: -0.004, CYb: -0.7,
    gyr: [0.25, 0.38, 0.48],
    reverse: 0.36, wheelbase: 17.49, track: 7.46, gearH: 3.95, noseShare: 0.08, tailStrike: 12.5, xwind: 30, crashVz: 4.8, steer: 60, pedal: 7, steerV: 7,
    autoFlap: true, flaps: [['Auto', 0], ['Auto', 1]], takeoffFlap: 1, CDflap: 0, CDgear: 0.011,
    spoilers: false, mcrit: 0.94, kwave: 0.0075, machMax: 2.04, vmo: 273, ram: 1.12, noPods: true, delta: true, dials: true, light: 0.8,
    eye: [-0.52, 1.79, -26.90], wingY: -0.4, dihedral: 0,
  },
  // US Air Force fact sheet: span 172 ft, length 69 ft, height 17 ft, 4 x 17,300 lb of push, 160,000 lb empty, 336,500 lb at take-off, 167,000 lb of fuel.
  // No flaps and no tail: the outer edges split open to brake one side. Estimates: maximum lift, roll rate, best glide
  b2: {
    name: 'B-2 Spirit', short: 'B-2', kind: 'airliner', mil: true, note: 'Flying wing bomber. No tail, four engines, two bomb bays.',
    span: 52.42, length: 20.9, S: 478, sweep: 33, mass: 128000, body: 3.4, cgFrac: 0.6,
    thrust: 4 * 77e3, engines: 4, engineR: 0.9, podClear: 2.4, spool: 0.28, idle: 0.05,
    vref: 142, stallMass: 128000, CLmaxClean: 0.92,
    CL0: 0.1, oswald: 0.86, LD: 21,
    fbw: true, protect: 0.96, turnComp: true, gmax: 2.5, gmin: -1, rollRate: 26,
    Cmq: -10, margin: 0.12, Clp: -0.4, Clb: -0.05, Cnb: 0.07, Cnr: -0.22, Cnd: 0.02, Cna: -0.003, CYb: -0.35,
    gyr: [0.23, 0.34, 0.40],
    wheelbase: 9.76, track: 12.2, gearH: 3.24, noseShare: 0.12, tailStrike: 14, xwind: 30, crashVz: 5, steer: 60, steerV: 9,
    autoFlap: true, flaps: [['Auto', 0], ['Auto', 1]], takeoffFlap: 1, CDflap: 0.02, CDgear: 0.014,
    spoilers: true, mcrit: 0.86, kwave: 0.25, noPods: true,
    eye: [-0.66, 1.4, -7.5], wingY: 0, dihedral: 0,
  },
};

// Work out everything the flight model needs from the figures above.
// landing gear legs: travel of the main and nose legs (metres), how much of it is used standing still,
// gas force when hanging free compared with standing, tyre squash (metres). Travel figures are estimates
// from aircraft of the same size and duty; the maths on top is the usual gas-and-oil strut.
const LEGS = {
  sr71: { main: 0.36, nose: 0.32, rest: 0.66, pre: 0.15, tyre: 0.05 }, b789: { main: 0.46, nose: 0.42, rest: 0.72, pre: 0.15, tyre: 0.075 }, a225: { main: 0.45, nose: 0.42, rest: 0.72, pre: 0.15, tyre: 0.08 }, conc: { main: 0.48, nose: 0.42, rest: 0.72, pre: 0.15, tyre: 0.075 },
  c172: { main: 0.30, nose: 0.16, rest: 0.42, pre: 0.15, tyre: 0.03, steel: true },
  b77w: { main: 0.48, nose: 0.42, rest: 0.72, pre: 0.15, tyre: 0.075 }, a388: { main: 0.50, nose: 0.45, rest: 0.72, pre: 0.15, tyre: 0.08 }, a359: { main: 0.46, nose: 0.42, rest: 0.72, pre: 0.15, tyre: 0.075 },
  b2: { main: 0.46, nose: 0.40, rest: 0.70, pre: 0.15, tyre: 0.07 },
  f16: { main: 0.27, nose: 0.25, rest: 0.60, pre: 0.15, tyre: 0.04 }, f22: { main: 0.32, nose: 0.30, rest: 0.60, pre: 0.15, tyre: 0.045 }, f35: { main: 0.33, nose: 0.30, rest: 0.60, pre: 0.15, tyre: 0.045 }, mig29: { main: 0.28, nose: 0.26, rest: 0.60, pre: 0.15, tyre: 0.045 }, su35: { main: 0.34, nose: 0.31, rest: 0.60, pre: 0.15, tyre: 0.05 },
};
function derive(id, r) {
  const P = { id, ...r }, m = r.mass, b = r.span, L = r.length;
  P.AR = b * b / r.S;
  P.chord = r.S / b * 1.05;                                   // mean chord
  const t2 = Math.tan(r.sweep * DEG) ** 2;
  P.CLa = 2 * Math.PI * P.AR / (2 + Math.sqrt(4 + P.AR * P.AR * (1 + t2)));   // how fast lift grows with angle
  P.K = 1 / (Math.PI * r.oswald * P.AR);                      // drag caused by making lift
  if (r.LD) P.CD0 = 1 / (4 * P.K * r.LD * r.LD);              // from the best glide ratio
  // maximum lift, worked back from the real stall speeds: lift = weight at the stall
  const clAt = (kcas, mass) => 2 * mass * GRAV / (RHO0 * (kcas * KT) ** 2 * r.S);
  if (r.vsClean) P.CLmaxClean = clAt(r.vsClean, r.stallMass);
  if (r.vsLand) P.CLmaxLand = clAt(r.vsLand, r.stallMass);
  if (r.vref) P.CLmaxLand = clAt(r.vref / 1.23, r.stallMass); // rule for airliners: approach speed = 1.23 x stall speed
  P.dCL0 = (P.CLmaxLand - P.CLmaxClean) * 0.9;
  // how hard it is to start it turning, from weight and size
  P.Iz = m * (r.gyr[0] * b / 2) ** 2;                         // roll
  P.Ix = m * (r.gyr[1] * L / 2) ** 2;                         // pitch
  P.Iy = m * (r.gyr[2] * (b + L) / 4) ** 2;                   // yaw
  const stall = f => Math.sqrt(2 * m * GRAV / (RHO0 * r.S * (P.CLmaxClean + f * (P.CLmaxLand - P.CLmaxClean))));
  P.vsClean0 = stall(0); P.vsLand0 = stall(1); P.vsTakeoff = stall(r.flaps[r.takeoffFlap][1]);   // m/s at this weight
  if (r.fbw) {
    P.Cma = -P.CLa * r.margin; P.Cm0 = 0;
    const aTop = Math.max((P.CLmaxClean - r.CL0) / P.CLa, (P.CLmaxLand - r.CL0 - P.dCL0) / P.CLa) + 4 * DEG;
    P.Cme = -P.Cma * aTop / 0.8;
    P.pmax = r.rollRate * DEG;
    // a roll builds up over about half a turn rather than starting at full speed
    P.rollLag = r.kind === 'fighter' ? 0.35 : 0.5;
    P.Cla = 1.3 * P.pmax * -r.Clp * b / (2 * 1.25 * P.vsLand0);   // enough aileron for the full roll rate on approach
  } else {
    P.Cla = r.rollRate * DEG * -r.Clp * b / (2 * r.rollAt * KT);
  }
  P.Cmflap = 0;
  // wheels: [position, steers, has brakes, share of the weight]
  // A leg is a gas spring with oil forced through a hole, standing on a tyre. The stroke
  // (how far it can travel) is what sets how soft the landing is. Gas law: force grows as
  // the gas is squeezed, F = F0 (H / (H - x))^1.25. The Cessna's main legs are bent steel.
  const zn = -(1 - r.noseShare) * r.wheelbase, zm = r.noseShare * r.wheelbase, h = r.gearH, sag = 0.1 + 0.02 * h, LEG = LEGS[id];
  P.sag = sag; P.sideGrip = 0.72 * r.track / 2 / h;
  P.wheels = [[0, zn, true, false, r.noseShare], [-r.track / 2, zm, false, true, (1 - r.noseShare) / 2], [r.track / 2, zm, false, true, (1 - r.noseShare) / 2]]
    .map(([x, z, steer, brake, share], i) => {
      const load = share * m * GRAV, S = i ? LEG.main : LEG.nose, x0 = S * LEG.rest, steel = i > 0 && LEG.steel, F0 = load * (steel ? 0 : LEG.pre), H = steel ? 0 : x0 / (1 - LEG.pre ** 0.8), t0 = LEG.tyre, Kt = load / t0;
      return { r: [x, -(h - sag + x0 + t0), z], steer, brake, share, load, S, x0, t0, F0, H, steel, Kt, mu: Kt / 3600, rest: x0 + t0, c1: (steel ? 0.17 : 0.09) * load, c2: (steel ? 0.01 : 0.45) * load, c3: (steel ? 0.02 : 0.22) * load, meq: 0.0014 * load };
    });
  const zNose = -r.cgFrac * L, zTail = (1 - r.cgFrac) * L, d = r.body, tipY = r.wingY + b / 2 * Math.tan(r.dihedral * DEG);
  P.zNose = zNose; P.zTail = zTail; P.tipY = tipY;
  P.hull = [[0, -d * 0.2, zNose], [b / 2, tipY, zm + 0.1 * b * Math.tan(r.sweep * DEG)], [-b / 2, tipY, zm + 0.1 * b * Math.tan(r.sweep * DEG)], [0, d * 0.5 + 0.12 * L, zTail], [0, d * 0.55, zNose * 0.5], [0, -d * 0.5, 0]];
  if (r.kind === 'airliner' && !r.noPods) for (const f of (r.engines === 4 ? [0.3, 0.53] : [0.33])) for (const sx of [-1, 1]) P.hull.push([sx * f * b / 2, -h + r.podClear, zm - 0.12 * L * f * 2]);
  P.tailSkid = [0, -h + Math.tan(r.tailStrike * DEG) * (zTail * 0.92 - zm), zTail * 0.92];
  P.vmin = 0.4 * P.vsLand0;
  // a sensible approach speed: 1.3 x the landing stall speed, or for fighters the speed
  // that needs a 12 degree wing angle (they land nose-high and would scrape the tail if slower)
  P.vApp = r.kind === 'fighter' ? Math.sqrt(2 * m * GRAV / (RHO0 * r.S * (r.CL0 + P.dCL0 + P.CLa * 12 * DEG))) : 1.3 * P.vsLand0;
  P.vRotate = (r.kind === 'fighter' ? 1.25 : 1.08) * P.vsTakeoff;
  return P;
}

export const PLANES = {};
for (const id of Object.keys(RAW)) PLANES[id] = derive(id, RAW[id]);
export const PLANE_IDS = Object.keys(RAW);
