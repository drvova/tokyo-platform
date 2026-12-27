"""Offline desktop KTX2 build. Run from the project root with KTX-Software on PATH."""
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
from subprocess import run
from tempfile import TemporaryDirectory
import sys

sys.path.insert(0, '.cache/texture-tools')
import ispc_texcomp as bc
import numpy as np
from PIL import Image

source = Path('texture-sources')
output = Path('public/textures')

# What alpha holds instead of roughness. The moss has room for the height of the plaster on the walls.
HEIGHTS = {
    'brown_mud_03': source/'surfaces/brown_mud_03_disp_1k.jpg',
    'concrete_moss': source/'surfaces/plastered_stone_wall_disp_2k.jpg',
}

# What scripts/relief.js sculpted for the array of scans, in the order of `Sculpt` in model/scans.odin.
SCULPTS = 'boards', 'gravel', 'trowel', 'dressed', 'plaster', 'flakes', 'blisters', 'pits'

def read_hdr(path):
    """Read a Radiance file with run-length encoded rows as RGBA half floats."""
    header, data = path.read_bytes().split(b'\n\n', 1)
    assert b'FORMAT=32-bit_rle_rgbe' in header
    size, data = data.split(b'\n', 1)
    h, w = map(int, size.split()[1::2])
    rows, at = [], 0
    for _ in range(h):
        assert data[at:at+4] == bytes((2, 2, w >> 8, w & 255))
        at += 4
        row = bytearray()
        while len(row) < w*4:
            count = data[at]
            if count > 128:
                row += data[at+1:at+2]*(count-128)
                at += 2
            else:
                assert count
                row += data[at+1:at+1+count]
                at += 1+count
        assert len(row) == w*4
        rows.append(np.frombuffer(row, 'uint8').reshape(4, w).T)
    rgbe = np.stack(rows)
    rgb = rgbe[:, :, :3]*np.ldexp(1/255, rgbe[:, :, 3:].astype(int)-128)
    rgb = np.minimum(rgb, 65504).astype('float32')
    half = np.ones((h, w, 4), 'float16')
    half[:, :, :3] = rgb
    # Round down, as the published skies were.
    half[:, :, :3] = np.where(half[:, :, :3] > rgb, np.nextafter(half[:, :, :3], np.float16(0)), half[:, :, :3])
    return half

def encode(pixels, fmt):
    h, w, _ = pixels.shape
    # A partial 4x4 block on the last two mip levels needs border replication.
    if min(w, h) < 4:
        pixels = np.pad(pixels, ((0, max(4-h, 0)), (0, max(4-w, 0)), (0, 0)), 'edge')
    h, w, c = pixels.shape
    raw = bc.RGBASurface(pixels.tobytes(), w, h, w*c*pixels.itemsize)
    if fmt == 'BC6H_UFLOAT_BLOCK':
        data = bc.compress_blocks_bc6h(raw, bc.BC6HEncSettings.from_profile('slow'))
    elif fmt == 'BC5_UNORM_BLOCK':
        data = bc.compress_blocks_bc5(raw)
    else:
        profile = 'slow' if pixels[:, :, 3].min() == 255 else 'alpha_slow'
        data = bc.compress_blocks_bc7(raw, bc.BC7EncSettings.from_profile(profile))
    assert len(data) == w*h
    return data

def mip(pixels):
    # Keep alpha (roughness or AO) and tangent-space XY linear.
    color = pixels.shape[2] == 4
    v = pixels.astype('float32') / 255
    if color:
        rgb = v[:, :, :3]
        rgb[:] = np.where(rgb <= .04045, rgb/12.92, ((rgb+.055)/1.055)**2.4)
    v = .25*(v[::2, ::2]+v[1::2, ::2]+v[::2, 1::2]+v[1::2, 1::2])
    if color:
        rgb = v[:, :, :3]
        rgb[:] = np.where(rgb <= .0031308, rgb*12.92, 1.055*rgb**(1/2.4)-.055)
    return np.rint(v*255).astype('uint8')

def pack(job):
    name, path, mask = job
    if name == 'scans':
        return pack_scans(path)
    with TemporaryDirectory(dir='.cache') as folder:
        root = Path(folder)
        if path.suffix == '.hdr':
            fmt = 'BC6H_UFLOAT_BLOCK'
            image = read_hdr(path)
            h, w = image.shape[:2]
            levels = 1  # Both sky shaders sample LOD 0 explicitly.
        else:
            image = np.array(Image.open(path).convert('RGBA'))
            h, w = image.shape[:2]
            levels = w.bit_length()
            if name == 'tiles':
                fmt = 'BC5_UNORM_BLOCK'
                image = np.dstack([image[:, :, 0], np.asarray(Image.open(mask).convert('L'))])
            elif name.endswith('-depth'):
                fmt = 'BC5_UNORM_BLOCK'
                rough = np.asarray(Image.open(mask).convert('RGB'))[:, :, 1] if mask else np.full((h, w), 255, 'uint8')
                image = np.dstack([image[:, :, 0], rough])
            elif name.endswith('-normal'):
                fmt = 'BC5_UNORM_BLOCK'
                image = image[:, :, :2]
            else:
                fmt = 'BC7_SRGB_BLOCK'
                if mask:
                    image[:, :, 3] = np.asarray(Image.open(mask).convert('RGB'))[:, :, 1]
        # The previous image loaders used flipY. Compressed blocks cannot be
        # flipped by WebGL's pixel store, so put row zero at the UV origin.
        image = image[::-1]
        files = []
        for i in range(levels):
            if i:
                image = mip(image)
            f = root / str(i)
            f.write_bytes(encode(image, fmt))
            files.append(f)
        return finish(name, files, root, fmt, w, h, levels)

def pack_scans(path):
    """An array of squares, which hold two of the squares in `path` each, in red and green."""
    LEVELS = 6  # The last whose blocks are whole.
    sculpts = [Image.open(source/'relief'/(name+'.png')) for name in SCULPTS]
    gray = np.concatenate([np.asarray(image.convert('L')) for image in [Image.open(path), *sculpts]])
    side = gray.shape[1]
    pairs = gray.reshape(-1, 2, side, side)[:, :, ::-1].transpose(0, 2, 3, 1)
    with TemporaryDirectory(dir='.cache') as folder:
        root = Path(folder)
        files = []
        for level in range(LEVELS):
            if level:
                pairs = [mip(pair) for pair in pairs]
            for i, pair in enumerate(pairs):
                files.append(root/f'{level}-{i}')
                files[-1].write_bytes(encode(np.ascontiguousarray(pair), 'BC5_UNORM_BLOCK'))
        return finish(path.stem, files, root, 'BC5_UNORM_BLOCK', side, side, LEVELS, len(pairs))

def finish(name, files, root, fmt, w, h, levels, layers=0):
    dest = output/(name+'.ktx2')
    run(['ktx', 'create', '--raw', '--format', fmt, '--width', str(w), '--height', str(h),
         '--levels', str(levels), *(['--layers', str(layers)] if layers else []),
         '--zstd', '14', '--assign-texcoord-origin', 'bottom-left',
         *files, root/'out.ktx2'], check=True)
    run(['ktx', 'validate', root/'out.ktx2'], check=True)
    (root/'out.ktx2').replace(dest)
    return name, fmt, dest.stat().st_size

def inputs():
    yield 'summer', next(source.glob('kloofendal*.hdr')), None
    yield 'sunrise', next(source.glob('qwantani*.hdr')), None
    for path in sorted((source/'surfaces').glob('*_diff_*.jpg')):
        key = path.name.split('_diff_')[0]
        mask = path.with_name(path.name.replace('_diff_', '_rough_'))
        yield key, path, mask if mask.exists() else HEIGHTS.get(key)
        normals = path.with_name(path.name.replace('_diff_', '_nor_gl_'))
        if normals.exists():
            yield key+'-normal', normals, None
    # Height, and roughness where there is a map of it.
    yield 'bark_brown_02-depth', source/'surfaces/bark_brown_02_disp_1k.png', source/'surfaces/bark_brown_02_rough_1k.jpg'
    # Made by scripts/relief.js.
    yield 'ballast', source/'relief/ballast.png', None
    yield 'ballast-normal', source/'relief/ballast-normal.png', None
    yield 'ballast-depth', source/'relief/ballast-height.png', None
    yield 'wall-tiles', source/'relief/wall-tiles.png', None
    yield 'wall-tiles-normal', source/'relief/wall-tiles-normal.png', None
    yield 'wall-tiles-depth', source/'relief/wall-tiles-height.png', source/'relief/wall-tiles-rough.png'
    # The height of the tiles, and how open to the sky they are.
    yield 'tiles', source/'relief/tiles.png', source/'relief/tiles-open.png'
    # Made by scripts/wear.py.
    for path in sorted((source/'wear').glob('*.[jp][pn]g')):
        yield path.stem, path, None

if __name__ == '__main__':
    Path('.cache').mkdir(exist_ok=True)
    output.mkdir(exist_ok=True)
    with ProcessPoolExecutor(max_workers=5) as pool:
        for result in pool.map(pack, inputs()):
            print(*result, flush=True)
