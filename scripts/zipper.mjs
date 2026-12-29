import {writeFile} from 'node:fs/promises';
import {loadSculta} from 'sculta-3d';
import {readMesh} from './sculta-mesh.mjs';

const session = (await loadSculta()).createSession();
const result = session.eval(`
Pull = box(0.016,0.005,0.034) | bevel(vertical,0.002,segs=2) | cut(box(0.008,0.012,0.014), at=(0,0,0.016))
Tooth = box(0.005,0.003,0.003)
`, {strict: true});
if (!result.ok) throw new Error(result.text);
const data = [];
function add(part, id, x, y) {
  const {positions, normals, indices} = readMesh(session.exportBytes('glb', {part}));
  for (const index of indices) {
    const i = index * 3;
    data.push(x + positions[i], y + positions[i+1], positions[i+2], id, ...normals.subarray(i, i+3), 0);
  }
}
add('Pull', 4, 0, -.034);
for (const side of [-1, 1]) {
  for (let i = 0; i < 32; i++) add('Tooth', side * 5, side * .003, -.005 * i);
}
await writeFile('render/zipper.bin', new Uint8Array(new Float32Array(data).buffer));
