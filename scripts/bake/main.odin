#+build !js
package bake

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:math/rand"
import "core:os"
import "core:slice"
import "core:sync"
import "core:thread"

// The lobes lie side by side on X, for trilinear sampling.
@(private="file")
Texel :: [4]f16

@(private="file")
Job :: struct {
	station:    Station,
	directions: [RAYS][3]f32,
	texels:     []Texel,
	taken:      int, // Slices of the probes along Z.
}

// bake <triangles> <sky> <output> [--future]
// The triangles come from `bake_scene`.
main :: proc() {
	is_future := len(os.args) == 5 && os.args[4] == "--future"
	if len(os.args) != 4 && !is_future {
		fail("bake <triangles> <sky> <output> [--future]")
	}
	triangles := slice.reinterpret([]Triangle, read(os.args[1]))
	sky, ok := sky_read(read(os.args[2]))
	if !ok || len(triangles) == 0 {
		fail("Cannot read", os.args[2] if !ok else os.args[1])
	}
	fmt.println("Baking", len(triangles), "triangles")
	job := Job{
		station    = station_make(bvh_make(triangles), sky, is_future),
		directions = ray_directions(),
		texels     = make([]Texel, CELLS.x * CELLS.y * CELLS.z * len(Probe)),
	}
	threads := make([]^thread.Thread, os.get_processor_core_count())
	for &t in threads {
		t = thread.create_and_start_with_poly_data(&job, bake)
	}
	thread.join_multiple(..threads)

	is_black := true
	for texel in job.texels {
		for value in texel.rgb {
			if math.is_nan(value) || math.is_inf(value) {
				fail("Invalid irradiance")
			}
			is_black &&= value <= 0
		}
	}
	if is_black {
		fail("All probes are black")
	}
	if err := os.write_entire_file(os.args[3], slice.to_bytes(job.texels)); err != nil {
		fail("Cannot write", os.args[3], err)
	}
}

@(private="file")
bake :: proc(job: ^Job) {
	for {
		z := sync.atomic_add(&job.taken, 1)
		if z >= CELLS.z {
			return
		}
		// The same whichever thread it is.
		state := rand.create(u64(z))
		context.random_generator = runtime.default_random_generator(&state)
		for y in 0 ..< CELLS.y {
			row := job.texels[(z * CELLS.y + y) * CELLS.x * len(Probe):]
			for x in 0 ..< CELLS.x {
				probe := probe_light(&job.station, &job.directions, probe_position({x, y, z}))
				for light, lobe in probe {
					row[lobe * CELLS.x + x] = {f16(light.r), f16(light.g), f16(light.b), 1}
				}
			}
		}
		if z % 32 == 0 {
			fmt.println("slice", z, "/", CELLS.z)
		}
	}
}

@(private="file")
read :: proc(name: string) -> []byte {
	data, err := os.read_entire_file(name, context.allocator)
	if err != nil {
		fail("Cannot read", name, err)
	}
	return data
}

@(private="file")
fail :: proc(message: ..any) -> ! {
	fmt.eprintln(..message)
	os.exit(1)
}
