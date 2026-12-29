export function readMesh(glb) {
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
