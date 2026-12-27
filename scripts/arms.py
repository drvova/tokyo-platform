"""The arms of the avatar alone, for phones: public/AvatarSample_L.vrm to public/arms.vrm. Run from the project root."""
import io
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

SOURCE = Path('public/AvatarSample_L.vrm')
OUTPUT = Path('public/arms.vrm')
PICTURE_SIZE = 1024
TYPES = {5121: 'u1', 5123: 'u2', 5125: 'u4', 5126: 'f4'}
WIDTHS = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}

data = SOURCE.read_bytes()
length = struct.unpack_from('<I', data, 12)[0]
gltf = json.loads(data[20:20 + length])
binary = data[28 + length:]


def view_bytes(index):
    view = gltf['bufferViews'][index]
    start = view.get('byteOffset', 0)
    return binary[start:start + view['byteLength']]


def read(index):
    accessor = gltf['accessors'][index]
    view = gltf['bufferViews'][accessor['bufferView']]
    kind, width = np.dtype('<' + TYPES[accessor['componentType']]), WIDTHS[accessor['type']]
    start = view.get('byteOffset', 0) + accessor.get('byteOffset', 0)
    stride = view.get('byteStride', kind.itemsize * width)
    rows = np.lib.stride_tricks.as_strided(
        np.frombuffer(binary, 'u1', offset=start), (accessor['count'], kind.itemsize * width), (stride, 1))
    return np.ascontiguousarray(rows).view(kind).reshape(accessor['count'], width)


chunks, views, accessors = [], [], []


def add_view(content):
    views.append({'buffer': 0, 'byteOffset': sum(map(len, chunks)), 'byteLength': len(content)})
    chunks.append(content + bytes(-len(content) % 4))
    return len(views) - 1


def write(array, like, **extra):
    accessor = gltf['accessors'][like]
    kept = {key: accessor[key] for key in ('componentType', 'type', 'normalized') if key in accessor}
    kind = '<' + TYPES[accessor['componentType']]
    accessors.append({'bufferView': add_view(array.astype(kind).tobytes()), 'count': len(array), **kept, **extra})
    return len(accessors) - 1


def below(node):
    return {node}.union(*map(below, gltf['nodes'][node].get('children', [])))


vrm = gltf['extensions']['VRMC_vrm']
bones = vrm['humanoid']['humanBones']
arm_nodes = below(bones['leftUpperArm']['node']) | below(bones['rightUpperArm']['node'])

# The avatar is scaled by its lowest and its highest vertex, so these stay without a triangle.
# It stands in its rest pose, where vertices are in the space of the avatar already.
heights = np.concatenate([read(mesh['primitives'][0]['attributes']['POSITION'])[:, 1] for mesh in gltf['meshes']])
low, high = heights.min(), heights.max()

body = next(i for i, mesh in enumerate(gltf['meshes']) if mesh['name'].startswith('Body'))
node = next(n for n in gltf['nodes'] if n.get('mesh') == body)
skin = gltf['skins'][node['skin']]
in_arm = np.array([joint in arm_nodes for joint in skin['joints']])
source = gltf['meshes'][body]['primitives'][0]['attributes']
vertices = {name: read(index) for name, index in source.items()}
is_arm = ((vertices['WEIGHTS_0'] <= .001) | in_arm[vertices['JOINTS_0']]).all(axis=1)

triangles = []
for primitive in gltf['meshes'][body]['primitives']:
    assert primitive['attributes'] == source
    corners = read(primitive['indices']).reshape(-1, 3)
    corners = corners[is_arm[corners].all(axis=1)]
    if len(corners):
        triangles.append((primitive, corners))
used = np.unique(np.concatenate([corners.ravel() for _, corners in triangles]))
renumbered = np.zeros(len(is_arm), int)
renumbered[used] = np.arange(len(used))

attributes = {}
for name, values in vertices.items():
    if name not in ('POSITION', 'NORMAL', 'TEXCOORD_0', 'JOINTS_0', 'WEIGHTS_0'):
        continue
    ends = np.repeat(values[:1], 2, axis=0)
    if name == 'POSITION':
        ends[:] = [[0, low, 0], [0, high, 0]]
    if name == 'JOINTS_0':
        ends[:] = skin['joints'].index(bones['hips']['node'])
    if name == 'WEIGHTS_0':
        ends[:] = [1, 0, 0, 0]
    values = np.concatenate([values[used], ends])
    extent = {'min': values.min(0).tolist(), 'max': values.max(0).tolist()} if name == 'POSITION' else {}
    attributes[name] = write(values, source[name], **extent)

materials, primitives = [], []
for primitive, corners in triangles:
    primitives.append({
        'attributes': attributes, 'material': len(materials),
        'indices': write(renumbered[corners].reshape(-1, 1), primitive['indices']),
    })
    materials.append(gltf['materials'][primitive['material']])

# Only the pictures that these materials name.
pictures = {}


def renumber(value):
    if isinstance(value, list):
        return [renumber(item) for item in value]
    if not isinstance(value, dict):
        return value
    if 'index' in value and 'texCoord' in value:
        return {**{k: renumber(v) for k, v in value.items()}, 'index': pictures.setdefault(value['index'], len(pictures))}
    return {key: renumber(item) for key, item in value.items()}


materials = renumber(materials)
images, textures, samplers = [], [], []
for index in pictures:
    texture = gltf['textures'][index]
    image = Image.open(io.BytesIO(view_bytes(gltf['images'][texture['source']]['bufferView'])))
    if max(image.size) > PICTURE_SIZE:
        # What no triangle shows is left plain, which compresses to nothing.
        image = image.convert('RGBA').resize((PICTURE_SIZE, PICTURE_SIZE), Image.LANCZOS)
        shown = Image.new('1', image.size)
        draw = ImageDraw.Draw(shown)
        for _, corners in triangles:
            for corner in vertices['TEXCOORD_0'][corners] % 1 * PICTURE_SIZE:
                points = [tuple(p) for p in corner.tolist()]
                draw.polygon(points, fill=1, outline=1)
                draw.line(points + points[:1], fill=1, width=8)
        image = Image.composite(image, Image.new('RGBA', image.size, (128, 128, 255, 255)), shown)
        if image.getextrema()[3] == (255, 255):
            image = image.convert('RGB')
    content = io.BytesIO()
    image.save(content, 'PNG', optimize=True)
    images.append({'bufferView': add_view(content.getvalue()), 'mimeType': 'image/png'})
    samplers.append(gltf['samplers'][texture['sampler']])
    textures.append({'sampler': len(samplers) - 1, 'source': len(images) - 1})

nodes = [{key: value for key, value in n.items() if key not in ('mesh', 'skin')} for n in gltf['nodes']]
nodes[gltf['nodes'].index(node)] |= {'mesh': 0, 'skin': 0}
binds = write(read(skin['inverseBindMatrices']), skin['inverseBindMatrices'])
meta = {key: value for key, value in vrm['meta'].items() if key != 'thumbnailImage'}
content = b''.join(chunks)
result = {
    'asset': gltf['asset'], 'scene': 0, 'scenes': gltf['scenes'], 'nodes': nodes,
    'buffers': [{'byteLength': len(content)}], 'bufferViews': views, 'accessors': accessors,
    'meshes': [{'name': 'Arms', 'primitives': primitives}], 'skins': [{**skin, 'inverseBindMatrices': binds}],
    'materials': materials, 'textures': textures, 'images': images, 'samplers': samplers,
    'extensionsUsed': [name for name in gltf['extensionsUsed'] if name != 'VRMC_springBone'],
    'extensions': {'VRMC_vrm': {'specVersion': vrm['specVersion'], 'meta': meta, 'humanoid': vrm['humanoid']}},
}
text = json.dumps(result, separators=(',', ':'), ensure_ascii=False).encode()
text += b' ' * (-len(text) % 4)
OUTPUT.write_bytes(
    struct.pack('<4sII', b'glTF', 2, 28 + len(text) + len(content))
    + struct.pack('<I4s', len(text), b'JSON') + text
    + struct.pack('<I4s', len(content), b'BIN\0') + content)
print(f'{len(used)} vertices, {sum(len(c) for _, c in triangles)} triangles, {OUTPUT.stat().st_size / 1e6:.2f} MB')
