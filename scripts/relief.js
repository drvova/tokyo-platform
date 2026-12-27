// Sculpts the depth of the paving, of glazed tiles and of everything mineral, and saves its height as seen from
// straight above. Run with Baku from the project root:
//   ba script --root "$PWD" --timeout_ms 1200000 scripts/relief.js
// scripts/textures.py packs what it saves in texture-sources/relief.

const OUTPUT = 'texture-sources/relief';
const SPAN = 1.4; // Meters until a surface repeats, as SCAN_SPAN in render/scans.wgsl.
const LOWEST = -.010, HIGHEST = .002; // Meters that are black and white.
const TILE = [.32, .45]; // Meters, with half of the joints around it.
const TILES = 4; // Along each side of their picture.
// The bed of the track. As in model/track.odin.
const BED_SPAN = 2, BED_LOWEST = -.05, BED_HIGHEST = .02;

let seed;
const random = () => (seed = seed * 16807 % 2147483647) / 2147483647;
const between = (low, high) => low + (high - low) * random();

const scene = () => C.scene;

async function clear(width, height, resolution) {
  await ba.session.reset({});
  for (const o of [...D.objects]) {
    D.objects.remove(o);
  }
  const s = scene();
  s.render.engine = 'CYCLES';
  s.cycles.device = 'CPU';
  s.cycles.use_denoising = false;
  s.render.resolution_x = resolution;
  s.render.resolution_y = resolution;
  s.render.resolution_percentage = 100;
  // The camera sees a square, whatever the pixels stand for.
  s.render.pixel_aspect_x = width >= height ? width / height : 1;
  s.render.pixel_aspect_y = height > width ? height / width : 1;
  s.render.dither_intensity = 0;
  s.view_settings.view_transform = 'Raw';
  s.render.image_settings.file_format = 'PNG';
  s.render.image_settings.color_mode = 'BW';
  const lens = D.cameras.new('Above');
  lens.type = 'ORTHO';
  lens.ortho_scale = Math.max(width, height);
  const camera = D.objects.new('Above', lens);
  camera.location = [0, 0, 1];
  s.collection.objects.link(camera);
  s.camera = camera;
}

// A material that glows with what `build` returns for a graph of nodes.
function glowing(name, build) {
  const material = D.materials.new(name);
  material.use_nodes = true;
  const tree = material.node_tree;
  tree.nodes.clear();
  const g = {
    node(type, settings = {}, inputs = {}) {
      const node = tree.nodes.new('ShaderNode' + type);
      Object.assign(node, settings);
      for (const [key, value] of Object.entries(inputs)) {
        g.feed(node.inputs.get(key), value);
      }
      return node;
    },
    feed(socket, value) {
      if (typeof value === 'number' || Array.isArray(value)) {
        socket.default_value = value;
      } else {
        tree.links.new(value, socket);
      }
    },
    math(operation, ...values) {
      const node = tree.nodes.new('ShaderNodeMath');
      node.operation = operation;
      values.forEach((value, i) => g.feed(node.inputs[i], value));
      return node.outputs[0];
    },
    add: (...values) => values.reduce((a, b) => g.math('ADD', a, b)),
    times: (a, b) => g.math('MULTIPLY', a, b),
    // From 0 to 1 while `x` goes from `low` to `high`, which may be the lower one.
    step(x, low, high) {
      const node = g.node('MapRange', {interpolation_type: 'SMOOTHSTEP'}, {'Value': x});
      if (low < high) {
        g.feed(node.inputs.get('From Min'), low);
        g.feed(node.inputs.get('From Max'), high);
        return node.outputs.get('Result');
      }
      g.feed(node.inputs.get('From Min'), high);
      g.feed(node.inputs.get('From Max'), low);
      return g.math('SUBTRACT', 1, node.outputs.get('Result'));
    },
  };
  const at = g.node('SeparateXYZ', {}, {'Vector': g.node('NewGeometry').outputs.get('Position')});
  [g.x, g.y, g.z] = ['X', 'Y', 'Z'].map(axis => at.outputs.get(axis));
  // Where to look noise up so that it repeats after SPAN: on a torus in four dimensions.
  const angles = [g.x, g.y].map(x => g.times(x, 2 * Math.PI / SPAN));
  const [a, b, c, d] = angles.flatMap(x => [g.math('COSINE', x), g.math('SINE', x)]);
  // `cells` along x and y, about one of which is a wave of the noise.
  g.around = ([x, y]) => ({
    'Vector': g.node('CombineXYZ', {}, {
      'X': g.times(a, x / 2 / Math.PI), 'Y': g.times(b, x / 2 / Math.PI), 'Z': g.times(c, y / 2 / Math.PI),
    }).outputs[0],
    'W': g.times(d, y / 2 / Math.PI),
    'Scale': 1,
  });
  g.noise = (cells, detail) =>
    g.node('TexNoise', {noise_dimensions: '4D'}, {...g.around(cells), 'Detail': detail, 'Roughness': .6}).outputs[0];
  g.cells = (cells, feature) => {
    const node = g.node('TexVoronoi', {voronoi_dimensions: '4D', feature}, g.around(cells));
    const color = feature === 'F1' && g.node('SeparateColor', {}, {'Color': node.outputs.get('Color')}).outputs[0];
    return {distance: node.outputs.get('Distance'), color};
  };
  const glow = g.node('Emission', {}, {'Color': build(g)});
  tree.links.new(glow.outputs[0], g.node('OutputMaterial').inputs.get('Surface'));
  return material;
}

// `extra` returns how many meters finer than the mesh a surface is higher.
const height_of = (name, extra, lowest = LOWEST, highest = HIGHEST) => glowing(name, g =>
  g.times(g.math('SUBTRACT', extra ? g.add(g.z, extra(g)) : g.z, lowest), 1 / (highest - lowest)));

// Which way a surface faces, with what `extra` adds as above.
const normal_of = extra => glowing('Normal', g => {
  const normal = extra ? g.node('Bump', {}, {'Distance': 1, 'Height': extra(g)}) : g.node('NewGeometry');
  const half = g.node('VectorMath', {operation: 'SCALE'}, {'Vector': normal.outputs.get('Normal'), 'Scale': .5});
  const sum = g.node('VectorMath', {operation: 'ADD'});
  g.feed(sum.inputs[0], half.outputs[0]);
  sum.inputs[1].default_value = [.5, .5, .5];
  return sum.outputs[0];
});

function wear(material) {
  for (const o of D.objects) {
    if (o.type === 'MESH') {
      o.data.materials.clear();
      o.data.materials.append(material);
    }
  }
}

async function save(name, samples) {
  scene().cycles.samples = samples;
  await ba.render.frame({path: `${params.root}/${OUTPUT}/${name}.png`, attach: 'none'});
}

function link(name, mesh, at, turn, scale) {
  const o = D.objects.new(name, mesh);
  o.location = at;
  o.rotation_euler = turn;
  o.scale = scale;
  scene().collection.objects.link(o);
  return o;
}

function mesh_of(build) {
  build();
  const o = C.object, mesh = o.data;
  D.objects.remove(o);
  return mesh;
}

function rough(o, size, strength) {
  const texture = D.textures.new('Rough', 'CLOUDS');
  texture.noise_scale = size;
  const m = o.modifiers.new('Rough', 'DISPLACE');
  m.texture = texture;
  m.texture_coords = 'GLOBAL';
  m.strength = strength;
}

// Lays bevelled tiles, `half` as wide, with pieces broken from their edges. What follows is made once
// for all of them.
function tiler() {
  const cube = mesh_of(() => bpy.ops.mesh.primitive_cube_add({size: 1}));
  const ball = mesh_of(() => bpy.ops.mesh.primitive_ico_sphere_add({subdivisions: 4, radius: 1}));
  const sheet = mesh_of(() => bpy.ops.mesh.primitive_grid_add({x_subdivisions: 90, y_subdivisions: 4, size: 1}));
  return ({x, y, half, thickness, level, lean, round, chips, chip, is_cracked}) => {
    const block = cube.copy();
    for (const v of block.vertices) {
      const [u, w, h] = v.co.toArray();
      v.co = [u * half[0] * 2, w * half[1] * 2, h * thickness];
    }
    const tile = link('Tile', block, [x, y, -thickness / 2 + level], [...lean, 0], [1, 1, 1]);
    const bevel = tile.modifiers.new('Bevel', 'BEVEL');
    bevel.width = round;
    bevel.segments = 4;
    const broken = D.collections.new('Broken');
    const cut = (o) => {
      scene().collection.objects.unlink(o);
      broken.objects.link(o);
    };
    const count = chips();
    for (let k = 0; k < count; k++) {
      const at_corner = random() < .3;
      const side = random() < .5 ? 0 : 1, end = random() < .5 ? -1 : 1;
      const from = [between(-.95, .95) * half[0], between(-.95, .95) * half[1]];
      from[side] = end * half[side];
      if (at_corner) {
        from[1 - side] = (random() < .5 ? -1 : 1) * half[1 - side];
      }
      const size = (.006 + .022 * random() ** 2.4 + (at_corner ? .006 : 0)) * chip;
      const o = link('Chip', ball, [x + from[0], y + from[1], size * .22],
        [between(0, 3), between(0, 3), between(0, 3)], [size * between(.7, 1.5), size, size * between(.45, .7)]);
      rough(o, size * .45, size * 1.1);
      cut(o);
    }
    if (is_cracked) {
      const crack = link('Crack', sheet, [x + between(-.05, .05), y + between(-.1, .1), 0],
        [Math.PI / 2, 0, between(.2, 1.2)], [.7, .012, 1]);
      rough(crack, .05, .035);
      const solid = crack.modifiers.new('Solid', 'SOLIDIFY');
      solid.thickness = .0016;
      solid.offset = 0;
      cut(crack);
    }
    const boolean = tile.modifiers.new('Broken', 'BOOLEAN');
    boolean.operation = 'DIFFERENCE';
    boolean.operand_type = 'COLLECTION';
    boolean.collection = broken;
    boolean.solver = 'EXACT';
    return tile;
  };
}

// The platform, off level by less than a millimeter. Feet and trolleys have broken pieces from its
// tiles, and a few have cracked.
async function tiles() {
  seed = 41;
  const [width, depth] = TILE.map(x => x * TILES);
  await clear(width, depth, 2048);
  const joint = .0045;
  const lay = tiler();
  link('Joints', mesh_of(() => bpy.ops.mesh.primitive_plane_add({size: 3})), [0, 0, -.0062], [0, 0, 0], [1, 1, 1]);
  for (let i = 0; i < TILES * TILES; i++) {
    lay({
      x: (i % TILES + .5) * TILE[0] - width / 2, y: (Math.floor(i / TILES) + .5) * TILE[1] - depth / 2,
      half: TILE.map(size => size / 2 - joint), thickness: .03,
      level: between(-.0007, .0007), lean: [between(-.004, .004), between(-.005, .005)], round: between(.0018, .0032),
      chips: () => 2 + Math.floor(random() ** 2 * 7), chip: 1, is_cracked: i % 5 === 2,
    });
  }
  wear(height_of('Height', g => {
    const at = {'Vector': g.node('NewGeometry').outputs.get('Position')};
    const grain = g.math('SUBTRACT', g.node('TexNoise', {}, {...at, 'Scale': 420, 'Detail': 4, 'Roughness': .7}).outputs[0], .5);
    const pits = g.step(g.node('TexVoronoi', {}, {...at, 'Scale': 95}).outputs.get('Distance'), .2, .08);
    const is_pitted = g.step(g.node('TexNoise', {}, {...at, 'Scale': 9}).outputs[0], .5, .66);
    // What broke is coarser than what was polished.
    const deep = g.step(g.z, -.0012, -.0035);
    return g.add(g.times(grain, g.add(.0005, g.times(deep, .0022))), g.times(g.times(pits, is_pitted), -.0011));
  }));
  await save('tiles', 12);
  wear(glowing('Openness', g => g.node('AmbientOcclusion', {samples: 8}, {'Distance': .022}).outputs.get('Color')));
  await save('tiles-open', 24);
}

// Glazed tiles on the walls of the concourse, as large as in model/concourse.odin. Hands have laid
// them, so that each shines another way, and trolleys have broken a few down to the clay.
async function wall_tiles() {
  const WIDTH = 2.1, HEIGHT = 2.84, COLUMNS = 6, ROWS = 16;
  const GLAZE = [.827, .812, .757], BAND = [.68, .33, .13], CLAY = [.66, .53, .42], GROUT = [.47, .45, .41];
  seed = 77;
  await clear(WIDTH, HEIGHT, 1024);
  const lay = tiler(), clay = mesh_of(() => bpy.ops.mesh.primitive_cube_add({size: 1}));
  const grout = link('Joints', mesh_of(() => bpy.ops.mesh.primitive_plane_add({size: 4})), [0, 0, -.0085], [0, 0, 0], [1, 1, 1]);
  grout.color = [0, 0, 0, 0];
  for (let row = 0; row < ROWS; row++) {
    for (let column = 0; column < COLUMNS; column++) {
      const is_low = row > ROWS - 6;
      const tile = lay({
        x: ((column + .5) / COLUMNS - .5) * WIDTH, y: (.5 - (row + .5) / ROWS) * HEIGHT,
        half: [WIDTH / COLUMNS / 2 - .003, HEIGHT / ROWS / 2 - .003], thickness: .02,
        level: between(-.0009, .0009), lean: [between(-.007, .007), between(-.004, .004)], round: between(.003, .0045),
        chips: () => random() < (is_low ? .3 : .07) ? 1 + Math.floor(random() * 3) : 0, chip: 1.5, is_cracked: random() < .012,
      });
      // Which glaze, how light it is and how much it shines.
      const color = [row === 6 || row === 7 ? 1 : .5, random(), random(), 1];
      tile.color = color;
      // Nothing breaks deeper than into its clay.
      const [x, y] = tile.location.toArray();
      link('Clay', clay, [x, y, -.0278], [0, 0, 0], [WIDTH / COLUMNS - .006, HEIGHT / ROWS - .006, .04]).color = color;
    }
  }
  const parts = g => {
    const split = g.node('SeparateColor', {}, {'Color': g.node('ObjectInfo').outputs.get('Color')});
    const [glaze, light, shine] = [0, 1, 2].map(i => split.outputs[i]);
    const at = {'Vector': g.node('NewGeometry').outputs.get('Position')};
    const noise = (scale, detail) => g.node('TexNoise', {}, {...at, 'Scale': scale, 'Detail': detail, 'Roughness': .6}).outputs[0];
    const is_tile = g.step(glaze, .25, .3);
    return {is_tile, is_band: g.step(glaze, .7, .8), light, shine, noise, is_clay: g.times(is_tile, g.step(g.z, -.0052, -.0062))};
  };
  const uneven = g => {
    const {is_clay, is_tile, noise} = parts(g);
    const waves = g.math('SUBTRACT', noise(9, 1), .5), grain = g.math('SUBTRACT', noise(260, 3), .5);
    const dull = g.math('MAXIMUM', is_clay, g.math('SUBTRACT', 1, is_tile));
    return g.add(g.times(waves, .0011), g.times(g.times(grain, dull), .0022));
  };
  wear(height_of('Height', uneven));
  await save('wall-tiles-height', 12);
  wear(glowing('Roughness', g => {
    const {is_clay, is_tile, shine, noise} = parts(g);
    const glazed = g.add(.2, g.times(shine, .14), g.times(noise(6, 4), .16));
    const is_dull = g.math('MAXIMUM', is_clay, g.math('SUBTRACT', 1, is_tile));
    return g.add(g.times(glazed, g.math('SUBTRACT', 1, is_dull)), g.times(is_dull, .92));
  }));
  await save('wall-tiles-rough', 8);
  scene().render.image_settings.color_mode = 'RGB';
  wear(normal_of(uneven));
  await save('wall-tiles-normal', 12);
  wear(glowing('Color', g => {
    const {is_tile, is_band, is_clay, light, noise} = parts(g);
    const mix = (share, from, to) => {
      const sum = g.node('VectorMath', {operation: 'ADD'});
      [[g.math('SUBTRACT', 1, share), from], [share, to]].forEach(([scale, color], i) => {
        const part = g.node('VectorMath', {operation: 'SCALE'}, {'Scale': scale});
        g.feed(part.inputs[0], color);
        g.feed(sum.inputs[i], part.outputs[0]);
      });
      return sum.outputs[0];
    };
    const color = mix(is_clay, mix(is_tile, GROUT, mix(is_band, GLAZE, BAND)), CLAY);
    const open = g.node('AmbientOcclusion', {samples: 8}, {'Distance': .02}).outputs.get('AO');
    const dirt = g.math('SUBTRACT', noise(5, 5), .5);
    return g.node('VectorMath', {operation: 'SCALE'}, {'Vector': color,
      'Scale': g.times(g.add(.96, g.times(light, .07), g.times(dirt, .14)), g.add(.55, g.times(open, .45)))}).outputs[0];
  }));
  await save('wall-tiles', 16);
}

// A plane that is larger than the picture, so that the edges of that are like all else.
function ground(z, span = SPAN) {
  link('Ground', mesh_of(() => bpy.ops.mesh.primitive_plane_add({size: span * 1.5})), [0, 0, z], [0, 0, 0], [1, 1, 1]);
}

// `count` of `meshes` strewn so that what leaves one side comes in at the other.
function strew(meshes, count, place, span = SPAN) {
  for (let i = 0; i < count; i++) {
    const x = between(-.5, .5) * span, y = between(-.5, .5) * span;
    const {z, turn, scale} = place(i / count);
    const mesh = meshes[i % meshes.length], reach = Math.max(...scale);
    for (const u of [-span, 0, span]) {
      for (const v of [-span, 0, span]) {
        if (Math.abs(x + u) < span / 2 + reach && Math.abs(y + v) < span / 2 + reach) {
          // Copies of one share a number, by which it can be colored.
          const number = i * .618034 % 1;
          link('Strewn', mesh, [x + u, y + v, z], turn, scale).color = [number, number, number, 1];
        }
      }
    }
  }
}

// Stone from a crusher: balls that planes have cut flat, heaped until they hide what is below.
async function ballast() {
  seed = 11;
  await clear(BED_SPAN, BED_SPAN, 1024);
  ground(BED_LOWEST, BED_SPAN);
  const stones = Array.from({length: 14}, () => mesh_of(() => {
    bpy.ops.mesh.primitive_ico_sphere_add({subdivisions: 4, radius: 1});
    const cuts = Array.from({length: 13}, () => {
      const height = between(-1, 1), turn = between(0, 2 * Math.PI), flat = Math.sqrt(1 - height * height);
      return [flat * Math.cos(turn), flat * Math.sin(turn), height, between(.52, .82)];
    });
    for (const v of C.object.data.vertices) {
      const p = v.co.toArray();
      for (const [x, y, z, far] of cuts) {
        const over = p[0] * x + p[1] * y + p[2] * z - far;
        if (over > 0) {
          p[0] -= over * x;
          p[1] -= over * y;
          p[2] -= over * z;
        }
      }
      v.co = p;
    }
  }));
  strew(stones, 9000, share => {
    const size = .021 + .02 * random();
    return {z: -.05 + share * .032 + between(-.004, .004), turn: [between(0, 6.3), between(0, 6.3), between(0, 6.3)],
      scale: [size * between(.9, 1.35), size, size * between(.65, .95)]};
  }, BED_SPAN);
  const grain = g => g.math('SUBTRACT', g.node('TexNoise', {},
    {'Vector': g.node('TexCoord').outputs.get('Object'), 'Scale': 7, 'Detail': 6, 'Roughness': .7}).outputs[0], .5);
  wear(height_of('Height', undefined, BED_LOWEST, BED_HIGHEST));
  await save('ballast-height', 24);
  const image = scene().render.image_settings;
  image.color_mode = 'RGB';
  wear(normal_of());
  await save('ballast-normal', 24);
  // Gray stone, some of it brown or pale, dusted by the brakes, and dark between.
  scene().view_settings.view_transform = 'Standard';
  wear(glowing('Color', g => {
    const ramp = g.node('ValToRGB', {}, {'Fac': g.node('ObjectInfo').outputs.get('Color')});
    ramp.color_ramp.interpolation = 'CONSTANT';
    const [first, last] = ramp.color_ramp.elements;
    first.color = [.074, .075, .074, 1];
    last.position = .9;
    last.color = [.17, .162, .146, 1];
    for (const [at, color] of [[.25, [.103, .101, .096, 1]], [.5, [.09, .079, .066, 1]], [.7, [.063, .066, .069, 1]]]) {
      ramp.color_ramp.elements.new(at).color = color;
    }
    const open = g.node('AmbientOcclusion', {samples: 8}, {'Distance': .05}).outputs.get('AO');
    const shade = g.times(g.add(1, g.times(grain(g), 1.3)), g.add(.22, g.times(open, .95)));
    return g.node('VectorMath', {operation: 'SCALE'}, {'Vector': ramp.outputs.get('Color'), 'Scale': shade}).outputs[0];
  }));
  await save('ballast', 32);
}

const surfaces = {
  // Concrete cast between boards, with their grain, a step from each to the next, and holes of air.
  boards() {
    ground(0);
    return g => {
      const across = g.times(g.math('ADD', g.x, SPAN), 10 / SPAN);
      const board = g.math('MODULO', g.math('FLOOR', across), 10);
      const step = g.node('TexWhiteNoise', {noise_dimensions: '1D'}, {'W': board}).outputs.get('Value');
      const to_edge = g.math('PINGPONG', across, .5);
      const seam = g.step(to_edge, .05, .015);
      const grain = g.math('SUBTRACT', g.noise([90, 5], 3), .5);
      const holes = g.cells([26, 26], 'F1');
      const hole = g.times(g.step(holes.distance, .24, .12), g.step(holes.color, .62, .7));
      return g.add(-.003, g.times(step, .0032), g.times(seam, .0018), g.times(grain, .0036), g.times(hole, -.0065));
    };
  },
  // Gravel washed out of concrete.
  gravel() {
    seed = 7;
    ground(-.008);
    const stones = [0, 1, 2, 3, 4].map(() => mesh_of(() => {
      bpy.ops.mesh.primitive_ico_sphere_add({subdivisions: 3, radius: 1});
      for (const v of C.object.data.vertices) {
        const [x, y, z] = v.co.toArray();
        const k = 1 + .16 * Math.sin(x * 2.3 + seed % 7) + .12 * Math.sin(y * 3.1 + seed % 5) + .1 * Math.cos(z * 2.7 + x);
        v.co = [x * k, y * k, z * k];
      }
      C.object.data.shade_smooth();
      random();
    }));
    strew(stones, 2600, () => {
      const size = .008 + .015 * random() ** 1.7;
      const flat = between(.45, .7);
      return {z: between(-.003, .0005) - size * flat, turn: [between(-.3, .3), between(-.3, .3), between(0, 6.3)],
        scale: [size, size * between(.65, 1), size * flat]};
    });
    return g => g.times(g.math('SUBTRACT', g.noise([150, 150], 2), .5), .0016);
  },
  // Plaster that has cracked, and come off here and there.
  plaster() {
    ground(0);
    return g => {
      const bend = g.math('SUBTRACT', g.noise([14, 14], 3), .5);
      const crack = g.step(g.add(g.cells([6, 6], 'DISTANCE_TO_EDGE').distance, g.times(bend, .12)), .035, .008);
      const off = g.step(g.noise([5, 5], 6), .585, .6);
      const grain = g.math('SUBTRACT', g.noise([110, 110], 3), .5);
      const wave = g.math('SUBTRACT', g.noise([4, 4], 1), .5);
      return g.add(g.times(wave, .003), g.times(crack, -.004), g.times(off, -.0062),
        g.times(grain, g.add(.001, g.times(off, .0055))));
    };
  },
  // Plaster laid on in strokes of a trowel, one over the other.
  trowel() {
    seed = 23;
    ground(-.006);
    const stroke = mesh_of(() => {
      bpy.ops.mesh.primitive_uv_sphere_add({segments: 48, ring_count: 24, radius: 1});
      C.object.data.shade_smooth();
    });
    strew([stroke], 620, share => ({z: -.0065 + share * .0035, turn: [between(-.018, .018), between(-.03, .03), between(-.9, .9)],
      scale: [between(.09, .17), between(.03, .06), between(.003, .0045)]}));
    return g => g.times(g.math('SUBTRACT', g.noise([70, 18], 4), .5), .0012);
  },
  // Stone dressed with a pick.
  dressed() {
    ground(0);
    return g => {
      const blows = g.cells([30, 19], 'SMOOTH_F1').distance;
      const wave = g.math('SUBTRACT', g.noise([5, 5], 2), .5);
      const grain = g.math('SUBTRACT', g.noise([95, 95], 4), .5);
      return g.add(-.0075, g.times(blows, .011), g.times(wave, .005), g.times(grain, .0026));
    };
  },
  // Paint in plates that curl up at their edges, some of which are gone.
  flakes() {
    ground(0);
    return g => {
      const edge = g.cells([15, 15], 'DISTANCE_TO_EDGE').distance;
      const plate = g.cells([15, 15], 'F1').color;
      const held = g.times(g.step(plate, .3, .34), g.step(edge, .02, .045));
      const curl = g.times(g.step(edge, .26, .04), g.add(.001, g.times(plate, .004)));
      const grain = g.math('SUBTRACT', g.noise([90, 90], 4), .5);
      return g.add(-.0065, g.times(held, g.add(.0028, curl)), g.times(grain, g.add(.0026, g.times(held, -.002))));
    };
  },
  // Rust that has lifted the paint in blisters, some of which burst.
  blisters() {
    ground(0);
    return g => {
      const bend = g.math('SUBTRACT', g.noise([20, 20], 2), .5);
      const small = g.cells([34, 34], 'F1'), large = g.cells([13, 13], 'F1');
      const where = g.step(g.noise([5, 5], 3), .42, .6);
      const dome = (cell, size) => g.step(g.add(cell.distance, g.times(bend, .25)), size, .1);
      const burst = g.times(g.step(large.color, .5, .52), dome(large, .34));
      const grain = g.math('SUBTRACT', g.noise([110, 110], 4), .5);
      return g.add(-.0035, g.times(g.times(dome(small, .55), where), .0022), g.times(dome(large, .5), .0035),
        g.times(burst, -.0085), g.times(grain, g.add(.0009, g.times(burst, .004))));
    };
  },
  // Bare metal that rust has eaten into, pit by pit.
  pits() {
    ground(0);
    return g => {
      const where = g.step(g.noise([6, 6], 5), .4, .62);
      const pit = (cells, size) => g.step(g.cells([cells, cells], 'F1').distance, size, .12);
      const grain = g.math('SUBTRACT', g.noise([100, 100], 5), .5);
      const layer = g.step(g.noise([7, 7], 6), .5, .53);
      return g.add(-.0008, g.times(g.times(pit(30, .5), where), -.0035), g.times(pit(58, .42), -.0014),
        g.times(layer, -.0018), g.times(grain, .002));
    };
  },
};

const whole = {tiles, ballast, wall_tiles};
const wanted = params.only ?? [...Object.keys(whole), ...Object.keys(surfaces)];
for (const name of wanted) {
  if (whole[name]) {
    await whole[name]();
    continue;
  }
  await clear(SPAN, SPAN, 384);
  wear(height_of('Height', surfaces[name]()));
  await save(name, 48);
}
return wanted;
