// Models the manufactured parts of the station with Sculta (https://github.com/wrong-nebula/sculta), whose
// solids are exact and closed, and saves them for model/kit.odin:
//   npm run fittings
// Sculta has Z up and the model Y, so that x, y and z here are x, -z and y there.
//
// The file has each part in the order of `Carving` there, as in scripts/kit.js: how many vertices and
// indices it has, then the positions, normals and UVs as floats, and the indices.
import {writeFile} from 'node:fs/promises';
import {loadSculta} from 'sculta-3d';

const OUTPUT = 'model/fittings.bin';

// `Leg`, `Foot`, `Seat` and what is of the gates stand on the floor, and the `Flap` turns around its
// origin. `Anchor`, `Bolt` and `Button` start where they are screwed down, `Rail_Bracket` where it holds
// the rail. What follows `Button` faces
// +z in the model or hangs from a ceiling. The others are around the middle of the armrest's own parts, where 2126 looks for them.
const PARTS = ['Leg', 'Foot', 'Anchor', 'Bracket', 'Rear_Arm', 'Front_Arm', 'Pad', 'Bolt', 'Seat',
  'Gate_Body', 'Gate_Plinth', 'Gate_Top', 'Flap', 'Rail_Bracket', 'Button',
  'Button_Ring', 'Handle', 'Clock_Case', 'Clock_Rim', 'Dial', 'Lever', 'Cup', 'Tray', 'Screen', 'Bin_Rim', 'Speaker', 'Dome_Base'];
const CODE = `
_rim = [(-0.478,0.028), (0.478,0.028), (0.478,0.056,0.008), (0.385,0.056,0.02), (0.33,0.085,0.03), (0.285,0.155,0.06), (0.325,0.235,0.05), (0.45,0.277,0.012), (0.45,0.301), (-0.45,0.301), (-0.45,0.277,0.012), (-0.325,0.235,0.05), (-0.285,0.155,0.06), (-0.33,0.085,0.03), (-0.385,0.056,0.02), (-0.478,0.056,0.008)]
_opening = [(-0.232,0.088,0.025), (0.232,0.088,0.025), (0.212,0.155,0.05), (0.245,0.238,0.02), (-0.245,0.238,0.02), (-0.212,0.155,0.05)]
Leg = extrude2d(fillet2d(_rim, segs=4) | cut2d(fillet2d(_opening, segs=4)), -0.026, 0.026, plane="yz") | bevel(sharp, 0.0026) | smooth(angle=40)
Foot = revolve([(0,0), (0.05,0), (0.052,0.004), (0.045,0.02), (0.03,0.029), (0,0.029)], segs=20) | smooth(angle=40)
Anchor = cyl(0.017, 0.003, segs=20, z0=0) | add(cyl(0.013, 0.011, segs=6, z0=0.003)) | add(cyl(0.007, 0.007, segs=12, z0=0.014)) | smooth(angle=30)
Bracket = extrude2d(fillet2d([(-0.069,-0.062), (0.069,-0.062), (0.069,-0.01,0.02), (0.05,0.062,0.018), (-0.05,0.05,0.018), (-0.069,-0.01,0.02)], segs=4), -0.0195, 0.0195, plane="yz") | bevel(sharp, 0.004, segs=2) | smooth(angle=40)
Rear_Arm = sweep(ellipse2d(0.02, 0.014, segs=14), bezier([(0,-0.0555,-0.1035), (0,-0.06,0), (0,0.03,0.02), (0,0.0555,0.1035)], segs=9), scale_end=0.8) | smooth(angle=50)
Front_Arm = sweep(ellipse2d(0.02, 0.014, segs=14), bezier([(0,0.048,-0.0965), (0,0.052,0), (0,-0.025,0.02), (0,-0.048,0.0965)], segs=9), scale_end=0.8) | smooth(angle=50)
Pad = extrude2d(fillet2d([(-0.1775,-0.034,0.012), (-0.15,-0.0225,0.03), (0.17,-0.0225,0.012), (0.1775,0.012,0.012), (0.1,0.0225,0.1), (-0.13,0.0225,0.05), (-0.1775,0.004,0.02)], segs=4), -0.025, 0.025, plane="yz") | bevel(sharp, 0.007, segs=3) | smooth(angle=50)
Bolt = revolve([(0,0), (0.0125,0), (0.0125,0.0016), (0.0098,0.0016), (0.0095,0.0035), (0.0075,0.006), (0.005,0.007), (0,0.007)], segs=16) | cut(cyl(0.0042, 0.01, segs=6, z0=0.0035)) | smooth(angle=30)
Seat = load("seat.obj") | subsurf(1) | smooth(angle=60)
Gate_Body = extrude2d(rect2d(0.24, 1.7, r=0.06, segs=6), 0.08, 0.99) | smooth(angle=30)
Gate_Plinth = extrude2d(rect2d(0.2, 1.64, r=0.05, segs=5), 0, 0.08) | smooth(angle=30)
Gate_Top = extrude2d(rect2d(0.256, 1.716, r=0.068, segs=6), 0.99, 1.03) | bevel(top_rim, 0.012, segs=3) | smooth(angle=40)
Flap = extrude2d(fillet2d([(0.012,-0.21,0.02), (0.3,-0.17,0.12), (0.425,0.02,0.09), (0.4,0.21,0.06), (0.012,0.21,0.02)], segs=6), -0.014, 0.014, plane="xz") | bevel(sharp, 0.004) | add(cyl(0.021, 0.46, segs=16)) | smooth(angle=40)
Rail_Bracket = tube([(0,0,0), (0,0,-0.045), (0.004,0,-0.072), (0.016,0,-0.092), (0.036,0,-0.102), (0.099,0,-0.104)], r=0.011) | add(cyl(0.034, 0.007, segs=20, axis=x), at=(0.0955,0,-0.104)) | smooth(angle=40)
Button = revolve([(0,0), (0.03,0), (0.03,0.012), (0.044,0.014), (0.047,0.02), (0.043,0.028), (0.028,0.034), (0,0.036)], segs=24) | smooth(angle=60)
Button_Ring = revolve([(0.056,0), (0.084,0), (0.084,0.018), (0.079,0.026), (0.066,0.026), (0.056,0.016)], segs=28) | cut(cyl(0.056, 0.1)) | rot(90,0,0) | smooth(angle=40)
Handle = tube([(0,0.004,-0.055), (0,-0.022,-0.055), (0,-0.034,-0.049), (0,-0.038,-0.036), (0,-0.038,0.036), (0,-0.034,0.049), (0,-0.022,0.055), (0,0.004,0.055)], r=0.008) | smooth(angle=50)
Clock_Case = revolve([(0,-0.104), (0.258,-0.104), (0.274,-0.099), (0.284,-0.085), (0.284,0.085), (0.274,0.099), (0.258,0.104), (0,0.104)], segs=48) | rot(90,0,0) | smooth(angle=50)
Clock_Rim = revolve([(0.26,0), (0.286,0), (0.294,0.008), (0.293,0.02), (0.284,0.028), (0.272,0.028), (0.262,0.02)], segs=48) | cut(cyl(0.262, 0.1)) | rot(90,0,0) | smooth(angle=50)
Dial = revolve([(0,0), (0.066,0), (0.066,0.006), (0.057,0.01), (0.055,0.035), (0.05,0.041), (0,0.041)], segs=32) | cut(cyl(0.006, 0.06, segs=8), at=[(0.059*cos(2*pi*i/12), 0.059*sin(2*pi*i/12), 0.041) for i in range(12)]) | cut(box(0.011, 0.07, 0.012), at=(0,0,0.041)) | rot(90,0,0) | smooth(angle=35)
Lever = cyl(0.029, 0.03, segs=24, z0=0) | add(extrude2d(fillet2d([(-0.02,-0.013,0.008), (0.05,-0.009,0.006), (0.066,-0.014,0.01), (0.066,0.014,0.01), (0.05,0.009,0.006), (-0.02,0.013,0.008)], segs=4), 0.026, 0.044)) | rot(0,0,-20) | rot(90,0,0) | smooth(angle=35)
Cup = extrude2d(rect2d(0.2, 0.132, r=0.02, segs=5) | cut2d(rect2d(0.168, 0.1, r=0.016, segs=3)), 0, 0.024) | bevel(between(top, sides), 0.003) | rot(90,0,0) | smooth(angle=40)
Tray = extrude2d(rect2d(0.5, 0.17, r=0.024, segs=5) | cut2d(rect2d(0.43, 0.11, r=0.018, segs=4)), 0, 0.026) | bevel(between(top, sides), 0.005) | rot(90,0,0) | smooth(angle=40)
Screen = extrude2d(rect2d(0.6, 0.47, r=0.026, segs=5) | cut2d(rect2d(0.53, 0.395, r=0.012, segs=4)), 0, 0.032) | bevel(between(top, sides), 0.006) | rot(90,0,0) | smooth(angle=40)
Bin_Rim = revolve([(0.081,0), (0.106,0), (0.113,0.005), (0.112,0.013), (0.103,0.022), (0.091,0.022), (0.082,0.013)], segs=32) | cut(cyl(0.082, 0.1)) | rot(90,0,0) | smooth(angle=50)
Speaker = revolve([(0,-0.012), (0.02,-0.012), (0.022,-0.008), (0.036,-0.008), (0.038,-0.012), (0.052,-0.012), (0.054,-0.008), (0.068,-0.008), (0.07,-0.012), (0.084,-0.012), (0.086,-0.008), (0.098,-0.008), (0.1,-0.016), (0.112,-0.016), (0.12,-0.008), (0.12,0), (0,0)], segs=32) | smooth(angle=30)
Dome_Base = revolve([(0,-0.035), (0.064,-0.035), (0.078,-0.03), (0.085,-0.018), (0.085,0), (0,0)], segs=28) | smooth(angle=50)
`;

// The moulded seat as a cage that Sculta rounds: a closed side profile swept across a shallow bowl, with
// the edges turned forward along the backrest and up along the cushion.
function seat() {
  const path = [
    [.337, .537], [.37, .552], [.427, .547], [.447, .514], [.451, .447], [.422, .244], [.43, .171], [.469, .13],
    [.525, .128], [.613, .105], [.729, .068], [.783, .052], [.799, .031], [.793, .008], [.77, .002], [.686, .024],
    [.568, .065], [.46, .082], [.411, .106], [.384, .179], [.39, .373], [.407, .478], [.387, .504], [.328, .508],
  ];
  const columns = [-1, -.962, -.82, -.5, 0, .5, .82, .962, 1];
  const lines = [], at = (i, j) => (i % path.length) * columns.length + j + 1;
  for (const [y, z] of path) {
    const back = Math.min(Math.max((y - .43) / .13, 0), 1);
    for (const p of columns) {
      const edge = p * p, lip = Math.abs(p) === 1 ? -.012 : 0;
      const turned = (back * .057 + (1 - back) * .029) * edge + lip;
      const width = .239 - .022 * back - .015 * (Math.max(.75, y) - .75) / .05;
      const up = y + turned * (1 - back) - .028 * edge ** 4 * back;
      const out = z + turned * back - .019 * edge ** 3 * (1 - back);
      lines.push(`v ${width * p} ${-out} ${up}`);
    }
  }
  for (let i = 0; i < path.length; i++) {
    for (let j = 0; j < columns.length - 1; j++) {
      lines.push(`f ${at(i, j)} ${at(i, j + 1)} ${at(i + 1, j + 1)} ${at(i + 1, j)}`);
    }
  }
  // Across the thickness at either side, from the front lip to the top.
  const last = columns.length - 1;
  for (let i = 0, k = path.length - 1; i + 1 < k; i++, k--) {
    const ring = [i, i + 1, k - 1, k].filter((v, n, all) => all.indexOf(v) === n);
    lines.push(`f ${ring.map(v => at(v, 0)).join(' ')}`, `f ${ring.reverse().map(v => at(v, last)).join(' ')}`);
  }
  return new TextEncoder().encode(lines.join('\n'));
}


// The only mesh of a binary glTF file, which has Y up.
function read(glb) {
  const file = Buffer.from(glb), length = file.readUInt32LE(12);
  const {accessors, bufferViews, meshes} = JSON.parse(file.toString('utf8', 20, 20 + length));
  const {attributes, indices} = meshes[0].primitives[0];
  const numbers = index => {
    const {bufferView, byteOffset = 0, componentType, count, type} = accessors[index];
    const Type = {5123: Uint16Array, 5125: Uint32Array, 5126: Float32Array}[componentType];
    const start = 28 + length + (bufferViews[bufferView].byteOffset ?? 0) + byteOffset;
    const size = count * {SCALAR: 1, VEC3: 3}[type] * Type.BYTES_PER_ELEMENT;
    return new Type(Uint8Array.from(file.subarray(start, start + size)).buffer);
  };
  return {positions: numbers(attributes.POSITION), normals: numbers(attributes.NORMAL), indices: numbers(indices)};
}

const session = (await loadSculta()).createSession();
session.insertAsset('seat.obj', seat());
const {ok, warnings, text} = session.eval(CODE, {strict: true});
if (!ok) {
  throw new Error(text);
}
// A profile that ends before the axis is filled up to it, so that a ring needs its opening cut.
for (const ring of ['Button_Ring', 'Clock_Rim', 'Cup', 'Tray', 'Screen', 'Bin_Rim']) {
  if (session.invariants(ring).genus !== 1) {
    throw new Error(`${ring} is closed`);
  }
}
// It warns that rounding the seat may wrinkle it, which it does not.
warnings.forEach(warning => console.warn(warning));
const words = [];
for (const part of PARTS) {
  const {positions, normals, indices} = read(session.exportBytes('glb', {part}));
  const count = positions.length / 3;
  words.push(count, indices.length);
  for (const floats of [positions, normals, new Float32Array(count * 2)]) {
    words.push(...new Uint32Array(floats.buffer));
  }
  words.push(...indices);
  console.log(`${part}: ${indices.length / 3} triangles`);
}
await writeFile(OUTPUT, new Uint8Array(new Uint32Array(words).buffer));
