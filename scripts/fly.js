// ba --session station-fly script --root "$PWD" scripts/fly.js
// Local coordinates in metres from the waist, +Z towards the fixture.
const data = [];
function surface(part, rows, columns, point, round = false) {
  const vertices = [], faces = [];
  for (let j = 0; j <= rows; j++) {
    const stride = round ? columns : columns + 1;
    for (let i = 0; i < stride; i++) {
      const k = vertices.length;
      vertices.push(point(i / columns, j / rows));
      if (j && (i || round)) {
        const previous = i ? k - 1 : k + stride - 1;
        faces.push([previous - stride, k - stride, k, previous]);
      }
    }
  }
  const mesh = D.meshes.new('Fly');
  mesh.from_pydata(vertices, [], faces);
  mesh.update();
  mesh.calc_loop_triangles();
  const normals = round && [...mesh.vertices].map(v => v.normal.toArray());
  for (const triangle of mesh.loop_triangles) {
    const normal = mesh.polygons[triangle.polygon_index].normal.toArray();
    for (const index of triangle.vertices) data.push(...vertices[index], part, ...(round ? normals[index] : normal), 0);
  }
  D.meshes.remove(mesh);
}

for (const side of [-1, 1]) {
  surface(side, 18, 12, (u, t) => {
    const fold = .005 * Math.sin(18 * t + 9 * u) * u * Math.min(1, 12*t);
    return [side * .225 * u, -.32 * t, .145 - .09 * u ** 2 + fold + .16 * Math.min(t, 1-t)];
  });
}
// The top of the waistband returns towards the torso.
for (const side of [-1, 1]) {
  surface(7 * side, 3, 12, (u, t) => [side * .225 * u, 0, .145 - .09 * u ** 2 - .31*t]);
}
surface(6, 1, 1, (u, t) => [.09 * (u - .5), -.003, .145 - .31*t]);

// Recessed lining behind the two moving panels.
surface(6, 1, 1, (u, t) => [.12 * (u - .5), -.2 * t, .137 + .078 * t]);
// Closed rings share normals across the seam. The last section anchors the stream.
const profile = [
  [0, 22], [9, 21], [21, 19], [34, 17.8], [47, 17.1], [59, 16.4],
  [65, 16], [68, 16.2], [70, 17.4], [73, 18], [77, 17.5],
  [82, 15.6], [86, 13], [89, 9.8], [91, 6], [92, 2],
];
const center = z => [0, -.106 - .19*z - 1.4*z*z, .145 + z];
surface(2, profile.length - 1, 28, (u, t) => {
  const [length, radius] = profile[Math.round(t * (profile.length - 1))];
  const [x, y, z] = center(length / 1000);
  const angle = 2 * Math.PI * u;
  const rise = .00091 * radius * Math.sin(angle);
  return [x + .001 * radius * Math.cos(angle), y + rise, z + (.19 + .0028 * length) * rise];
}, true);
const [, y, z] = center(profile[profile.length - 1][0] / 1000);
surface(3, 16, 8, (u, t) => [
  .0025 * Math.cos(2*Math.PI*u), y - .11*t - .34*t*t + .0025*Math.sin(2*Math.PI*u), z + (.51-z)*t,
], true);
fs.write_bytes('render/fly.bin', new Uint8Array(new Float32Array(data).buffer));
