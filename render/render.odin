/*
WebGPU renderer for the station.

It draws to the only canvas that the page starts with. The scene is drawn in linear light
to a half-float target with a reversed depth buffer, then filmed for display.
*/
package render

import "../art"
import "../model"
import "../stairs"
import "../web"
import "base:runtime"
import "core:fmt"
import "core:math"
import "core:math/linalg"
import "core:time"
import "cull"
import "perf"
import "screen"
import "vendor:wgpu"

// What the program does about the renderer.
Host :: struct {
	progress: proc(share: f32), // Of the files that have arrived.
	ready:    proc(), // To build.
	failed:   proc(failure: Failure, message: string),
}

Failure :: enum {
	Unavailable, // There is no GPU to use.
	Lost,
	Mistake, // In a file, or in this package.
}

// What to do without.
Limits :: bit_set[enum {
	Memory, // As on phones.
	Blocks, // As if the GPU could not sample BC textures.
}]

@(private)
SCENE_FORMAT   :: wgpu.TextureFormat.RGBA16Float
@(private)
DEPTH_FORMAT   :: wgpu.TextureFormat.Depth32Float
@(private)
DISPLAY_FORMAT :: wgpu.TextureFormat.BGRA8Unorm

@(private)
NIGHT_FOG_COLOR   :: [3]f32{.037, .082, .106}
@(private)
NIGHT_FOG_DENSITY :: .0106
@(private)
MIRROR            :: .88

// How far past the platform's middle the tail is when the train disappears.
@(private)
TRAIN_EXIT :: 180

@(private)
NEAR :: .045
@(private)
FAR  :: 420

// What every shader lit by the station starts with.
@(private)
STATION_SHADER :: #load("generated/radiance.wgsl", string) + #load("generated/environment.wgsl", string) + #load("generated/surface.wgsl", string) + #load("station.wgsl", string) + #load("eclipse.wgsl", string)
@(private)
RUIN_SHADER    :: #load("generated/weather.wgsl", string) + #load("ruin.wgsl", string)

// Matches `Frame` in station.wgsl.
@(private)
Frame :: struct {
	view, projection: matrix[4, 4]f32,
	eye:              [3]f32,
	train_nose:       f32,
	sun:              [3]f32,
	fog_density:      f32,
	sun_power:        [3]f32,
	mirror:           f32,
	fog_color:        [3]f32,
	seconds:          f32,
	viewport:         [2]f32,
	night, disk:      f32,
	crossing_z:       f32,
	is_future:        b32,
	time:             f32,
	dust_time:        f32,
	using avatar:     Avatar_Frame,
	mirror_share:     [2]f32,
	uses_mirrors:     b32,
	_:                f32,
	splats_low:       [3]f32,
	_:                f32,
	splats_high:      [3]f32,
	_:                f32,
	button:           Button_Frame,
	flap:             Flap_Frame,
	fog_glow:         [3]f32,
	fog_fall:         f32,
	feet:             [3]f32,
	_:                f32,
	wake:             [3]f32,
	_:                f32,
	cut:              [4]f32,
}
#assert(size_of(Frame) == 528)

// The flap of a machine that moves. Zero is one that hangs still.
@(private)
Flap_Frame :: struct {
	at:   [3]f32,
	_:    f32,
	turn: [2]f32, // The sine of how far it is open, towards +X, and one minus the cosine.
	_:    [2]f32,
}

// The button of a machine that the player looks at or presses.
@(private)
Button_Frame :: struct {
	at:     [3]f32,
	travel: f32, // How far it is pushed in, along X.
	light:  [3]f32,
	_:      f32,
	per:    [2]f32, // One over its size from the middle, along the platform and up.
	_:      [2]f32,
}

// As in sim/timeline.odin.
@(private)
Eclipse :: struct {
	seconds, night, disk, crossing_z: f32,
}

// What a mesh belongs to.
@(private)
Body :: enum i32 {
	Station,
	Train,
	Ruins, // The station in 2126.
}

// Matches `lamps` in station.wgsl.
@(private)
MOST_LAMPS :: 24
@(private)
Lamp :: struct {
	from:   [3]f32,
	reach:  f32,
	to:     [3]f32,
	is_day: b32,
	color:  [3]f32,
	_:      f32,
}

@(private)
lamps_place :: proc(placed: []model.Lamp) {
	assert(len(placed) < MOST_LAMPS, "Too many lamps")
	lamps: [MOST_LAMPS]Lamp
	for lamp, i in placed {
		lamps[i] = {
			from   = linalg.to_f32(lamp.from),
			reach  = f32(lamp.reach),
			to     = linalg.to_f32(lamp.to),
			is_day = b32(lamp.is_day),
			color  = linalg.to_f32(lamp.color),
		}
	}
	if r.avatar.webgl {
		for lamp, i in placed {
			web.call(web.global, "stationLamp", f64(i), lamps[i].from[:], lamp.reach, lamps[i].to[:], lamp.is_day, lamps[i].color[:])
		}
		return
	}
	wgpu.QueueWriteBuffer(r.queue, r.lamps, 0, &lamps, size_of(lamps))
}

// Matches `Placement` in station.wgsl.
@(private)
Placement :: struct {
	origin:   [3]f32,
	is_train: b32,
}

@(private)
Renderer :: struct {
	host:           Host,
	instance:       wgpu.Instance,
	surface:        wgpu.Surface,
	device:         wgpu.Device,
	limits:         Limits,
	queue:          wgpu.Queue,
	loading:        bit_set[Asset],
	builder:        Builder,
	textures:       [Asset]wgpu.TextureView,
	scuffs:         wgpu.TextureView,
	erosion:        wgpu.TextureView,
	frame:          wgpu.Buffer,
	frame_layout:   wgpu.BindGroupLayout,
	lamps:          wgpu.Buffer, // Set by `lamps_place`.
	placements:     [Body]wgpu.Buffer,
	frame_bindings: [Body]wgpu.BindGroup,
	suns:           [Era]wgpu.Buffer, // From the world into the shadow map.
	shadows:        Shadows,
	paving:         Pavings,
	occluders:      Occluders,
	glass:          Glass,
	plumbing:       Plumbing,
	paint:          Paint,
	textured:       Textured,
	pictures:       [dynamic]Image, // From `create_picture`.
	sky:            Sky,
	debris:         Debris,
	dust:           Dust,
	exhibit:        Exhibit,
	purchase:       Purchase,
	button:         Button_Frame,
	flap:           Flap_Frame,
	feet, wake:     [3]f32, // Set by `walk_to`.
	plants:         Plants,
	drifters:       Drifters,
	water:          Water,
	uses_mirrors:   bool, // Set by `use_mirrors`.
	avatar:         Avatar,
	eclipse:        Eclipse,
	reflections:    [Era]wgpu.Texture,
	mirror:         [Era]f32, // Strength of the reflections. Zero until `reflect_station`.
	clamped:        wgpu.Sampler,
	post:           Post,
	bounces:        Bounces,
	skyline:        wgpu.RenderPipeline,
	stats:          Stats,
	timer:          Timer,
	perf:           perf.Meter,
	perf_start:     time.Tick, // Of the page's work on the frame.
	target:         Target, // Remade whenever the canvas changes size.
	scale:          f64, // Pixels of the canvas for each one of CSS.
	fov:            f32, // Vertical, in radians.
}

@(private)
r: Renderer

// Calls `ready` once there is something to build with.
init :: proc(limits: Limits, host: Host) {
	r.limits = limits
	r.host = host
	r.feet, r.wake = FAR_BELOW, FAR_BELOW
	r.instance = wgpu.CreateInstance()
	r.surface = wgpu.InstanceCreateSurface(r.instance, &{
		nextInChain = &wgpu.SurfaceSourceCanvasHTMLSelector{
			sType    = .SurfaceSourceCanvasHTMLSelector,
			selector = "canvas",
		},
	})
	wgpu.InstanceRequestAdapter(
		r.instance,
		&{compatibleSurface = r.surface, powerPreference = .HighPerformance},
		{callback = on_adapter},
	)
}

@(private)
on_adapter :: proc "c" (status: wgpu.RequestAdapterStatus, adapter: wgpu.Adapter, message: string, _, _: rawptr) {
	context = runtime.default_context()
	if status != .Success {
		r.host.failed(.Unavailable, message)
		return
	}
	// All of them can be done without.
	features := [?]wgpu.FeatureName{.TextureCompressionBC, .RG11B10UfloatRenderable, .TimestampQuery}
	count := 0
	for feature in features {
		if wgpu.AdapterHasFeature(adapter, feature) {
			features[count] = feature
			count += 1
		}
	}
	wgpu.AdapterRequestDevice(adapter, &{
		requiredFeatureCount = uint(count),
		requiredFeatures     = raw_data(&features),
		deviceLostCallbackInfo      = {callback = on_lost},
		uncapturedErrorCallbackInfo = {callback = on_error},
	}, {callback = on_device})
}

@(private)
on_error :: proc "c" (_: ^wgpu.Device, _: wgpu.ErrorType, message: string, _, _: rawptr) {
	context = runtime.default_context()
	r.host.failed(.Mistake, message)
}

@(private)
on_lost :: proc "c" (_: ^wgpu.Device, _: wgpu.DeviceLostReason, message: string, _, _: rawptr) {
	context = runtime.default_context()
	r.host.failed(.Lost, message)
}

@(private)
on_device :: proc "c" (status: wgpu.RequestDeviceStatus, device: wgpu.Device, message: string, _, _: rawptr) {
	context = runtime.default_context()
	if status != .Success {
		r.host.failed(.Unavailable, message)
		return
	}
	r.device = device
	r.queue = wgpu.DeviceGetQueue(device)
	r.frame = wgpu.DeviceCreateBuffer(device, &{usage = {.Uniform, .CopyDst}, size = size_of(Frame)})
	r.frame_layout = bind_group_layout({
		uniform_entry(0),
		uniform_entry(1),
		seen_by_vertices(depth_texture_entry(2)),
		seen_by_vertices(shadow_sampler_entry(3)),
		seen_by_vertices(depth_texture_entry(4)),
		uniform_entry(5),
		seen_by_vertices(texture_entry(6, ._3D)),
		texture_entry(7, ._2D),
		seen_by_vertices(sampler_entry(8)),
		texture_entry(9, .Cube),
		uniform_entry(10),
		sampler_entry(11),
		texture_entry(12, ._2D),
		texture_entry(13, ._2D),
		texture_entry(14, ._2D),
		texture_entry(15, ._2D),
		texture_entry(16, ._2D),
		texture_entry(17, ._2D),
		sampler_entry(18),
	})
	r.clamped = wgpu.DeviceCreateSampler(device, &{
		magFilter     = .Linear,
		minFilter     = .Linear,
		mipmapFilter  = .Linear,
		lodMaxClamp   = 32,
		maxAnisotropy = 1,
	})
	// New buffers hold zeros. Without light, a lamp ends the list.
	r.lamps = wgpu.DeviceCreateBuffer(device, &{usage = {.Uniform, .CopyDst}, size = size_of([MOST_LAMPS]Lamp)})
	// Zero is where the station stays.
	for &placement in r.placements {
		placement = wgpu.DeviceCreateBuffer(device, &{usage = {.Uniform, .CopyDst}, size = size_of(Placement)})
	}
	for &sun, era in r.suns {
		sun = wgpu.DeviceCreateBufferWithData(device, &{usage = {.Uniform}}, sun_projection_matrix(era))
	}
	shadows_init(&r.shadows)
	pavings_init(&r.paving)
	occluders_init(&r.occluders)
	glass_init(&r.glass)
	paint_init(&r.paint)
	textured_init(&r.textured)
	sky_init(&r.sky)
	debris_init(&r.debris)
	dust_init(&r.dust)
	exhibit_init(&r.exhibit)
	purchase_init(&r.purchase)
	plants_init(&r.plants)
	drifters_init(&r.drifters)
	water_init(&r.water)
	avatar_init(&r.avatar)
	plumbing_init(&r.plumbing)
	r.eclipse.seconds = -1
	post_init(&r.post)
	bounces_init(&r.bounces)
	r.skyline = skyline_pipeline()
	timer_init(&r.timer)

	r.loading = ~{}
	for name, asset in asset_names {
		web.load(name, rawptr(uintptr(asset)), proc(asset: rawptr, file: web.Value) {
			take_asset(Asset(uintptr(asset)), file)
		}, proc(_: rawptr, error: web.Value) {
			r.host.failed(.Mistake, web.text(error))
		})
	}
	// Painted while the files arrive.
	scuffs, erosion := art.scuffs(), art.erosion()
	defer delete(scuffs)
	defer delete(erosion)
	r.scuffs = wgpu.TextureCreateView(upload_channel(scuffs, art.SCUFFS_SIZE, art.SCUFFS_SIZE, 0))
	r.erosion = wgpu.TextureCreateView(upload_repeating(erosion, art.EROSION_SIZE))
	art.forget()
}

@(private)
create_bindings :: proc() {
	dfg := upload_dfg()
	mask, pools := create_banks()
	banks := wgpu.TextureCreateView(mask)
	r.water.pools[1] = pools
	repeating := surface_sampler(.Repeat)
	tiled := surface_sampler(.Repeat, 1)
	reflections: [Era]wgpu.TextureView
	for &texture, era in r.reflections {
		texture = create_texture(
			SCENE_FORMAT,
			{REFLECTION_SIZE, REFLECTION_SIZE, 6},
			REFLECTION_LEVELS,
			usage = {.RenderAttachment, .TextureBinding},
		)
		reflections[era] = cube_view(texture, 0, REFLECTION_LEVELS)
	}
	comparison := wgpu.DeviceCreateSampler(r.device, &{
		magFilter     = .Linear,
		minFilter     = .Linear,
		compare       = .GreaterEqual,
		lodMaxClamp   = 32,
		maxAnisotropy = 1,
	})
	for &bindings, body in r.frame_bindings {
		era := Era.Future if body == .Ruins else .Present
		bindings = bind_group(r.frame_layout, {
			{buffer = r.frame, size = size_of(Frame)},
			{buffer = r.suns[era], size = size_of(matrix[4, 4]f32)},
			{textureView = r.shadows.views[era]},
			{sampler = comparison},
			{textureView = r.avatar.shadow},
			{buffer = r.lamps, size = size_of([MOST_LAMPS]Lamp)},
			{textureView = r.textures[daylights[era].probes]},
			{textureView = dfg},
			{sampler = r.clamped},
			{textureView = reflections[era]},
			{buffer = r.placements[body], size = size_of(Placement)},
			{sampler = repeating},
			{textureView = r.erosion},
			{textureView = r.textures[.Rust]},
			{textureView = r.textures[.Moss]},
			{textureView = r.textures[.Mud]},
			{textureView = r.textures[.Asphalt]},
			{textureView = banks},
			{sampler = tiled},
		})
	}
	avatar_bind(&r.avatar, comparison)
	pavings_bind(&r.paving)
	paint_bind(&r.paint)
	sky_bind(&r.sky)
}

@(private)
take_asset :: proc(asset: Asset, buffer: web.Value) {
	file := web.bytes(buffer)
	defer delete(file)
	texture, ok := upload_asset(asset, file)
	if !ok {
		r.host.failed(.Mistake, fmt.tprintf("Cannot read %s", asset_names[asset]))
		return
	}
	r.textures[asset] = wgpu.TextureCreateView(texture)
	r.loading -= {asset}
	r.host.progress(1 - f32(card(r.loading)) / len(Asset))
	if r.loading == {} {
		create_bindings()
		r.host.ready()
	}
}

// Suit the canvas to a window of so many CSS pixels, each `density` pixels of the screen.
// `chosen` is how many to draw for each instead, or zero. Returns the vertical field of
// view in degrees.
fit_window :: proc(width, height, density, chosen: f64) -> f64 {
	fit := screen.fit({width, height}, density, chosen, .Memory in r.limits)
	r.fov = f32(fit.fov * math.PI / 180)
	r.scale = f64(fit.size.x) / width
	if r.target.size != {f32(fit.size.x), f32(fit.size.y)} {
		resize(expand_values(fit.size))
	}
	return fit.fov
}

@(private)
resize :: proc(width, height: u32) {
	wgpu.SurfaceConfigure(r.surface, &{
		device      = r.device,
		usage       = {.RenderAttachment},
		format      = DISPLAY_FORMAT,
		width       = width,
		height      = height,
		presentMode = .Fifo,
		alphaMode   = .Opaque,
	})
	target_destroy(&r.target)
	r.target = target_create(&r.post, width, height)
}

// Draw the next frame, `time` seconds after the start. The camera turns by `yaw`, then
// `pitch`, then `roll`. Angles are in radians, and speeds in meters per second. `age`
// runs from 0 in 2026 to 1 in 2126. Between the two, both are drawn and one turns into
// the other.
// `dust_time` is `time` as the dust of 2026 lives it, which slows down with the train.
draw_frame :: proc(x, y, z, yaw, pitch, roll, time, walking, train_nose, train_speed, age, dust_time: f32) {
	r.stats.draws, r.stats.triangles = 0, 0
	timer_begin(&r.timer)
	defer timer_end(&r.timer)
	display := wgpu.SurfaceGetCurrentTexture(r.surface)
	defer wgpu.TextureRelease(display.texture)
	display_view := wgpu.TextureCreateView(display.texture)
	defer wgpu.TextureViewRelease(display_view)

	t := &r.target
	eye := [3]f32{x, y, z}
	shot := Shot{
		view        = view_matrix(eye, yaw, pitch, roll),
		projection  = projection_matrix(r.fov, t.size.x / t.size.y, NEAR, FAR),
		time        = time,
		walking     = walking,
		train_speed = train_speed,
		age         = age,
	}
	purchase_move(&r.purchase, &r.avatar, shot.view, time)
	sleeves_move(&r.avatar, shot.view)
	presence := avatar_presence(r.avatar)
	is_fading := presence == .Seen && r.avatar.pose.opacity < 1
	is_crossing := age > 0 && age < 1
	if !is_crossing {
		shot.jitter = post_jitter(&r.post, t)
	}
	shifted := shot.projection
	shifted[0, 2] = shot.jitter.x
	shifted[1, 2] = shot.jitter.y
	for era in Era {
		if !is_crossing && era != (.Future if age == 1 else .Present) {
			continue
		}
		bodies := bit_set[Body]{.Ruins}
		if era == .Present {
			bodies = {.Station}
			if train_nose - model.TRAIN_LENGTH < TRAIN_EXIT {
				bodies += {.Train}
			}
		}
		// Both years share the uniforms, so each is submitted before the next writes them.
		encoder := wgpu.DeviceCreateCommandEncoder(r.device)
		defer wgpu.CommandEncoderRelease(encoder)
		scene := Scene{
			size       = t.size,
			eye        = eye,
			view       = shot.view,
			projection = shifted,
			era        = era,
			bodies     = bodies,
			train_nose = train_nose,
			time       = time,
			avatar     = .Unseen if is_fading else presence,
			age        = age,
			dust_time  = dust_time if era == .Present else time,
		}
		needs_cast := presence != .Absent && !r.avatar.is_sleeves
		if era == .Future && r.uses_mirrors {
			below := scene
			below.projection = shot.projection
			mirrors_draw(t.mirrors, below, &needs_cast)
		}
		glass_reflect(&r.glass, t.mirrors, scene, shot.projection, &needs_cast)
		if needs_cast {
			avatar_cast(&r.avatar, encoder)
		}
		draw_scene(encoder, t.color.view, t.depth.view, scene)
		if is_fading {
			post_backdrop(&r.post, t, encoder, era, shot)
			avatar_draw_over(&r.avatar, encoder, t.color.view, t.depth.view, era)
		}
		if is_crossing {
			post_still(&r.post, t, encoder, era, shot)
			if is_fading {
				post_fade(&r.post, t, encoder, t.stills[era].view, SCENE_FORMAT, era)
			}
			if era == .Future {
				post_cross(&r.post, t, encoder, display_view)
			}
		} else {
			post_draw(&r.post, t, encoder, display_view, era, shot)
			if is_fading {
				post_fade(&r.post, t, encoder, display_view, DISPLAY_FORMAT, era)
			}
		}
		commands := wgpu.CommandEncoderFinish(encoder)
		defer wgpu.CommandBufferRelease(commands)
		wgpu.QueueSubmit(r.queue, {commands})
	}
	post_advance(&r.post, shot)
}

// Set how far the eclipse has come, for every later frame. `seconds` is negative
// outside one.
set_eclipse :: proc(seconds, night, disk, crossing_z: f32) {
	r.eclipse = {seconds, night, disk, crossing_z}
}

// Let the plants of every later frame make way for a player at `feet`, `dt` seconds after the last
// time. They take a moment to rise again.
walk_to :: proc(feet: [3]f32, dt: f32) {
	RISE :: 2.4 // Per second.
	STRIDE :: 1 // The player did not walk here from farther away.
	if linalg.distance(r.feet, feet) > STRIDE {
		r.wake = feet
	}
	r.wake = feet + (r.wake - feet) * math.exp(-RISE * dt)
	r.feet = feet
}

// A view of the station.
@(private)
Scene :: struct {
	size:             [2]f32, // In pixels, from the corner of the images drawn to.
	eye:              [3]f32,
	view, projection: matrix[4, 4]f32,
	era:              Era,
	bodies:           bit_set[Body],
	train_nose, time: f32,
	avatar:           Presence,
	age:              f32,
	dust_time:        Maybe(f32), // Nil without dust.
	cut:              Maybe([4]f32), // The plane that reflects it, if that is what it is for. See station.wgsl.
	area:             Maybe(cull.Area), // All that is drawn, unless nil.
}

// What is seen of each body, from where it has its origin. Nil when it is not there.
@(private)
Views :: [Body]Maybe(cull.View)

// Record `scene` in linear light. The uniforms are written at once, so submit `encoder`
// before drawing another.
@(private)
draw_scene :: proc(encoder: wgpu.CommandEncoder, color, depth: wgpu.TextureView, scene: Scene) {
	daylight := daylights[scene.era]
	drift, is_dusty := scene.dust_time.?
	eclipse := r.eclipse if scene.era == .Present else {seconds = -1}
	wgpu.QueueWriteBuffer(r.queue, r.frame, 0, &Frame{
		view         = scene.view,
		projection   = scene.projection,
		eye          = scene.eye,
		train_nose   = scene.train_nose,
		sun          = linalg.normalize(daylight.direction),
		sun_power    = daylight.power,
		mirror       = r.mirror[scene.era],
		fog_color    = linalg.lerp(daylight.fog_color, NIGHT_FOG_COLOR, eclipse.night),
		fog_density  = linalg.lerp(daylight.fog_density, NIGHT_FOG_DENSITY, eclipse.night),
		seconds      = eclipse.seconds,
		viewport     = scene.size,
		night        = eclipse.night,
		disk         = eclipse.disk,
		crossing_z   = eclipse.crossing_z,
		is_future    = scene.era == .Future,
		time         = scene.time,
		dust_time    = drift,
		avatar       = avatar_frame(r.avatar, scene.era, scene.age) if scene.avatar != .Absent else NO_AVATAR,
		mirror_share = r.target.mirrors.puddles / r.target.mirrors.size,
		uses_mirrors = b32(r.uses_mirrors),
		splats_low   = r.exhibit.low,
		splats_high  = r.exhibit.high,
		button       = r.button,
		flap         = r.flap,
		fog_glow     = daylight.fog_glow * (1 - eclipse.night),
		fog_fall     = 1 / daylight.fog_height,
		feet         = r.feet,
		wake         = r.wake,
		cut          = scene.cut.? or_else 0,
	}, size_of(Frame))
	kept_write(&r.purchase, scene.era)
	train := Placement{origin = {model.TRAIN_X, 0, scene.train_nose}, is_train = true}
	wgpu.QueueWriteBuffer(r.queue, r.placements[.Train], 0, &train, size_of(train))

	pass := begin_scene(encoder, color, depth, scene.size, .Clear)
	defer wgpu.RenderPassEncoderRelease(pass)
	clip := scene.projection * scene.view
	if area, is_partial := scene.area.?; is_partial {
		low, extent := linalg.array_cast(area.low, u32), linalg.array_cast(area.high - area.low, u32)
		wgpu.RenderPassEncoderSetScissorRect(pass, low.x, low.y, extent.x, extent.y)
		clip = cull.crop(area, scene.size) * clip
	}
	cut, is_reflected := scene.cut.?
	// A pixel, one meter ahead.
	tolerance := 2 / (scene.projection[1, 1] * scene.size.y)
	view := cull.view_of(clip, scene.eye, cut.w if cut.y == 1 else min(f32), tolerance)
	if is_reflected {
		view.planes[len(view.planes) - 1] = {cut.x, cut.y, cut.z, -cut.w} // Instead of the near plane.
	}
	views: Views
	for body in scene.bodies {
		views[body] = cull.moved(view, train.origin) if body == .Train else view
	}

	wgpu.RenderPassEncoderSetBindGroup(pass, 0, frame_bindings(scene.era))
	if !is_reflected {
		// Would hide the scene from behind the water or the mirror, where only its fragments are cut off.
		occluders_draw(&r.occluders, pass, scene.era)
		paint_hide(&r.paint, pass, views)
	}
	pavings_draw(&r.paving, pass)
	paint_draw(&r.paint, pass, views)
	if !is_reflected {
		studs_draw(&r.paint, pass, views, scene)
	}
	textured_draw(&r.textured, r.textured.opaque[:], pass, views)
	if !is_reflected {
		glass_draw(&r.glass, pass)
	}
	// The meshes before may have been the train's.
	wgpu.RenderPassEncoderSetBindGroup(pass, 0, frame_bindings(scene.era))
	if scene.era == .Future {
		plants_draw(&r.plants, pass, view)
		if !is_reflected {
			fish: [MOST_FISH]Drifter
			flock_draw(r.drifters.fish, pass, fish_instances(&r.drifters, fish[:], scene.time))
		}
		leaves: [MOST_LEAVES]Drifter
		flock_draw(r.drifters.leaves, pass, leaf_instances(&r.drifters, leaves[:], scene.time))
	}
	floats := scene.era == .Present && debris_floats(&r.debris)
	if floats {
		tickets_draw(&r.debris, pass)
	}
	if scene.avatar == .Seen {
		avatar_draw(&r.avatar, pass, scene.era, false)
		wgpu.RenderPassEncoderSetBindGroup(pass, 0, frame_bindings(scene.era))
	}
	if !is_reflected && sleeves_seen(&r.avatar) {
		sleeves_draw(&r.avatar, pass, scene.era)
		wgpu.RenderPassEncoderSetBindGroup(pass, 0, frame_bindings(scene.era))
	}
	exhibit_draw_mesh(&r.exhibit, pass)
	purchase_draw(&r.purchase, pass, scene)
	skyline_draw(r.skyline, pass)
	sky_draw(&r.sky, pass, scene.era)
	farther := sort_transparent(&r.textured, scene.view, train.origin)
	textured_draw(&r.textured, r.textured.transparent[:farther], pass, views)
	if scene.eye.y < stairs.CEILING {
		wgpu.RenderPassEncoderSetBindGroup(pass, 0, frame_bindings(scene.era))
		if !is_reflected && r.plumbing.fly.visible {
			fly_draw(&r.plumbing.fly, pass, scene.era)
		}
		plumbing_draw(r.plumbing, pass)
	}
	if r.exhibit.count > 0 {
		wgpu.RenderPassEncoderSetBindGroup(pass, 0, frame_bindings(scene.era))
		exhibit_draw_splats(&r.exhibit, pass, scene.view, is_reflected)
	}
	if bottle_seen(&r.purchase, scene) {
		if !is_reflected {
			// Bent on its way through, so it is looked up rather than blended with.
			wgpu.RenderPassEncoderEnd(pass)
			wgpu.RenderPassEncoderRelease(pass)
			t := &r.target
			wgpu.CommandEncoderCopyTextureToTexture(
				encoder,
				&{texture = t.color.texture},
				&{texture = t.backdrop.texture},
				&{u32(t.size.x), u32(t.size.y), 1},
			)
			pass = begin_scene(encoder, color, depth, scene.size, .Load)
		}
		wgpu.RenderPassEncoderSetBindGroup(pass, 0, frame_bindings(scene.era))
		bottle_draw(&r.purchase, pass, scene)
		wgpu.RenderPassEncoderSetBindGroup(pass, 0, frame_bindings(scene.era))
	}
	if is_dusty {
		dust_draw(r.dust, pass)
	}
	if floats {
		embers_draw(&r.debris, pass)
	}
	textured_draw(&r.textured, r.textured.transparent[farther:], pass, views)
	if scene.avatar == .Seen {
		avatar_draw(&r.avatar, pass, scene.era, true)
	}
	wgpu.RenderPassEncoderEnd(pass)
}

// Draw to the images of a scene, from scratch or on top of what is there.
@(private="file", require_results)
begin_scene :: proc(encoder: wgpu.CommandEncoder, color, depth: wgpu.TextureView, size: [2]f32, load: wgpu.LoadOp) -> wgpu.RenderPassEncoder {
	pass := wgpu.CommandEncoderBeginRenderPass(encoder, &{
		colorAttachmentCount = 1,
		colorAttachments = &wgpu.RenderPassColorAttachment{
			view       = color,
			depthSlice = wgpu.DEPTH_SLICE_UNDEFINED,
			loadOp     = load,
			storeOp    = .Store,
		},
		depthStencilAttachment = &{
			view            = depth,
			depthLoadOp     = load,
			depthStoreOp    = .Store,
			depthClearValue = 0,
		},
	})
	wgpu.RenderPassEncoderSetViewport(pass, 0, 0, size.x, size.y, 0, 1)
	return pass
}

// Draw what `view` holds of the mesh that is bound, or only what hides much of the rest.
@(private)
draw_chunks :: proc(pass: wgpu.RenderPassEncoder, view: cull.View, chunks: []cull.Chunk, only_hiding := false) {
	at := 0
	for {
		first, count := cull.next_run(view, chunks, &at, only_hiding) or_break
		draw_indexed(pass, count, 1, first)
	}
}

// For everything that no body owns.
@(private, require_results)
frame_bindings :: proc(era: Era) -> wgpu.BindGroup {
	return r.frame_bindings[.Station if era == .Present else .Ruins]
}

@(private, require_results)
view_matrix :: proc "contextless" (eye: [3]f32, yaw, pitch, roll: f32) -> matrix[4, 4]f32 {
	turn := linalg.matrix4_rotate_f32(yaw, {0, 1, 0}) * linalg.matrix4_rotate_f32(pitch, {1, 0, 0}) * linalg.matrix4_rotate_f32(roll, {0, 0, 1})
	return linalg.transpose(turn) * linalg.matrix4_translate_f32(-eye)
}

// Depth runs from 1 at the near plane to 0 at the far one.
@(private, require_results)
projection_matrix :: proc "contextless" (fov, aspect, near, far: f32) -> (m: matrix[4, 4]f32) {
	scale := 1 / math.tan(fov / 2)
	m[0, 0] = scale / aspect
	m[1, 1] = scale
	m[2, 2] = near / (far - near)
	m[2, 3] = far * near / (far - near)
	m[3, 2] = -1
	return
}
