// Models the parts of the station that no box can stand for, with Baku (https://github.com/anomalyco/baku):
//   ba script --root "$PWD" --params "{\"root\":\"$PWD\"}" scripts/kit.js
// and saves them for model/kit.odin, in the order of `Carving` there. Y is up, as in the model.
//
// The file is made of 32-bit words. For each part: how many vertices and indices it has, then the
// positions, normals and UVs as floats, and the indices.

const OUTPUT = 'model/kit.bin';

let seed = 1;
const random = () => (seed = seed * 16807 % 2147483647) / 2147483647;
const between = (low, high) => low + (high - low) * random();

const clear = () => {
  for (const o of [...D.objects]) {
    D.objects.remove(o);
  }
};

function object(vertices, faces) {
  const mesh = D.meshes.new('Part');
  mesh.from_pydata(vertices, [], faces);
  mesh.update();
  const o = D.objects.new('Part', mesh);
  C.scene.collection.objects.link(o);
  return o;
}

const box = ([x0, y0, z0], [x1, y1, z1]) => object(
  [[x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0], [x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]],
  [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [2, 3, 7, 6], [1, 2, 6, 5], [3, 0, 4, 7]]);

function modify(o, type, settings) {
  const modifier = o.modifiers.new(type, type);
  for (const [key, value] of Object.entries(settings)) {
    modifier[key] = value;
  }
  return o;
}

// `parts` are objects, with where each point of them is in the picture. Edges are round up to `angle`,
// where larger faces count for more, so that they stay flat. What lies behind `back` is left out.
function cast(parts, angle, back = -Infinity) {
  const positions = [], normals = [], uvs = [], indices = [], known = new Map();
  C.view_layer.update();
  const graph = C.evaluated_depsgraph_get();
  for (const [o, uv = () => [0, 0]] of parts) {
    const mesh = D.meshes.new_from_object(o.evaluated_get(graph));
    mesh.calc_loop_triangles();
    const at = [...mesh.vertices].map(v => v.co.toArray());
    const faces = [...mesh.polygons].map(p => ({normal: p.normal.toArray(), area: p.area, corners: [...p.vertices]}));
    const around = at.map(() => []);
    for (const face of faces) {
      for (const corner of face.corners) {
        around[corner].push(face);
      }
    }
    for (const t of mesh.loop_triangles) {
      const corners = [...t.vertices], {normal} = faces[t.polygon_index];
      if (corners.every(corner => at[corner][2] < back)) {
        continue;
      }
      for (const corner of corners) {
        const sum = [0, 0, 0];
        for (const {normal: n, area} of around[corner]) {
          if (n[0] * normal[0] + n[1] * normal[1] + n[2] * normal[2] > Math.cos(angle)) {
            n.forEach((x, axis) => sum[axis] += x * area);
          }
        }
        const p = at[corner], n = sum.map(x => x / Math.hypot(...sum)), where = uv(p);
        const key = [...p, ...n, ...where].map(x => Math.round(x * 1e3)).join();
        if (!known.has(key)) {
          known.set(key, known.size);
          positions.push(...p);
          normals.push(...n);
          uvs.push(...where);
        }
        indices.push(known.get(key));
      }
    }
    D.meshes.remove(mesh);
  }
  return {positions, normals, uvs, indices};
}

// Stone from a crusher: a ball that planes have cut flat, of radius 1.
function stone(detail) {
  bpy.ops.mesh.primitive_ico_sphere_add({subdivisions: 3, radius: 1});
  const o = C.object;
  const cuts = Array.from({length: 13}, () => {
    const height = between(-1, 1), turn = between(0, 2 * Math.PI), flat = Math.sqrt(1 - height * height);
    return [flat * Math.cos(turn), flat * Math.sin(turn), height, between(.52, .82)];
  });
  for (const v of o.data.vertices) {
    const p = v.co.toArray();
    for (const [x, y, z, far] of cuts) {
      const over = Math.max(0, p[0] * x + p[1] * y + p[2] * z - far);
      p[0] -= over * x;
      p[1] -= over * y;
      p[2] -= over * z;
    }
    v.co = p;
  }
  return modify(o, 'DECIMATE', {ratio: detail});
}

// A sleeper of concrete, 2.08 long: narrower at the top, lower between the rails, and with
// `chips` broken from its edges.
function sleeper(chips) {
  const RINGS = [[-1.04, .0], [-.8, 0], [-.36, 0], [-.18, -.026], [.18, -.026], [.36, 0], [.8, 0], [1.04, 0]];
  const vertices = [], faces = [];
  for (const [x, low] of RINGS) {
    const top = .08 + low;
    vertices.push(...[[-.123, -.08], [-.123, -.02], [-.104, top - .012], [-.09, top], [.09, top], [.104, top - .012],
      [.123, -.02], [.123, -.08]].map(([z, y]) => [x, y, z]));
  }
  for (let ring = 0; ring + 1 < RINGS.length; ring++) {
    for (let i = 0; i < 8; i++) {
      const a = ring * 8 + i, b = ring * 8 + (i + 1) % 8;
      faces.push([a, a + 8, b + 8, b].reverse());
    }
  }
  const last = (RINGS.length - 1) * 8;
  faces.push([0, 1, 2, 3, 4, 5, 6, 7].reverse(), [0, 1, 2, 3, 4, 5, 6, 7].map(i => last + i));
  const o = object(vertices, faces);
  for (let i = 0; i < chips; i++) {
    const bite = stone(.06);
    const size = between(.03, .055);
    bite.scale = [size * between(1, 2), size, size];
    bite.rotation_euler = [between(0, 6), between(0, 6), between(0, 6)];
    const end = random() < .5;
    bite.location = [end ? 1.05 * Math.sign(random() - .5) : between(-.95, .95), .085, (random() < .5 ? -1 : 1) * .112];
    modify(o, 'BOOLEAN', {operation: 'DIFFERENCE', object: bite, solver: 'EXACT'});
  }
  return o;
}

// A bay of a building with its window. Pixels count from the top left of its tile, 256 along each side,
// and are where `room` in art/city.odin draws the same things. The bay is a unit square, but goes
// meters into the wall, and out of it.
const SIDE = 3; // Meters that a bay is roughly wide and high, for round edges.
function bay({x, y, h, panes, transom, recess, shutter}) {
  const w = 256 - 2 * x;
  const place = (px, py, z) => [(px / 256 - .5) * SIDE, (.5 - py / 256) * SIDE, z];
  const pixels = ([X, Y]) => [(X / SIDE + .5) * 256, (.5 - Y / SIDE) * 256];
  const own = p => pixels(p);
  const row = py => p => [Math.min(Math.max(pixels(p)[0], x + 8), x + w - 8), py];
  const column = px => p => [px, Math.min(Math.max(pixels(p)[1], y + 8), y + h - 8)];
  const parts = [];
  const flat = (x0, y0, x1, y1, z, uv) => parts.push([object(
    [place(x0, y1, z), place(x1, y1, z), place(x1, y0, z), place(x0, y0, z)], [[0, 1, 2, 3]]), uv]);
  const bar = (x0, y0, x1, y1, z0, z1, uv, width = .008) => parts.push([
    modify(box(place(x0, y1, z0), place(x1, y0, z1)), 'BEVEL', {width, segments: 1, limit_method: 'NONE'}), uv]);
  const right = x + w, bottom = y + h;
  // The wall around the opening, and into it.
  for (const [x0, y0, x1, y1] of [[0, 0, 256, y], [0, bottom, 256, 256], [0, y, x, bottom], [right, y, 256, bottom]]) {
    flat(x0, y0, x1, y1, 0, own);
  }
  const wall = row(y - 9);
  const deep = [[x, y], [right, y], [right, bottom], [x, bottom]];
  deep.forEach(([ax, ay], i) => {
    const [bx, by] = deep[(i + 1) % 4];
    parts.push([object([place(ax, ay, 0), place(bx, by, 0), place(bx, by, -recess), place(ax, ay, -recess)], [[3, 2, 1, 0]]), wall]);
  });
  flat(x, y, right, bottom, -recess, own);
  const front = -recess + .07, frame = column(x + 3.4);
  bar(x, y, x + 5, bottom, -recess - .01, front, frame);
  bar(right - 5, y, right, bottom, -recess - .01, front, frame);
  bar(x + 4, y, right - 4, y + 5, -recess - .01, front, frame);
  bar(x + 4, bottom - 6, right - 4, bottom - 1, -recess - .01, front, frame);
  if (shutter) {
    bar(x - 5, y - 13, right + 5, y + 2, -.02, .15, frame, .015);
    const SLATS = 30, vertices = [], faces = [];
    const from = y + 2, high = (h - 4) / SLATS;
    for (let i = 0; i <= SLATS * 2; i++) {
      const z = -recess * .45 + (i % 2 ? .018 : 0);
      vertices.push(place(x + 2, from + high * i / 2, z), place(right - 2, from + high * i / 2, z));
      if (i) {
        faces.push([2 * i - 2, 2 * i, 2 * i + 1, 2 * i - 1]);
      }
    }
    parts.push([object(vertices, faces), own]);
  } else {
    const span = (w - 6) / panes;
    for (let k = 1; k < panes; k++) {
      // One pane slides in front of the other.
      bar(x + span * k, y + 4, x + span * k + 6, bottom - 5, -recess - .01, front - .025, frame);
    }
    if (transom) {
      bar(x + 4, y + h * transom - 1, right - 4, y + h * transom + 4, -recess - .01, front - .015, frame);
    }
  }
  bar(x - 4, bottom - 1, right + 4, bottom + 4, -.05, .075, row(bottom), .012);
  bar(x - 4, y - 5, right + 4, y - 1, -.02, .035, wall);
  const {positions, normals, uvs, indices} = cast(parts, 1, -recess - .001);
  return {
    positions: positions.map((p, i) => i % 3 < 2 ? p / SIDE : p),
    normals, indices,
    uvs: uvs.map((p, i) => i % 2 ? 1 - p / 256 : p / 256),
  };
}

await ba.session.reset({});
const build = [
  ...Array.from({length: 8}, () => () => cast([[stone(.045)]], .35)),
  ...[2, 3, 5].map(chips => () => cast([[sleeper(chips)]], .5)),
  () => bay({x: 39, y: 42, h: 184, panes: 2, transom: .63, recess: .17}),
  () => bay({x: 39, y: 42, h: 132, panes: 2, transom: .63, recess: .17}),
  () => bay({x: 1, y: 37, h: 145, panes: 3, recess: .09}),
  () => bay({x: 84, y: 60, h: 62, panes: 2, recess: .13}),
  () => bay({x: 39, y: 42, h: 184, panes: 2, recess: .17, shutter: true}),
  () => bay({x: 39, y: 42, h: 132, panes: 2, recess: .17, shutter: true}),
];
const words = [], sizes = [];
for (const make of build) {
  clear();
  const part = make();
  const count = part.positions.length / 3;
  sizes.push([count, part.indices.length / 3]);
  const floats = new Float32Array([...part.positions, ...part.normals, ...part.uvs]);
  words.push(count, part.indices.length, ...new Uint32Array(floats.buffer), ...part.indices);
}
fs.write_bytes(OUTPUT, new Uint8Array(new Uint32Array(words).buffer));
return {sizes, bytes: words.length * 4};
