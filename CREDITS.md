# Asset credits

## Avatar

`AvatarSample_L.vrm` by pixiv VRoid Project. See the model's embedded usage terms and [VRM Public License 1.0](https://vrm.dev/licenses/1.0/). `arms.vrm`, which phones load instead, is its arms with smaller pictures, made by `scripts/arms.py`.

## Webcam tracking

Google MediaPipe tracking runs with `@mediapipe/tasks-vision` and these local model bundles.

- [Face Landmarker](https://ai.google.dev/edge/mediapipe/solutions/vision/face_landmarker) — [float16 v1](https://storage.googleapis.com/mediapipe-models/face_landmarker/face_landmarker/float16/1/face_landmarker.task)
- [Pose Landmarker](https://ai.google.dev/edge/mediapipe/solutions/vision/pose_landmarker) — [Lite, float16 v1](https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_lite/float16/1/pose_landmarker_lite.task)
- [Hand Landmarker](https://ai.google.dev/edge/mediapipe/solutions/vision/hand_landmarker) — [float16 v1](https://storage.googleapis.com/mediapipe-models/hand_landmarker/hand_landmarker/float16/1/hand_landmarker.task)

## Skies and surfaces

[Poly Haven](https://polyhaven.com/license) provides these assets under CC0.

- [Qwantani Sunrise](https://polyhaven.com/a/qwantani_sunrise_puresky) and [Kloofendal 48d Partly Cloudy](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky) by Greg Zaal and Jarod Guest
- [Concrete Floor](https://polyhaven.com/a/concrete_floor) by eye-candy.xyz
- [Concrete Floor Worn 001](https://polyhaven.com/a/concrete_floor_worn_001) by Dimitrios Savva and Rico Cilliers
- [Asphalt 02](https://polyhaven.com/a/asphalt_02) and [Concrete Moss](https://polyhaven.com/a/concrete_moss) by Rob Tuytel
- [Corrugated Iron](https://polyhaven.com/a/corrugated_iron) by Dimitrios Savva and Jenelle van Heerden
- [Rusty Metal 04](https://polyhaven.com/a/rusty_metal_04) by Amal Kumar

Some of 2126 was grown, not photographed, by [MapSynth](https://github.com/xirtus/mapsynth) at `8b407c5`, with `mapsynth preset <name> --size <size> --out <folder>`, and saved as JPEG, the heights stretched to 8 bits. The presets were fitted to the textures of Poly Haven with the same names. MapSynth is under the MPL 2.0, and none of its code is here.

- `bark_brown_02` at 1024: the bark, and its height
- `brown_mud_03` at 1024: the mud on the platform, and its height
- `plastered_stone_wall` at 2048: only its height, for where plaster has come off the buildings

Everything painted and the walls carry the surface detail of all 104 textures of [Textureholic](https://textureholic.com/), which `scripts/wear.py` made even, gray and seamless. Four of them are also the marks on the vending machines and the folds in the posters. They are free to use in projects, but the originals may not be redistributed, so those are not here.

The height of the paving, of most concrete, plaster, stone and rust, all of the stones in the track and the tiles in the concourse were sculpted for this station by `scripts/relief.js`, and its sleepers, loose stones, windows, towers, corrugated roof, train body, raised posters and letters were modeled by `scripts/kit.js`. Both run in Blender through [Baku](https://github.com/anomalyco/baku). The benches, the ticket gates, the running gear, roof and seats of the train, the rails, signals and insulators, and small fittings such as bolts, clocks and buttons were modeled by `scripts/fittings.mjs` with [Sculta](https://github.com/wrong-nebula/sculta).

The solid letters are the outlines of Noto Sans JP Bold and Noto Serif JP Bold, from [Noto CJK](https://github.com/notofonts/noto-cjk) by Adobe and Google. Both fonts, and what `model/kit.bin` holds of them, are under the SIL Open Font License 1.1 in [`model/OFL.txt`](model/OFL.txt).

## Poster photos and sound

- [Mount Fuji](https://commons.wikimedia.org/wiki/File:0_fuji.JPG) by Shellparakeet and [Spicy miso ramen](https://commons.wikimedia.org/wiki/File:Spicy_miso_ramen.jpg) by Douglas Perkins, both CC0 via Wikimedia Commons
- [Puddle footsteps](https://freesound.org/people/j1987/sounds/106395/) by j1987, CC0 via [SFX Free](https://sfxfree.com/sound/fs-106395-wet-puddle-boot-footsteps), edited into nine steps
