"""Make texture-sources/wear, which scripts/textures.py packs, from https://textureholic.com: marks
and folds, blended from four scans, and what every one of them does to the surfaces of the station.

Run from the project root with a folder of the originals of those four, and of a preview of every
texture in textureholic.txt, named as on its server. Its license lets projects use them, but not
pass the originals on: keep them out of the repository."""
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageFilter

SIZE = 1024
SCAN = 384
DUST = 'caa1b7da1fd5049fd30344a08683ae5b9b1a588444533e854c61f08ac4247e3d'
FIBERS = '1fcd268104b3245cdc6596fe35d0c7d0622f6d601c0ece566caf67b86f5b9abc'
FOLDED = '173d8c7c52e6299334e33e04e3e4e5f25bc82ff5dadf51a6e5078e9c602a86ab'
CRUMPLED = '57dd40e3d5f819e237e200ba464833242e9f14bbb52a96f755fa0c30f4428afb'

originals = Path(sys.argv[1])
output = Path('texture-sources/wear')

def scan(name, box):
    """Part of a scan as gray from 0 to 1, without what changes slower than an eighth of it."""
    image = Image.open(originals/(name+'.png')).convert('L').crop(box).resize((SIZE, SIZE), Image.LANCZOS)
    slow = image.filter(ImageFilter.GaussianBlur(SIZE/8))
    return (np.asarray(image, 'float32')-np.asarray(slow, 'float32'))/255

def smoothstep(a, b, x):
    x = np.clip((x-a)/(b-a), 0, 1)
    return x*x*(3-2*x)

def normals(right, down, steepest):
    """Up in the picture is up, as in the other normal maps."""
    normal = np.stack([-right, down, np.zeros_like(right)], -1)/steepest*.5
    normal *= np.minimum(1, .7/np.maximum(np.hypot(normal[:, :, 0], normal[:, :, 1]), 1e-6))[:, :, None]
    normal[:, :, 2] = np.sqrt(1-(normal**2).sum(-1))
    return np.rint((normal*.5+.5)*255).astype('uint8')

def slopes(shading):
    """What a sheet that is lit flat from the top left has to look like: brightness is the slope
    towards the light, which gives the height, and that the slope in every direction."""
    v, u = np.meshgrid(*map(np.fft.fftfreq, shading.shape), indexing='ij')
    towards = (-u-v)*np.sqrt(.5)
    # Folds along the light say nothing, and would only streak.
    height = np.fft.fft2(shading)*-1j*towards/(towards**2+.02*(u**2+v**2)+1e-9)
    right, down = (np.fft.ifft2(height*1j*w).real for w in (u, v))
    return right, down

def marks():
    dust = scan(DUST, (300, 2600, 2700, 5000))
    fibers = scan(FIBERS, (1900, 2500, 4300, 4900))
    cover = np.maximum(smoothstep(.12, .95, dust), smoothstep(.08, .7, fibers))
    image = np.full((SIZE, SIZE, 4), 255, 'uint8')
    image[:, :, 3] = np.rint(cover*255)
    return Image.fromarray(image)

def paper():
    x, y = np.add(slopes(scan(FOLDED, (0, 300, 2972, 4400))), np.multiply(.3, slopes(scan(CRUMPLED, (0, 0, 4000, 4000)))))
    return Image.fromarray(normals(x, y, np.percentile(np.hypot(x, y), 99.5)))

def smooth(values, width):
    """Blurred by a Gaussian of so many pixels."""
    values = np.pad(values, SCAN//2, 'reflect')
    v, u = np.meshgrid(*map(np.fft.fftfreq, values.shape), indexing='ij')
    blurred = np.fft.ifft2(np.fft.fft2(values)*np.exp(-2*(np.pi*width)**2*(u**2+v**2))).real
    return blurred[SCAN//2:-SCAN//2, SCAN//2:-SCAN//2]

def detail(name):
    """What a scan does to a plain surface: gray around one half, equally strong in each, and
    without a seam where it repeats."""
    image = Image.open(originals/(name+'.webp')).convert('L')
    image = image.resize((SCAN, SCAN), Image.LANCZOS)
    gray = np.asarray(image, 'float64')
    # Film is black with bright dust, so what counts is the ratio to what is around.
    gray = np.log(gray+12)
    gray -= smooth(gray, SCAN/16)
    # Near its ends the middle of the same scan takes over, first along rows and then along columns.
    end = np.minimum(np.arange(SCAN), np.arange(SCAN)[::-1])/SCAN
    inside = smoothstep(.01, .15, end)
    for _ in range(2):
        middle = np.roll(gray, SCAN//2, 1)
        gray = ((gray*inside+middle*(1-inside))/np.hypot(inside, 1-inside)).T
    gray -= gray.mean()
    gray = np.tanh(gray/gray.std()/2.2)
    gray -= gray.mean()
    return np.rint(np.clip(.5+gray*.17/gray.std(), 0, 1)*255).astype('uint8')

def scans():
    """One below the other, in the order of `Scan_Kind` in model/scans.odin."""
    names = [line.split()[0] for line in (output/'textureholic.txt').read_text().splitlines()]
    return Image.fromarray(np.concatenate([detail(name) for name in names]))

output.mkdir(exist_ok=True)
marks().save(output/'marks.png', optimize=True)
paper().save(output/'paper-normal.png', optimize=True)
scans().save(output/'scans.jpg', quality=90)
