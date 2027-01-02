# Kōenji Station

Walk through Tokyo’s Kōenji Station at sunset in 2026 or in the summer of 2126. The stairs lead down to the ticket gates, where people wade through shallow water in 2126, and to the toilets on either side of them.

This is an [Odin](https://odin-lang.org) and WebGPU port of [norio/tokyo-platform](https://github.com/norio/tokyo-platform), which was made with TypeScript and Three.js.

If WebGPU or its adapter is unavailable, the game automatically uses WebGL 2. Append `?webgl=1` to force this mode. On desktop, **V** switches between first and third person. The VRM loader, animation rig and hand poses are shared. Both views use the same daylight settings, baked light probes and sky panoramas. Both renderers use automatic exposure, bloom, screen-space occlusion and detailed surface relief. WebGL uses the same BC6H panoramas as WebGPU when BPTC compression is supported and smaller RGBE panoramas otherwise. It supports HDR scene, reflection, bloom and history buffers when available. Held drinks, PLY imports and GPU statistics require WebGPU.

[Play the demo](https://drvova.github.io/tokyo-platform/) · [Start in 2126](https://drvova.github.io/tokyo-platform/?year=2126)

Mobile devices run in first person without loading VRM avatars to reduce memory usage. Move with the left stick and drag to look around.

On desktop, click to start in first person. Press **V** or click the view button to cycle through **FPS → TPS → Stream → FPS**. Look around with the **mouse** and use the **wheel** to zoom in third-person or stream mode. Use **WASD** to move relative to the camera, hold **Shift** to run or **C** to crouch, and press **T** to switch years.

Walk up to one of the vending machines of 2026, on the platform or by the ticket gates, and look at a drink. Press **E** or click to buy it and **Q** to drink it, or tap the buttons that say so. A prepaid card with ¥1,000 pays; the ticket machines by the gates top it up. Buying another puts the one in hand into a bag, which holds four. You see the avatar's own hands in first person, and the same moves in third person and in stream mode. Drinks come along to 2126, where the machines are wrecks. A bottle lasts for three drinks: the cap is screwed off and back on each time, and the bottle shows what is left in it. A can opens by its tab and is emptied at once. What you buy falls into the tray, and the avatar bends down for it. The button of a drink glows when you look at it, and blinks red if the card or the bag will not do.

Look at a free seat or at the ground of the platform with a drink in hand and press **G** to leave it there. Go to 2126 and it is where you left it, bleached, grown over and nearly dried up. If its seat has not lasted, it lies on the ground before the bench. Look at it in 2026 and press **G** again to take it back, and nobody finds it in 2126. The station keeps up to twelve, until you start over or close the page.

The benches on the platform are for sitting: look at a seat, press **E** or click, and walk on or press **E** again to get up. Some of the seats are gone in 2126.

In the toilets of 2026, **E** or a click also turns the taps on and off, flushes, and uses a urinal, which flushes when you are done. The water is off in 2126.

The initial avatar is `public/AvatarSample_L.vrm`. Press **Esc** to release the mouse, then drop a self-contained `.vrm` file anywhere on the page to replace it. Dropped models stay in the browser. **R** restarts the walk with the current avatar. Reload the page to restore the default.

Drop a `.ply` file to place it on the floor in front of you: trained Gaussian splats, a triangle mesh or a cloud of points, with up to two million points and four million triangles. It is scaled to about the height of a person, as such files do not tell their unit, and lit by the station. It casts no shadow and can be walked through. The next one replaces it.

In 2126, press **F** to switch all water reflections between SSR and planar.

Press **P** or click **Stats & quality** to see the render resolution and effective pixel ratio. Press **Esc** to release the pointer. On desktop, select **PixelRatio** to render at 0.50×–2.00× the viewport dimensions, subject to the GPU texture size limit. **Auto** follows the display up to 1.60× and about 3.5 million pixels. The browser remembers your selection.

## Stream mode

From TPS, press **V** or click **TPS → Stream** and allow camera access on localhost or HTTPS. Face the camera with your shoulders in view. The avatar mirrors head movement, blinking, smiles, lip shapes, arm gestures, wrist rotation and individual finger movements. Expression and finger support depend on the VRM. Keep your fingertips, wrists and elbows in frame for best results. When an elbow is out of frame, its position is estimated.

Look straight ahead and press **N** to set your neutral head angle. **Left-drag** to orbit around the avatar and **double-click** to return to the front view without changing the zoom. Use **WASD** to walk relative to the current camera angle and hold **Shift** to run. Switching modes moves the camera around the avatar while preserving the avatar’s position and facing. Hold the same movement keys through a switch to keep walking or running in the original direction. Changing the WASD combination or releasing and pressing again uses the new camera angle.

The avatar turns its head and eyes toward the camera while following your nods and head tilts. Eye contact fades as the camera moves behind the avatar or far above or below the face. Eye movement uses the VRM's look-at settings.

Use the **wheel** to frame the shot, **T** to change the background year and **H** to hide or restore controls. Capture the browser window with OBS and add your microphone there. Tracking runs in browser workers using local models. The page requests video only and does not broadcast or record it. Press **V** again to stop the webcam and return to FPS where you are.

## Development

Run locally with Node.js 24, [Odin](https://odin-lang.org/docs/install/) `dev-2026-12` with `wasm-ld`, and a desktop browser with WebGPU or WebGL 2.

```sh
npm ci
npm run dev
```

The site runs on [Odin](https://odin-lang.org), compiled to WebAssembly by `npm run dev` and `npm run build`. `stairs/` has the measures of the stairs that the model and the player share, `benches/` where one can sit, `restroom/` where the taps, toilets and urinals are, and `vending/` where the vending machines stand and what they sell. `sim/` holds the timetable, the controls, movement, collision, camera, purchases, how a drink falls into the tray, what is left on the platform, sitting down, and the water in the toilets. `model/` builds the station in both years and the train. `art/` paints its signs, posters and facades on canvases of the browser, which has the fonts for the small print. The large letters come from the model, where they are solid. `render/` is the WebGPU renderer: it draws what `model/` builds, the eclipse, the crossing into 2126, the water and the avatar, whose VRM files it reads and animates itself, also after what MediaPipe sees of the presenter. It bends what is behind a clear bottle through the liquid in it, which `render/liquid/` keeps level and lets slosh. It also measures the frames for the performance panel. `audio/` makes the sound, from the traffic and the rails to the music of the crossing, out of noise and sine waves that the browser mixes. `ui/` has the texts around the picture that change, in Japanese and English. Only what the camera or the water can see is drawn, and what is nearest hides the rest before it is shaded. Clusters of triangles that are smaller than a pixel give way to coarser ones, far plants to voxels, and the city beyond the last building to a dozen boxes per tower that the vertex shader makes up. Light bounces along the screen, then through voxels of the station, on top of what the baked probes hold.

`station/` starts them all and is the page around them: its buttons, keys and pointers, the webcam and dropped avatars. `tracking/` is a second, small program that asks MediaPipe about the pictures of the webcam, in workers. A browser only lets WebAssembly out through JavaScript, so `web/web.js` hands both programs whatever they ask of it, and knows nothing of the station. `station/main.js` and `tracking/tracking.js` only start them.

After editing any of them, run `npm run station`, or `npm run tracking` for that one, and reload the page. `npm run sim:test`, `npm run model:test`, `npm run render:test`, `npm run audio:test`, `npm run ui:test` and `npm run shapes:test` test them natively. The rest needs a browser.

### The renderer in the usual terms

The code says plainly what it does. This is what others call it, and where it is, in `render/` unless a path says otherwise.

| Term | What it is here | Where |
| --- | --- | --- |
| PBR, GGX microfacet BRDF | Metallic and roughness materials, with multi-scatter energy compensation after Fdez-Agüera | `station.wgsl` |
| IBL, split-sum approximation | A prefiltered reflection probe and a table of its response | `reflections.wgsl`, `dfg.odin` |
| Baked GI, irradiance volume | Path-traced light probes with an ambient cube each | `scripts/bake/`, `probe_light` in `station.wgsl` |
| Hybrid GI: SSGI and voxel cone tracing | Rays along the screen, then through mipmapped voxels, gathered over several frames | `bounces.wgsl`, `voxels/`, `relight.wgsl` |
| Shadow map, PCSS | Contact hardening from a blocker search, with the slope of the receiver as bias. Early-outs in full light, in the umbra and on what faces away | `station_shadow` in `station.wgsl` |
| SSAO | Ambient occlusion at half resolution with a bilateral upsample | `occlusion.wgsl` |
| Specular occlusion, horizon occlusion | Reflections weighed by the probes, and none from below the surface | `reflected_with` in `station.wgsl` |
| Aerial perspective, exponential height fog | Extinction by color, and Henyey-Greenstein scattering towards the sun | `haze` in `station.wgsl` |
| Volumetric light, god rays | Marched through the shadow map | `shafts.wgsl` |
| Cloud shadows | Drifting patches of value noise, projected along the sun onto the ground and into the air | `cloud_shade` in `station.wgsl` |
| CLOD, virtual geometry | Clusters simplified by quadric error in groups with locked borders | `cull/detail.odin` |
| Frustum and occlusion culling, depth pre-pass | What hides the rest is drawn first, for its depth alone | `cull/`, `paint.odin` |
| Draw call batching | Runs of clusters go on over a few that are out of view, which costs less than another draw | `next_run` in `cull/cull.odin` |
| Voxel LOD | Far plants | `plants_far.odin` |
| Procedural geometry, vertex pulling | The far city, with setbacks, stair towers, ledges and what stands on its roofs, without any vertex or instance buffer | `skyline.wgsl` |
| POM, triplanar mapping, detail normals | Height-mapped wear on painted surfaces, by the axis that a surface faces | `scans.wgsl` |
| High-poly sculpts, height baking | Tiles with bevels, broken corners and cracks, a bed of 9,000 crushed stones with their normals and color, the glazed tiles of the concourse with chips down to the clay, and eight seamless surfaces of concrete, plaster, stone and rust, sculpted in Blender through [Baku](https://github.com/anomalyco/baku) and saved as true height | `scripts/relief.js` |
| Seeded variation, stochastic tiling | One seed gives every tile its own chips, mirroring and level, and every patch of concrete, plaster, rust, gravel and bark its own part of the sculpt and its own depth, without more textures. By where they stand, windows are set into their walls, letters and posters stand out, signs hang, and sleepers, studs and roof sheets lie each in their own way | `SEED` in `station.wgsl`, `varied` in `scans.wgsl`, `place_at` in `textured.wgsl`, `seeded` in `model/random.odin` |
| Modeled kit of parts | Broken concrete sleepers, crushed stones, bays of buildings with sunken windows, frames, sills and shutters, whole towers, the corrugated roof, and the pressed body of the train with its nose, doors and gaskets, modeled in Blender through Baku and loaded as meshes | `scripts/kit.js`, `model/kit.odin` |
| Solid-modeled fittings | The moulded seats of the benches with their cast legs, bent armrests and socket bolts, the ticket gates with their flaps, the brackets of the handrails, anchor nuts, emergency buttons, clocks, handles, the coin dials, levers, trays and rims of the machines, and the wheels, bogies, roof, seats, straps and coupler of the train, the rails with their clips and joints, insulators, signals and lamp housings, the frames of the platform doors and posters, the bodies of the vending machines and bins, the bottles and cans on their shelves, the steel frame and gutters of the canopy, the portals over the tracks, the balconies and cornices of the houses, and the tanks, air conditioners, antennas, transformers and lamps of the city, the lockers and screens of the concourse, its toilets from the cisterns and basins down to the paper holders, the kiosk with its counter, cooler, till and what it sells, as closed solids made with Sculta by `npm run fittings` | `scripts/fittings.mjs`, `model/kit.odin` |
| Extruded lettering, relief prints | Signs with solid, chamfered letters over their own print, and posters whose mountain, noodle bowl, lanterns and railway lines rise from the paper | `scripts/kit.js`, `model/lettering.odin` |
| Beveled edges, face-weighted normals | Every box of the station near the player, without any more vertices | `bevel_of` in `model/gather.odin` |
| POM with self-shadowing | The view and the sun both go on into the joints, between the stones of the track and into the bark | `paving.wgsl`, `sunk` in `scans.wgsl`, `sunk_in` in `textured.wgsl` |
| Procedural PBR material | Bark grown by simulating how a trunk splits as it widens, with its own normals and roughness | `limb` in `model/wild_trees.odin`, [credits](CREDITS.md) |
| Height blending | The height of grown mud and plaster decides where one covers the paving, and the other has come off the walls | `overgrown`, `ruined` in `ruin.wgsl` |
| Anti-tiling, texture bombing | The mud is put together from different places of its picture | `scattered` in `ruin.wgsl` |
| Interior mapping | Furnished rooms behind the windows of the city, by a ray into a box without geometry | `rooms.slang` |
| Clear coat | A second, sharper specular lobe over plastic and lacquered steel | `coated` in `paint.wgsl` |
| Specular anti-aliasing | Bumps finer than a pixel spread the highlight, after Tokuyoshi and Kaplanyan | `reflected_with` in `station.wgsl` |
| Foliage translucency, spherical normals | Leaves that let the sun through, and crowns lit as if they were round | `leaves.wgsl`, `round_off` in `model/street.odin` |
| Vertex animation, wind | Gusts lean plants and crowns in the vertex shader | `sway.wgsl` |
| Grass interaction | Ground cover bends away from the feet, and rises again behind them | `make_way` in `sway.wgsl`, `walk_to` in `render.odin` |
| SSR and planar reflections | The water of 2126, and the mirrors over the basins, which show whoever looks into them | `water.wgsl`, `mirrors.odin`, `glass.wgsl`, `glass.odin` |
| Caustics, Beer-Lambert absorption, Fresnel | Water and drinks | `water.wgsl`, `bottle.wgsl` |
| TAA | Jittered, with reprojected and clamped history | `temporal.slang`, `antialias.wgsl` |
| HDR, bloom, motion blur, film grain | A linear pipeline in half floats up to the film | `bloom.wgsl`, `film.wgsl` |
| AgX tone mapping | Highlights that pale without a shift in hue | `agx` in `film.wgsl` |
| Auto-exposure, eye adaptation | A weighted log average of the picture, followed slowly and only in part | `meter.wgsl` |
| CAS, contrast-adaptive sharpening | What TAA softened, held within the range of its neighbors | `stationCrisp` in `film.slang` |
| Chromatic aberration, vignette, lens distortion | A wide lens, more so while walking | `stationFocus` in `film.slang` and `develop` in `film.wgsl` |
| Interleaved gradient noise | Spreads the taps of shadows, occlusion and rays evenly over neighboring pixels | `pixel_noise` in `station.wgsl` |
| Two-bone IK, foot placement | Legs that reach for a foot that stays where it landed | `puppet/gait.odin` |
| Secondary motion, spring bones | Hair and clothes of the avatar | `vrm/spring.odin` |
| Convolution reverb | The hall that the score plays in | `add_echo` in `audio/device_js.odin` |

### Splats, meshes and triangles on every GPU

`shapes/kernels.odin` has the structs of splats, vertices and triangles and the math that draws them, once. Odin compiles it for the processor, where the tests check it. `shapes/shaders/` reads the same file with Odin's own parser and writes it in the languages of GPUs. `npm run shaders` does so by itself, and `npm run dev` and `npm run build` start with it. The result is in `shapes/generated/`:

| Language | For | Files |
| --- | --- | --- |
| WGSL | WebGPU, and this site | `kernels.wgsl`, `splat.wgsl`, `mesh.wgsl`, `triangle.wgsl` |
| GLSL 3.30 | OpenGL | `splat.vert`, `splat.frag` and so on |
| GLSL ES 3.00 | WebGL 2 | `splat.es.vert`, `splat.es.frag` and so on |
| HLSL | Direct3D 11 and later | `splat.hlsl` and so on |
| MSL | Metal | `splat.metal` and so on |
| TSL | Three.js | `shapes.js` |

All of them read the same bytes: a buffer of `shapes.Splat`, `shapes.Vertex` or `shapes.Triangle`, and one `shapes.View` as the uniforms. In TSL, `layouts` in `shapes.js` tells where each field is. A kernel holds only definitions and a `return`. Anything that would mean something different in one of the languages stops the build and names its line.

`npm run bake -- --art` paints the seeded foliage, branch sprays and paving scuffs into lossless PNGs in `public/station/`. Both renderers load the same masks before generating their mipmaps, shadows and distant foliage. Regenerate these files after changing their drawing code in `art/plants.odin` or `art/wear.odin`. The bake uses Chrome by default. Set `CHROMIUM_CHANNEL=msedge` to use Edge as in the matched-camera captures. Canvas edge coverage varies by browser and GPU, so ship the generated files with the code.

`npm run bake` and `npm run bake -- --future` trace the indirect light of the station again, into `public/daylight.bin` and `public/afterlight.bin`. Chrome paints the signs for it, and `scripts/bake/` does the rest natively on all cores, which `npm run bake:test` tests.

[MIT License](LICENSE) · [Asset credits](CREDITS.md)

## Shared shaders

The checked-in browser shaders come from the avatar, environment, surface, relief, material, weather, resolve, temporal, radiance, reflections, foliage, watertrace, bounces, meter, film, bloom and singularity Slang sources in `render/`. The avatar and surface shaders include the soft shadow filter from `render/shadow.slang`. Run `npm run render:shaders` with Slang 2026.24.2 and DXC on PATH to regenerate them. Both backends share surface lighting composition, fog, film grading and grain through Slang. Both backends use generated skinning, MToon lighting, animated UVs, matcap and rim shading. WebGPU supplies the projection and material bindings in WGSL. WebGL 2 uses the generated GLSL ES vertex and fragment pair, with joint columns in a floating-point texture. The shader build also writes standalone WGSL, SPIR-V, Metal source and DXIL stages under `.cache/avatar/`, `.cache/environment/`, `.cache/surface/`, `.cache/relief/`, `.cache/material/`, `.cache/weather/`, `.cache/reflections/`, `.cache/resolve/`, `.cache/temporal/`, `.cache/radiance/`, `.cache/foliage/`, `.cache/watertrace/`, `.cache/bounces/`, `.cache/meter/`, `.cache/film/`, `.cache/bloom/` and `.cache/singularity/`. Native renderer integration is outside this shader build.

The environment kernels cover sky projection and radiance, atmospheric scattering, direct light, lamp attenuation and AgX color grading. The surface kernels share blocker searches and soft shadow filtering, normal mapping, paving, paint, corrosion, moss coverage, soil relief and rough reflections. WebGL uses the original BC7 asphalt, mud, moss and rust maps with BPTC support. Without it, the renderer uses the diffuse images and neutral mud height. Each renderer supplies its own depth and texture bindings. Both backends use `render/film.slang` for lens sampling, contrast-adaptive sharpening and depth-aware motion blur. Both use `render/watertrace.slang` for the water pass, including coverage, refraction, underwater lighting and the choice between screen-space and planar reflections. Screen-space reflections are the default. Press **F** in 2126 to switch to planar reflections at 75% of each canvas dimension for the flooded tracks and 54% for puddles. Both renderers use `render/atmosphere.slang` through `surface.slang` for leaf transmission, cloud shadows, light shafts, glare and exposure. The exposure meter in `render/meter.slang` samples the same center-weighted grid. Both renderers hold exposure steady during the year transition. The indirect light pass in `render/bounces.slang` follows nearby surfaces on screen before sampling the station volume. Both renderers use this lit scene for reflections and refraction. Both renderers use `render/ripples.slang` for wave sampling coordinates, canopy drips, wet footfalls and caustics. WebGL 2 falls back to bounded RGBA8 radiance without `EXT_color_buffer_float`.

Both backends call `render/lighting.slang` for directional light probes, doorway spill, tube highlights, train shadows and the final combination of glare, bloom and light shafts. The eclipse uses `render/eclipse.slang` for surface lighting and `render/singularity.slang` for the sky, with the same seeded noise sheet. `render/bloom.slang` defines the nine-tap filter used for each of the five bloom levels.

The reflection filters in `render/reflections.slang` sample the GGX distribution for smooth surfaces and integrate over the cube faces for rough surfaces. The radiance kernels share specular occlusion, light scattering, bounce directions and depth-aware filtering. Both backends capture a cube map for each era and trace nearby indirect light against the screen and the station voxel grid. WebGL 2 uses two half-resolution attachments for signed light differences and reprojection data. The byte fallback uses RGBA8 for both. The foliage kernels drive wind, tree crowns, river grass, bending around the player and camera-facing squares for distant foliage.

Both browsers use `render/surface.slang` for tile selection, leaf finishes and lighting, glass reflections and sliding display coordinates. The shared `render/weather.slang` pass samples surface wear, blends soil and vegetation, and calculates the height used for relief. The crack mask in `art/wear.odin` uses a fixed subpixel grid so its coverage is independent of browser canvas strokes. WebGL draws scene color and depth with the top row first so neighboring fragments use the same rows for slope estimates. The post-processing passes convert from this orientation when reading the scene. Both backends share camera matrices for cube faces and planar reflections. Both use `render/rooms.slang` for window coverage, interiors and room lighting. WebGL 2 decodes each authored BC5 mip level for the surface scan array. Tile relief uses native BC5 with RGTC and decoded RG8 otherwise. Both backends use the same distance thresholds and meshes for the tactile studs and omit them from planar reflections. With HDR, `render/radiance.slang` stores the diffuse color in scene alpha for indirect lighting. Transparent geometry preserves that value. They use `render/relief.slang` to trace surface depth and local shadows for paving tiles and scanned materials. Both paths use `render/material.slang` for height tracing, patch selection and self-shadowing on tree bark, track ballast and wall tiles. With BPTC support, WebGL 2 loads the same BC7 color maps and BC5 normal and depth maps as WebGPU. It decodes BC5 when RGTC is unavailable and retains the image fallback without BPTC. With floating-point render targets, WebGL 2 uses RGBA16F for scene lighting and R11G11B10F for temporal history and bloom.

The floating-point paths store ambient occlusion and distance in RG16F. They use `render/bounces.slang` to store the age and log distance of indirect light samples in the history alpha channel.

Both paths use the same view and projection calculations in Odin. The resolve shaders share the ambient occlusion sampling spiral. The temporal pass in `render/temporal.slang` selects the nearest surface in a 3×3 neighborhood, reprojects it and filters history with five taps. Both use the same eight jitter positions. Texture reads in this pass use top-left coordinates on both backends. WebGL 2 resets history on resize and era changes. It draws the avatar before temporal filtering and uses camera motion for reprojection. WebGPU also tracks avatar and held item motion.

Both renderers use `plants_fill` to switch between leaf geometry and distant foliage cells. The main camera, cube capture and planar reflections each select detail using their own eye position and resolution. Falling leaves and fish share geometry and poses from `render/drifters.odin`. The fish animation uses `render/foliage.slang`.

For HDR postprocessing, WebGL 2 writes view distance and its rounding residual into an RG16F attachment alongside scene color. This preserves distance precision for water, occlusion and temporal reprojection. The byte fallback reads the hardware depth buffer instead.

To refresh the two 512 × 256 RGBE panoramas from the original Radiance files, run `node scripts/webgl-skies.mjs`.

After building Wasm, run `node node_modules/playwright-core/cli.js install firefox` and `npm run webgl:test` to exercise the WebGL fallback with WebGPU disabled.
