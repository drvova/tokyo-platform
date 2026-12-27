"""Blend scans of dust and paper into texture-sources/wear, which scripts/textures.py packs.

Run from the project root with a folder of originals from https://textureholic.com, named as on
its server. Its license lets projects use them, but not pass the originals on: keep them out of
the repository."""
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageFilter

SIZE = 1024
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

def slopes(shading):
    """What a sheet that is lit flat from the top left has to look like: brightness is the slope
    towards the light, which gives the height, and that the slope in every direction."""
    v, u = np.meshgrid(np.fft.fftfreq(SIZE), np.fft.fftfreq(SIZE), indexing='ij')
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
    steepest = np.percentile(np.hypot(x, y), 99.5)
    # Up in the picture is up, as in the other normal maps.
    normal = np.stack([-x, y, np.zeros_like(x)], -1)/steepest*.5
    normal *= np.minimum(1, .7/np.maximum(np.hypot(normal[:, :, 0], normal[:, :, 1]), 1e-6))[:, :, None]
    normal[:, :, 2] = np.sqrt(1-(normal**2).sum(-1))
    return Image.fromarray(np.rint((normal*.5+.5)*255).astype('uint8'))

output.mkdir(exist_ok=True)
marks().save(output/'marks.png', optimize=True)
paper().save(output/'paper-normal.png', optimize=True)
