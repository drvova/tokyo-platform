// Models the parts of the station that no box can stand for, with Baku (https://github.com/anomalyco/baku):
//   ba script --root "$PWD" --params '{"sans":"…/NotoSansJP_700Bold.ttf","serif":"…/NotoSerifJP_700Bold.ttf"}' scripts/kit.js
// with the fonts of @expo-google-fonts/noto-sans-jp and noto-serif-jp, and saves them for model/kit.odin.
// Y is up, as in the model.
//
// The file is made of 32-bit words. For each part, in the order of `Carving` there: how many
// vertices and indices it has, then the positions, normals and UVs as floats, and the indices. After
// them is the number of letters, and for each whether it has serifs, its code point, its advance as a
// float and the same two numbers, then `Packed_Vertex`es of model/lettering.odin and 16-bit indices,
// filled up to a whole word.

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
// One that is `far` has only what shows from the platform.
function bay({x, y, h, panes, transom, recess, shutter, far}) {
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
  if (!far) {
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
  }
  const {positions, normals, uvs, indices} = cast(parts, 1, -recess - .001);
  return {
    positions: positions.map((p, i) => i % 3 < 2 ? p / SIDE : p),
    normals, indices,
    uvs: uvs.map((p, i) => i % 2 ? 1 - p / 256 : p / 256),
  };
}

// A tower in a unit cube, for the pictures of `high_rise` in art/city.odin: twelve floors, with the
// windows of each set back between piers, or in ribbons around it without any `columns`.
function tower(columns, inset) {
  const FLOORS = 12, BACK = .5 - .02;
  const PLAIN = .001; // Across the picture, where only wall is painted.
  const quads = [];
  const quad = (corners, plain) => {
    const o = object(corners, [[0, 1, 2, 3]]);
    const along = Math.abs(corners[0][0] - corners[1][0]) > Math.abs(corners[0][2] - corners[1][2]) ? 0 : 2;
    quads.push([o, p => [plain ? PLAIN : p[along] + .5, p[1] + .5]]);
  };
  const sides = [[1, 0], [0, 1], [-1, 0], [0, -1]]; // Which way each faces.
  const at = ([x, z], out, across, y) => [x * out + z * across, y, z * out - x * across];
  for (const side of sides) {
    const strip = (out0, y0, out1, y1, plain) => quad(
      [at(side, out0, out0, y0), at(side, out0, -out0, y0), at(side, out1, -out1, y1), at(side, out1, out1, y1)].reverse(), plain);
    let from = -.5;
    for (let floor = 0; floor < FLOORS; floor++) {
      const top = -.5 + (floor + 1) / FLOORS, sill = top - 67 / 1024, head = top - 8 / 1024;
      strip(.5, from, .5, sill, false);
      strip(.5, sill, BACK, sill, true);
      strip(BACK, sill, BACK, head, false);
      strip(BACK, head, .5, head, true);
      from = head;
    }
    strip(.5, from, .5, .5, false);
    const wide = inset / 768;
    for (let k = 0; columns && k <= columns; k++) {
      const low = Math.max(k / columns - wide, 0) - .5, high = Math.min(k / columns + wide, 1) - .5;
      const upright = (out0, a, out1, b, plain) => quad(
        [at(side, out0, a, -.5), at(side, out1, b, -.5), at(side, out1, b, .5), at(side, out0, a, .5)], plain);
      upright(.5, high, .5, low, false);
      upright(BACK, high, .5, high, true);
      upright(.5, low, BACK, low, true);
    }
  }
  quad([[-.5, .5, .5], [.5, .5, .5], [.5, .5, -.5], [-.5, .5, -.5]], true);
  return cast(quads, .1);
}

// Made in meters, but saved for a unit box that is stretched to `size`.
const shrunk = (part, size) => ({
  ...part,
  positions: part.positions.map((p, i) => p / size[i % 3]),
  normals: part.normals.map((_, i) => {
    const at = i - i % 3, n = size.map((s, axis) => part.normals[at + axis] * s);
    return n[i % 3] / Math.hypot(...n);
  }),
});

// Corrugated iron, thin and open at its edges, for the picture of the same name.
function roofing(waves, depth) {
  const WIDTH = 4.199, HEIGHT = .053, THICKNESS = .005, STEPS = 6;
  const vertices = [], faces = [];
  for (let i = 0; i <= waves * STEPS; i++) {
    const y = (HEIGHT - THICKNESS) / 2 * Math.cos(i / STEPS * 2 * Math.PI) + THICKNESS / 2, z = (i / waves / STEPS - .5) * depth;
    vertices.push([-WIDTH / 2, y, z], [WIDTH / 2, y, z]);
    if (i) {
      faces.push([2 * i - 2, 2 * i, 2 * i + 1, 2 * i - 1]);
    }
  }
  const o = modify(object(vertices, faces), 'SOLIDIFY', {thickness: THICKNESS, offset: -1, use_rim: false});
  const PICTURE = 1.995; // Meters.
  return shrunk(cast([[o, ([x, , z]) => [z / PICTURE + .5, x / PICTURE]]], 1), [WIDTH, HEIGHT, depth]);
}

// The corners of an opening with round ones.
function rounded(x0, y0, x1, y1, radius, steps = 4) {
  return [[x1, y1], [x0, y1], [x0, y0], [x1, y0]].flatMap(([x, y], corner) => Array.from({length: steps + 1}, (_, i) => {
    const turn = (corner + i / steps) * Math.PI / 2;
    return [x - Math.sign(x - x0 || -1) * radius + radius * Math.cos(turn), y - Math.sign(y - y0 || -1) * radius + radius * Math.sin(turn)];
  }));
}

// Sheet metal from `back` to `front`, cut to the first of `outlines` with openings at the others, and
// with its edges rolled over.
function pressed(outlines, back, front, roll, steps = 0) {
  const curve = D.curves.new('Pressed', 'CURVE');
  Object.assign(curve, {dimensions: '2D', fill_mode: 'BOTH', extrude: (front - back) / 2 - roll, bevel_depth: roll, bevel_resolution: steps, offset: -roll});
  for (const outline of outlines) {
    const spline = curve.splines.new('POLY');
    spline.points.add(outline.length - 1);
    outline.forEach(([x, y], i) => spline.points[i].co = [x, y, 0, 1]);
    spline.use_cyclic_u = true;
  }
  const o = D.objects.new('Pressed', curve);
  C.scene.collection.objects.link(o);
  const part = cast([[o]], .6);
  part.positions = part.positions.map((p, i) => i % 3 === 2 ? p + (back + front) / 2 : p);
  return part;
}

// The side of a car of the train from end to end, as in model/train.odin: four doorways, and three
// windows between them.
const car_side = () => pressed([
  rounded(-9.755, -.07, 9.755, 2.406, .02, 1),
  ...[-7.5, -2.5, 2.5, 7.5].map(x => rounded(x - .7, .03, x + .7, 2.105, .05)),
  ...[-5, 0, 5].map(x => rounded(x - 1.45, .8, x + 1.45, 1.83, .09)),
], -.03, .03, .01);

// Sheets of paper that what is printed on them rises from, by pixels of `POSTER` from the top left.
// They are a unit square, and rise in meters.
const POSTER = [800, 1100];
const smooth = (from, to, x) => {
  const t = Math.min(Math.max((x - from) / (to - from), 0), 1);
  return t * t * (3 - 2 * t);
};
// A dome, or with `flat` a disk with round edges, around a point.
const dome = (x, y, cx, cy, rx, ry, turn = 0, flat = 0) => {
  const dx = x - cx, dy = y - cy, c = Math.cos(turn), s = Math.sin(turn);
  const far = Math.hypot((dx * c + dy * s) / rx, (dy * c - dx * s) / ry);
  return Math.sqrt(Math.max(1 - Math.max(far - flat, 0) ** 2 / (1 - flat) ** 2, 0));
};
const to_line = (x, y, points) => Math.min(...points.slice(1).map(([bx, by], i) => {
  const [ax, ay] = points[i], dx = bx - ax, dy = by - ay;
  const t = Math.min(Math.max(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy), 0), 1);
  return Math.hypot(x - ax - dx * t, y - ay - dy * t);
}));
const plate = (x, y, x0, y0, x1, y1) => smooth(-3, 3, Math.min(x - x0, x1 - x, y - y0, y1 - y));
// The routes that art/posters.odin draws on the plan of fares.
const routes = () => [...fs.read('art/posters.odin').match(/lines := [^]*?\n}\n/)[0].matchAll(/{{(.*)}}}/g)]
  .map(([, bends]) => bends.split('}, {').map(bend => bend.split(',').map(Number)));
const journey = (x, y) => {
  const slope = x < 395 ? (x - 60) / 335 : (690 - x) / 295;
  const ridge = 310 - 130 * Math.max(slope, 0) ** 1.7;
  const mountain = y < 330 ? .012 * smooth(0, 90, y - ridge) : 0;
  const hills = y < 335 && x > 430 ? .009 * smooth(0, 20, y - 305 + (x - 430) * .14) : 0;
  const train = .017 * Math.sqrt(Math.max(1 - ((y - 345) / 12) ** 2, 0)) * smooth(63, 100, x);
  const field = y < 548 ? .016 * smooth(362, 540, y) * smooth(548, 540, y) : 0;
  return Math.max(mountain, hills, train, field);
};
const noodles = (x, y) => {
  if (x > 634 && x < 742 && y > 318 && y < 763) {
    return .031 * plate(x, y, 639, 323, 737, 758);
  }
  const far = Math.hypot((x - 372) / 374, (y - 598) / 362);
  const bowl = far > 1 ? 0 : .027 * smooth(1, .93, far) - .013 * smooth(.9, .78, far);
  const food = Math.max(
    .018 * dome(x, y, 131, 580, 76, 95, .2), .017 * dome(x, y, 372, 480, 135, 125),
    .010 * dome(x, y, 288, 690, 108, 96, .1, .5), .012 * dome(x, y, 470, 685, 92, 112, .35, .5),
    .009 * dome(x, y, 562, 525, 72, 140, -.3, .5));
  const spoon = to_line(x, y, [[300, 372], [345, 340], [430, 335], [540, 378], [640, 400], [800, 365]]);
  // The name of the shop is printed across its near rim, and needs even ground.
  const sinks = smooth(885, 800, y);
  return Math.max((bowl + food) * sinks, spoon < 20 ? .024 + .009 * Math.sqrt(1 - (spoon / 20) ** 2) : 0);
};
const festival = (x, y) => Math.max(plate(x, y, -9, 843, 809, 1109) * .004,
  ...[87, 226, 350, 462, 591, 735].map(cx => {
    const cy = 230 + 70 * Math.sin(cx * 2), dy = Math.abs(y - cy - 1);
    const lantern = dy < 117 ? Math.sqrt(Math.max(1 - ((x - cx) / 61) ** 2, 0)) * (1 - (dy / 125) ** 6)
      * (.95 + .05 * Math.cos((y - cy) / 13 * 2 * Math.PI)) : 0;
    const cap = dy < 139 ? .55 * Math.sqrt(Math.max(1 - ((x - cx) / 48) ** 2, 0)) : 0;
    return .034 * Math.max(lantern, cap, y < cy && Math.abs(x - cx) < 6 ? .12 : 0);
  }));
const fares = () => {
  const lines = routes();
  return (x, y) => {
    let high = 0;
    for (const line of lines) {
      high = Math.max(high, .005 * smooth(9, 4, to_line(x, y, line)));
    }
    return Math.max(high, .006 * plate(x, y, 158, 302, 276, 351), .004 * plate(x, y, -9, -9, 809, 94),
      .004 * plate(x, y, -9, 935, 809, 1109));
  };
};
function paper(rise, triangles) {
  const COLUMNS = 160, ROWS = 220, vertices = [], faces = [];
  for (let j = 0; j <= ROWS; j++) {
    for (let i = 0; i <= COLUMNS; i++) {
      const u = i / COLUMNS, v = j / ROWS;
      // Paper is never quite flat.
      const waves = .0012 * (1 + Math.sin(u * 7 + v * 3) * Math.sin(v * 9 - u * 2)) * Math.min(1, 12 * Math.min(u, v, 1 - u, 1 - v));
      vertices.push([u - .5, .5 - v, rise(u * POSTER[0], v * POSTER[1]) + waves]);
      if (i && j) {
        const a = j * (COLUMNS + 1) + i;
        faces.push([a, a - COLUMNS - 1, a - COLUMNS - 2, a - 1]);
      }
    }
  }
  // Reduced as large as it hangs, for what is steep to count.
  const o = object(vertices.map(([x, y, z]) => [x * .856, y * 1.205, z]), faces);
  modify(o, 'DECIMATE', {ratio: triangles / (COLUMNS * ROWS * 2)});
  const part = cast([[o, ([x, y]) => [x / .856 + .5, y / 1.205 + .5]]], .9);
  part.positions = part.positions.map((p, i) => i % 3 === 0 ? p / .856 : i % 3 === 1 ? p / 1.205 : p);
  return part;
}

// A letter one em high that stands on the origin and out of a sign, with its edges broken. What
// art/ wants raised but is not here stays painted.
const SANS = '0123456789.‒・（）、。↓↑←→ACEKPST()eijnotxōＳＴＯＰ' + 'こうえんじあさがやなかのお' + 'カラオケゼミホーム'
  + '高円寺中央線快速立川八王子尾方面野新宿東京出口北南改札総武千葉入禁止'
  + '部屋探富士薬局歯科杉並信用金庫個別指導塾珈琲茶房商店街魚市場古着倉土日し首都圏鉄道路図';
const SERIF = '高円寺純情商店街珈琲茶房北口魚市場古着倉庫旅は、つづく。あの頃列車最後一滴まで旨辛味噌麺処杉家東京阿波おどり';
const DEPTH = .07, CHAMFER = .006;
function letter(font, character) {
  const written = (body, size) => {
    const curve = D.curves.new('Letter', 'FONT');
    curve.font = font;
    curve.body = body;
    curve.size = size;
    // The bends of kanji are short, and there are many of them.
    curve.resolution_u = /\p{Script=Han}/u.test(body) ? 1 : 2;
    const o = D.objects.new('Letter', curve);
    C.scene.collection.objects.link(o);
    return o;
  };
  const width = body => {
    const o = written(body, 1);
    C.view_layer.update();
    return o.dimensions.x;
  };
  const step = body => width(`|${body}|`) - width('||');
  // Blender makes fonts smaller by how much room their lines take, but every kanji is one em wide.
  const em = step('高'), advance = step(character) / em;
  const o = written(character, 1 / em);
  // The base is wider than the font by the chamfer, and a broad one would close the narrow openings
  // of kanji. An offset cannot make up for it: Blender moves some strokes the wrong way.
  Object.assign(o.data, {extrude: DEPTH - CHAMFER, bevel_depth: CHAMFER, bevel_resolution: 0});
  // It is as deep behind the sign, where nothing is needed.
  const part = cast([[o]], .6, 1e-4);
  part.positions = part.positions.map((p, i) => i % 3 === 2 ? Math.max(p, 0) : p);
  return {...part, advance};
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
  () => bay({x: 39, y: 42, h: 184, recess: .17, far: true}),
  () => bay({x: 39, y: 42, h: 132, recess: .17, far: true}),
  () => bay({x: 1, y: 37, h: 145, recess: .09, far: true}),
  () => bay({x: 84, y: 60, h: 62, recess: .13, far: true}),
  () => tower(6, 16),
  () => tower(0),
  () => paper(journey, 1500),
  () => paper(noodles, 2400),
  () => paper(festival, 2400),
  () => paper(fares(), 3000),
  () => roofing(15, 1.995),
  () => roofing(7, .913),
  car_side,
  () => pressed([rounded(-.345, -1.035, .345, 1.035, .02, 1), rounded(-.21, -.195, .21, .785, .07)], -.012, .012, .008),
  () => pressed([rounded(-.235, -.515, .235, .515, .09), rounded(-.2, -.48, .2, .48, .06)], 0, .012, .004),
  () => pressed([rounded(-1.5, -.565, 1.5, .565, .13), rounded(-1.43, -.495, 1.43, .495, .07)], 0, .018, .006),
  () => pressed([rounded(-1.44, -.106, 1.44, 2.652, .2, 6), rounded(-1.33, .57, 1.33, 2.56, .13, 6)], -.2245, .31, .05, 2),
];
const words = [], sizes = [];
const save = ({positions, normals, uvs, indices}) => {
  const count = positions.length / 3;
  sizes.push(indices.length / 3);
  words.push(count, indices.length);
  for (const floats of [positions, normals, uvs]) {
    words.push(...new Uint32Array(new Float32Array(floats).buffer));
  }
  words.push(...indices);
};
for (const make of build) {
  clear();
  save(make());
}
words.push([...SANS].length + [...SERIF].length);
for (const [i, [path, characters]] of [[params.sans, SANS], [params.serif, SERIF]].entries()) {
  const font = D.fonts.load(path);
  for (const character of characters) {
    clear();
    const {positions, normals, indices, advance} = letter(font, character), count = positions.length / 3;
    const [bits] = new Uint32Array(new Float32Array([advance]).buffer);
    words.push(i, character.codePointAt(0), bits, count, indices.length);
    for (let v = 0; v < count; v++) {
      // None faces backwards, so that two axes of a normal tell the third.
      const [x, y, z] = positions.slice(v * 3, v * 3 + 3).map(p => Math.round(p * 16384) & 0xffff);
      const [nx, ny] = normals.slice(v * 3, v * 3 + 2).map(n => Math.round(n * 127) & 0xff);
      words.push((x | y << 16) >>> 0, (z | nx << 16 | ny << 24) >>> 0);
    }
    for (let k = 0; k < indices.length; k += 2) {
      words.push((indices[k] | (indices[k + 1] ?? 0) << 16) >>> 0);
    }
    sizes.push(indices.length / 3);
  }
}
fs.write_bytes(OUTPUT, new Uint8Array(new Uint32Array(words).buffer));
return {sizes, bytes: words.length * 4};
