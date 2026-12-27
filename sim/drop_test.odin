#+build !js
package sim

import "core:math"
import "core:math/linalg"
import "core:testing"

import "../vending"

// From every slot, a drink of either kind falls out of the shaft, hits something, comes to rest on
// the floor behind the flap, and never leaves the tray or goes through its walls.
@(test)
every_drink_comes_to_rest_in_the_tray :: proc(t: ^testing.T) {
	for drink in ([?]vending.Drink{.Cola, .Coffee}) {
		for i in 0 ..< vending.ROWS * vending.COLUMNS {
			slot := vending.Slot{i / vending.COLUMNS, i % vending.COLUMNS}
			d := drop_from(slot, drink)
			hits := 0
			loudest: f64
			for !is_still(d) {
				knocks := drop_update(&d, 1. / 60, 0, true)
				hits += int(knocks.drink > .15)
				loudest = max(loudest, knocks.drink)
				for end in ([?]f64{-1, 1}) {
					rim := [2]f64{d.at.z - end * d.half * d.angles.y, d.at.y + end * d.half * d.angles.z}
					testing.expectf(t, depth(rim) > vending.DRINK_RADIUS - .003, "%v %v: %v deep in a wall", drink, slot, depth(rim))
				}
			}
			ends := vending.TRAY_ENDS
			testing.expectf(t, d.at.x - d.half >= ends[0] && d.at.x + d.half <= ends[1], "%v is beside the tray", slot)
			testing.expectf(t, d.age > .5 && d.age < 2, "%v %v took %v s", drink, slot, d.age)
			testing.expectf(t, hits >= 3 && loudest > .8 && loudest < 3.5, "%v %v: %v hits, up to %v", drink, slot, hits, loudest)
			testing.expectf(t, abs(d.at.y - .355) < .006 && abs(d.at.z - .42) < .006, "%v %v rests at %v", drink, slot, d.at)
			testing.expectf(t, abs(d.angles.y) < .03 && abs(d.angles.z) < .03, "%v %v rests askew: %v", drink, slot, d.angles)
			before := d
			for _ in 0 ..< 120 {
				_ = drop_update(&d, 1. / 60, 0, true)
			}
			testing.expectf(t, linalg.distance(before.at, d.at) < .002, "%v %v creeps from %v to %v", drink, slot, before.at, d.at)
			testing.expect(t, flap_rests(d))
		}
	}

	// To the nearest wall, along Z and Y.
	depth :: proc(at: [2]f64) -> f64 {
		nearest := math.INF_F64
		for from, i in vending.tray[:len(vending.tray) - 1] {
			to := vending.tray[i + 1]
			wall := to - from
			nearest = min(nearest, linalg.distance(at, from + wall * clamp(linalg.dot(at - from, wall) / linalg.dot(wall, wall), 0, 1)))
		}
		return nearest
	}
}

// It falls the same whatever the frame rate, and energy only gets lost.
@(test)
a_drop_does_not_depend_on_the_frame_rate :: proc(t: ^testing.T) {
	rest: [3][3]f64
	for rate, i in ([3]f64{30, 60, 240}) {
		d := drop_from({1, 3}, .Coffee)
		for _ in 0 ..< int(3 * rate) {
			_ = drop_update(&d, 1 / rate, 0, true)
		}
		rest[i] = d.at
	}
	testing.expectf(t, linalg.distance(rest[0], rest[1]) < .002 && linalg.distance(rest[1], rest[2]) < .002, "%v", rest)
}

@(test)
the_flap_swings_shut :: proc(t: ^testing.T) {
	d: Drop
	for i in 0 ..= 30 {
		_ = drop_update(&d, 1. / 60, f64(i) / 30, false)
	}
	testing.expect_value(t, d.flap, vending.FLAP_OPENS)
	shut := 0
	last := d.flap
	for _ in 0 ..< 120 {
		knocks := drop_update(&d, 1. / 60, 0, false)
		shut += int(knocks.flap > .1)
		testing.expect(t, d.flap >= 0 && abs(d.flap - last) < .5)
		last = d.flap
	}
	testing.expectf(t, shut >= 1 && flap_rests(d), "%v times, then %v %v", shut, d.flap, d.swing)
}

// At every machine the player steps up, bends down to where the drink lies, lifts the flap and
// has the drink in hand. Nothing about it jumps.
@(test)
drinks_are_fetched_from_the_tray :: proc(t: ^testing.T) {
	for m, machine in vending.machines {
		for mode in ([?]Mode{.First_Person, .Third_Person}) {
			world := new(World)
			defer free(world)
			world_init(world)
			world.input.fov = 61
			for world.chase.mode != mode {
				world_next_mode(world)
			}
			append(&world.obstacles, Obstacle{m.position.x, m.position.z, .464, .6185, vending.HEIGHT, m.position.y})
			p := &world.player
			at := vending.place_of(m, {.3, 0, 1.4})
			p.position, p.height = at.xz, at.y
			p.aim, p.yaw, p.facing = m.side * math.PI / 2, m.side * math.PI / 2, m.side * math.PI / 2
			w := &world.purchase
			w.stage, w.machine, w.slot, w.held = .Paid, machine, {1, 4}, {.Coffee, 1}
			opened, bent: f64
			lens: [3]f64
			last: Carried
			for frame in 0 ..< 60 * 5 {
				world_update(world, 1. / 60, f64(frame) / 60)
				o := &world.output
				now := [3]f64{o.camera_x, o.camera_y, o.camera_z}
				if frame > 60 {
					testing.expectf(t, linalg.distance(lens, now) < .06, "%v: the lens moved %v at %v", mode, linalg.distance(lens, now), frame)
				}
				lens = now
				c := o.carried.? or_else {}
				if last.loose == 1 && c.loose < 1 {
					middle := vending.place_of(m, w.drop.at)
					testing.expectf(t, linalg.distance(middle.xz, p.position) < .6, "%v from it", linalg.distance(middle.xz, p.position))
					testing.expect(t, o.crouch > .9 && o.hands.reaching > .8 && o.flap.?.angle > .8)
				}
				testing.expect(t, abs(c.loose - last.loose) < .15 || last.loose == 0)
				if flap, ok := o.flap.?; ok {
					opened = max(opened, flap.angle)
				}
				bent = max(bent, o.crouch)
				last = c
			}
			o := &world.output
			testing.expectf(t, o.can_drink && opened == vending.FLAP_OPENS && bent > .9, "machine %v, %v: %v %v", machine, mode, opened, bent)
			testing.expect(t, o.flap == nil && o.crouch < .01 && !w.fetch.is_on)
		}
	}
}

// Whoever wants to leave can, and finds the drink where it was.
@(test)
the_way_to_the_tray_can_be_left :: proc(t: ^testing.T) {
	world := new(World)
	defer free(world)
	world_init(world)
	at := vending.place_of(vending.machines[0], {0, 0, 1.4})
	world.player.position = at.xz
	world.purchase.stage, world.purchase.held = .Paid, {.Coffee, 1}
	for frame in 0 ..< 60 * 4 {
		world.input.forward = -1 if frame > 45 else 0
		world.player.held_yaw = math.PI / 2
		world_update(world, 1. / 60, 0)
	}
	testing.expect(t, !world.purchase.fetch.is_on && world.player.position.x > 2.3)
	c := world.output.carried.?
	testing.expect(t, c.loose == 1 && is_still(world.purchase.drop))
}
