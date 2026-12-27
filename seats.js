// Where people sit and what they hold, for every aircraft. All measured in metres from the first pilot's eye: right, up, back.
// A hand: p = the spot it holds, f = where the fingers point, n = where the palm faces, c = how closed it is, on = the moving part it rides on.
// A foot: the ankle, how far the toes point up, and the pedal it rides on.
const grip = (on, p, side, c = 1.15) => ({ on, p, f: [side * 0.12, 0.28, -1], n: [side, 0.05, 0.12], c }), palm = (on, p, side, c = 0.85) => ({ on, p, f: [side * 0.12, -0.22, -1], n: [side * 0.3, -1, 0.1], c });
const foot = (x, y, z, tilt, on) => [x, y, z, tilt, on];
export const SEATS = {
  c172: [{ name: 'Pilot', at: [0, 0, 0] }, { name: 'Co-pilot', at: [0.42, 0, 0] }, { name: 'Back seat left', at: [0, 0.0, 0.76] }, { name: 'Back seat right', at: [0.42, 0.0, 0.76] }],
  // the fighters have one seat. With a friend aboard, the friend squeezes in sideways behind the pilot's shoulder
  f16: [{ name: 'Pilot', at: [0, 0, 0] }, { name: 'Squeezed in', at: [0.27, 0.06, 0.40], body: [0.08, 0.08, 0.45], tight: 1, turn: 1.25 }], f22: [{ name: 'Pilot', at: [0, 0, 0] }, { name: 'Squeezed in', at: [0.33, 0.06, 0.42], body: [0.13, 0.09, 0.46], tight: 1, turn: 1.25 }], f35: [{ name: 'Pilot', at: [0, 0, 0] }, { name: 'Squeezed in', at: [0.32, 0.05, 0.42], body: [0.17, 0.08, 0.46], tight: 1, turn: 1.25 }],
  a388: [{ name: 'Captain', at: [0, 0, 0] }, { name: 'First officer', at: [1.12, 0, 0] }, { name: 'Observer', at: [0.56, 0.12, 1.05] }],
  b77w: [{ name: 'Captain', at: [0, 0, 0] }, { name: 'First officer', at: [1.14, 0, 0] }, { name: 'Observer', at: [0.57, 0.12, 1.05] }],
}; SEATS.a359 = SEATS.a388;
export const HOLDS = {
  c172: [{ lean: 0.10, feet: { L: foot(-0.115, -0.935, -0.775, 0.7, 'a26'), R: foot(0.057, -0.935, -0.775, 0.7, 'a29') }, hands: { L: grip('a21', [-0.131, -0.318, -0.566], 1), R: palm('a5', [0.211, -0.452, -0.585], -1, 0.9) } },
    { lean: 0.10, feet: { L: foot(0.365, -0.935, -0.775, 0.7, 'a30'), R: foot(0.537, -0.935, -0.775, 0.7, 'a33') }, hands: { L: palm('a5', [0.211, -0.452, -0.585], 1, 0.9), R: grip('a22', [0.570, -0.318, -0.566], -1) } }],
  f16: [{ lean: 0.42, elbow: 0.12, feet: { L: foot(-0.15, -0.735, -0.83, 1.0, 'a1'), R: foot(0.15, -0.735, -0.83, 1.0, 'a2') }, hands: { L: palm('a4', [-0.375, -0.555, -0.222], 1, 1.0), R: grip('a0', [0.266, -0.555, -0.325], -1, 1.3) } }],
  f22: [{ lean: 0.24, elbow: 0.12, feet: { L: foot(-0.165, -0.86, -0.72, 0.9, 'a3'), R: foot(0.165, -0.86, -0.72, 0.9, 'a2') }, hands: { L: { on: 'a5', p: [-0.275, -0.50, -0.31], f: [0.1, 0.05, -1], n: [1, -0.45, 0], c: 0.95 }, R: grip('a6', [0.243, -0.450, -0.272], -1, 1.3) } }],
  f35: [{ lean: 0.26, elbow: 0.12, feet: { L: foot(-0.15, -0.83, -0.76, 0.9), R: foot(0.15, -0.83, -0.76, 0.9) }, hands: { L: { on: 'x1', p: [-0.370, -0.535, 0.0], f: [0.1, -0.05, -1], n: [0.8, -0.8, 0], c: 0.95 }, R: grip('m0', [0.318, -0.495, -0.312], -1, 1.3) } }],
  a388: [{ lean: 0.12, feet: { L: foot(-0.15, -1.09, -0.62, 0.15), R: foot(0.13, -1.09, -0.66, 0.15) }, hands: { L: grip('a0', [-0.268, -0.655, -0.558], 1, 1.3), R: palm('a14', [0.558, -0.715, -0.390], -1) } },
    { lean: 0.12, feet: { L: foot(0.99, -1.09, -0.66, 0.15), R: foot(1.27, -1.09, -0.62, 0.15) }, hands: { L: palm('a14', [0.558, -0.715, -0.390], 1), R: grip('a4', [1.388, -0.655, -0.558], -1, 1.3) } }],
  b77w: [{ lean: 0.12, feet: { L: foot(-0.13, -1.09, -0.64, 0.15), R: foot(0.17, -1.09, -0.64, 0.15) }, hands: { L: grip('a1', [-0.108, -0.450, -0.600], 1), R: palm('a6', [0.588, -0.488, -0.440], -1) } },
    { lean: 0.12, feet: { L: foot(0.97, -1.09, -0.64, 0.15), R: foot(1.27, -1.09, -0.64, 0.15) }, hands: { L: palm('a6', [0.588, -0.488, -0.440], 1), R: grip('a0', [1.248, -0.450, -0.600], -1) } }],
}; HOLDS.a359 = HOLDS.a388;
// passengers: feet on the floor, hands on the legs
export const REST = { lean: 0.02, feet: { L: foot(-0.12, -1.02, -0.50, 0.1), R: foot(0.12, -1.02, -0.50, 0.1) }, hands: { L: { p: [-0.135, -0.600, -0.30], f: [0.18, -0.12, -1], n: [0.1, -1, 0], c: 0.22 }, R: { p: [0.135, -0.600, -0.30], f: [-0.18, -0.12, -1], n: [-0.1, -1, 0], c: 0.22 } } };
// where you stand after climbing out: right and back from the balance point, from the ground plan of each plane
export const DOOR = { c172: [-1.9, 0.5], f16: [-2.6, -3.4], f22: [-3.2, -6.2], f35: [-2.9, -5.4], a359: [-7.5, -25], b77w: [-7.5, -26], a388: [-8.5, -24] };
