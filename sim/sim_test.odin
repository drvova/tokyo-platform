#+build !js
package sim

import "core:math"
import "core:math/linalg"
import "core:testing"

import "../benches"
import "../restroom"
import "../stairs"
import "../vending"

@(private = "file")
FRAME :: 1.0 / 60

@(test)
crossing_runs_once_and_ends_in_the_future :: proc(t: ^testing.T) {
	timeline: Timeline
	timeline_init(&timeline)
	timeline_restart(&timeline)
	crossings := 0
	for _ in 0 ..< 60 * 60 {
		before := timeline.seconds
		timeline_advance(&timeline, FRAME, 0, false)
		crossings += int(before < 0 && timeline.seconds >= 0)
		testing.expect(t, timeline.rate >= 0 && timeline.night >= 0 && timeline.night <= 1)
	}
	testing.expect_value(t, crossings, 1)
	testing.expect_value(t, timeline.age, 1)
	testing.expect_value(t, timeline.seconds, -1)
}

@(test)
long_pauses_count_as_one_step :: proc(t: ^testing.T) {
	timeline: Timeline
	timeline_init(&timeline)
	testing.expect_value(t, timeline_tick(&timeline, 5000), 0)
	testing.expect(t, abs(timeline_tick(&timeline, 5020) - 0.02) < 1e-12)
	testing.expect_value(t, timeline_tick(&timeline, 90000), 0.072)
	testing.expect_value(t, timeline_tick(&timeline, 80000), 0)
	testing.expect(t, abs(timeline.time - 0.092) < 1e-12)
}

@(test)
dust_and_train_stop_in_the_crossing :: proc(t: ^testing.T) {
	timeline: Timeline
	timeline_init(&timeline)
	testing.expect(t, abs(timeline.nose + 76.05) < 1e-9)
	timeline_restart(&timeline)
	timeline.seconds = 5
	timeline_advance(&timeline, FRAME, 0, false)
	testing.expect_value(t, timeline.train_speed, 0)
	testing.expect_value(t, timeline.dust_time, 0)
	timeline.running = false
	timeline_advance(&timeline, FRAME, 0, false)
	testing.expect_value(t, timeline.dust_time, FRAME)
	timeline.rail_seconds = HEADWAY
	testing.expect(t, abs(train_nose(timeline.rail_seconds) + 76.05) < 1e-9)
}

@(test)
travelling_by_hand_prevents_the_crossing :: proc(t: ^testing.T) {
	timeline: Timeline
	timeline_init(&timeline)
	timeline_restart(&timeline)
	timeline_travel(&timeline)
	timeline_travel(&timeline)
	for _ in 0 ..< 60 * 30 {
		timeline_advance(&timeline, FRAME, 0, false)
		testing.expect_value(t, timeline.seconds, -1)
	}
	testing.expect_value(t, timeline.age, 0)
}

@(test)
player_stays_out_of_obstacles :: proc(t: ^testing.T) {
	world := new(World)
	defer free(world)
	world_init(world)
	box := Obstacle{x = 2.36, z = 7, w = 0.4, d = 0.4, height = 2}
	append(&world.obstacles, box)
	world.input = {forward = 1, fov = 61, run = true}
	for frame in 0 ..< 60 * 40 {
		world_update(world, FRAME, f64(frame) * FRAME)
		p := world.player.position
		testing.expect(t, abs(p.x) <= 3.4330001 && abs(p.y) <= 53.3400001)
		gap := math.hypot(max(0, abs(p.x - box.x) - box.w), max(0, abs(p.y - box.z) - box.d))
		testing.expect(t, gap >= PLAYER_RADIUS - 1e-9)
	}
}

// A camera arm must never end beyond the first wall it meets.
@(test)
camera_stops_at_walls :: proc(t: ^testing.T) {
	wall := []Obstacle{{x = 0, z = -2, w = 3, d = 0.5, height = 4}}
	towards := Ray{{0, 1, 0}, {0, 0, -1}}
	away := Ray{{0, 1, 0}, {0, 0, 1}}
	testing.expect(t, abs(available_distance(wall, towards, 4) - (1.5 - 0.09)) < 1e-12)
	testing.expect(t, available_distance(wall, away, 4) > 50)
}

// The ray has to come down where the ground is, whichever part of it that is.
@(test)
camera_stays_above_the_stairs :: proc(t: ^testing.T) {
	CLEARANCE :: 0.18
	hits := 0
	for i in 0 ..< 360 {
		sin, cos := math.sincos(f64(i) * math.PI / 180)
		for z := -10.0; z > -30; z -= 1.7 {
			ray := Ray{{0, stairs.slope(z) + 1.2, z}, {0, sin, cos}}
			distance := ray_stairs(ray, CLEARANCE)
			for step in 0 ..< 400 {
				at := ray.origin + ray.direction * (f64(step) * 0.05)
				is_clear := at.y > stairs.slope(at.z) + CLEARANCE - 1e-9
				if f64(step) * 0.05 < distance - 1e-6 {
					testing.expect(t, is_clear)
				}
			}
			if distance < 1000 {
				at := ray.origin + ray.direction * distance
				testing.expect(t, abs(at.y - stairs.slope(at.z) - CLEARANCE) < 1e-9)
				hits += 1
			}
		}
	}
	testing.expect(t, hits > 1000)
}

// The rooms next to the stairs are level, also for those who look in from the concourse.
@(test)
camera_looks_into_the_toilets :: proc(t: ^testing.T) {
	CLEARANCE :: 0.18
	EYES :: stairs.FLOOR + 1.2
	level := [3]f64{0, 0, 1}
	for origin in ([?][3]f64{{2.8, EYES, stairs.BOTTOM + 3}, {-2.8, EYES, stairs.BOTTOM + 3}, {1.8, EYES, stairs.BOTTOM - 1}}) {
		testing.expect_value(t, ray_stairs({origin, level}, CLEARANCE), math.INF_F64)
		sin, cos := math.sincos(0.5)
		distance := ray_stairs({origin, {0, -sin, cos}}, CLEARANCE)
		testing.expect(t, abs(origin.y - sin * distance - stairs.FLOOR - CLEARANCE) < 1e-9)
	}
	// Up the stairs, those rise into its way.
	testing.expect(t, ray_stairs({{0, EYES, stairs.BOTTOM - 1}, level}, CLEARANCE) < 4)
	testing.expect_value(t, ground({2.6, stairs.BOTTOM + 3}, stairs.FLOOR), stairs.FLOOR)
	testing.expect_value(t, ground({2.6, stairs.BOTTOM + 3}, 0), 0)
}

@(test)
half_turn_settles_without_overshoot :: proc(t: ^testing.T) {
	steps: Step_Cycle
	steps_init(&steps)
	remaining := 3.0
	for _ in 0 ..< 60 * 3 {
		remaining -= steps_steer(&steps, FRAME, remaining)
		testing.expect(t, remaining > -1e-6)
	}
	testing.expect(t, abs(remaining) < 1e-6)
}

@(test)
keys_and_stick_add_up :: proc(t: ^testing.T) {
	world := new(World)
	defer free(world)
	world_init(world)
	for key in ([?]Key{.W, .D, .Left, .C}) {
		testing.expect_value(t, key_press(world, key), Action.Hold)
	}
	testing.expect_value(t, controls_read(world.controls, 61), Input{strafe = 1, forward = 1, look_x = -1, fov = 61, crouch = true})
	_ = key_press(world, .S)
	key_release(world, .C)
	testing.expect_value(t, controls_read(world.controls, 61), Input{strafe = 1, look_x = -1, fov = 61})
	testing.expect(t, stick_press(&world.controls, 7))
	testing.expect(t, !stick_press(&world.controls, 8), "one finger at a time")
	_ = stick_move(&world.controls, {0, -3})
	testing.expect_value(t, controls_read(world.controls, 61), Input{strafe = 1, forward = 1, look_x = -1, fov = 61, run = true})
}

@(test)
stick_has_a_dead_zone_and_a_rim :: proc(t: ^testing.T) {
	c: Controls
	testing.expect_value(t, stick_move(&c, {0.05, 0.05}), [2]f64{0.05, 0.05})
	testing.expect_value(t, c.stick, 0)
	knob := stick_move(&c, {3, 4})
	testing.expect(t, abs(knob.x - 0.6) < 1e-12 && abs(knob.y - 0.8) < 1e-12)
	testing.expect(t, abs(c.stick.x - 0.6) < 1e-12 && abs(c.stick.y + 0.8) < 1e-12)
	_ = stick_move(&c, {0.54, 0})
	testing.expect(t, abs(c.stick.x - 0.5) < 1e-12)
}

@(test)
only_movement_carries_into_streaming :: proc(t: ^testing.T) {
	world := new(World)
	defer free(world)
	world_init(world)
	held := bit_set[Key]{.W, .Shift_Left, .C, .Up}
	for key in held {
		_ = key_press(world, key)
	}
	world_next_mode(world)
	testing.expect_value(t, world.controls.held, held)
	world_next_mode(world)
	testing.expect(t, world.output.stream)
	testing.expect_value(t, world.controls.held, bit_set[Key]{.W, .Shift_Left})
	testing.expect(t, world.player.held_yaw != nil)
	testing.expect_value(t, key_press(world, .C), Action.Ignore)
	testing.expect_value(t, key_press(world, .R), Action.Ignore)
	testing.expect_value(t, key_press(world, .N), Action.Center_Face)
	key_release(world, .W)
	testing.expect(t, world.player.held_yaw == nil)
}

@(test)
one_pointer_looks_around :: proc(t: ^testing.T) {
	world := new(World)
	defer free(world)
	world_init(world)
	testing.expect_value(t, pointer_press(world, 1, .Mouse, false, 0), Reactions{})
	testing.expect_value(t, pointer_press(world, 1, .Mouse, true, 0), Reactions{.Begin, .Focus, .Lock})
	testing.expect_value(t, pointer_press(world, 2, .Touch, true, {10, 10}), Reactions{.Begin, .Capture})
	testing.expect_value(t, pointer_press(world, 3, .Touch, true, 0), Reactions{.Begin})
	aim := world.player.aim
	pointer_move(world, 3, {50, 50}, 400)
	testing.expect_value(t, world.player.aim, aim)
	pointer_move(world, 2, {20, 10}, 400)
	testing.expect(t, abs(world.player.aim - (aim - 14.5 * SENSITIVITY)) < 1e-12)
	testing.expect_value(t, controls_drop_pointers(&world.controls), 2)
	testing.expect_value(t, controls_drop_pointers(&world.controls), -1)
}

// Somebody who stands before the first machine, or `aside` of it, and looks at one of its drinks.
@(private = "file")
customer :: proc(aside := 0.0, machine := 0, slot := vending.Slot{1, 7}) -> ^World {
	world := new(World)
	world_init(world)
	world.input.fov = 61
	look_at(world, machine, slot, aside)
	return world
}

@(private = "file")
look_at :: proc(world: ^World, machine: int, slot: vending.Slot, aside := 0.0) {
	m := vending.machines[machine]
	across := (f64(slot.column) - 5.5) * vending.PITCH
	up := vending.SHELF_BOTTOM + f64(slot.row) * vending.SHELF_RISE + .08
	p := &world.player
	at := vending.place_of(m, {across + aside, 0, 1.3})
	p.position, p.height = at.xz, at.y
	target := vending.place_of(m, {across, up, vending.FRONT})
	world_update(world, 0, 0)
	lens := [3]f64{world.output.camera_x, world.output.camera_y, world.output.camera_z}
	to := target - lens
	p.aim = math.atan2(-to.x, -to.z)
	// The lens looks a little higher than the player.
	p.tilt = math.atan2(to.y, math.hypot(to.x, to.z)) - (world.output.camera_pitch - p.pitch)
	p.yaw, p.pitch = p.aim, p.tilt
	world_update(world, 0, 0)
}

// Pass `seconds` and count the sounds.
@(private = "file")
wait :: proc(world: ^World, seconds: f64) -> (heard: [Drink_Sound]int) {
	for frame in 0 ..< int(seconds * 60) {
		world_update(world, FRAME, f64(frame) * FRAME)
		for sound in world.output.drink_sounds {
			heard[sound] += 1
		}
	}
	return
}

@(test)
every_drink_is_offered_where_it_stands :: proc(t: ^testing.T) {
	for m, i in vending.machines {
		for row in 0 ..< vending.ROWS {
			for column in 0 ..< vending.COLUMNS {
				slot := vending.Slot{row, column}
				world := customer(.2, i, slot)
				defer free(world)
				expected := vending.Offer{.Sale, vending.stocked(m, slot), vending.price(slot)}
				testing.expectf(t, world.output.offer == expected, "machine %v, %v: %v", i, slot, world.output.offer)
			}
		}
	}
}

@(test)
nothing_is_offered_from_elsewhere :: proc(t: ^testing.T) {
	world := customer()
	defer free(world)
	expect_none :: proc(t: ^testing.T, world: ^World, why: string, loc := #caller_location) {
		world_update(world, 0, 0)
		testing.expect(t, world.output.offer == nil, why, loc = loc)
		world_use(world)
		world_drink(world)
		testing.expect(t, world.purchase.stage == .None && world.purchase.card == vending.FIRST_BALANCE, why, loc = loc)
	}
	testing.expect(t, world.output.offer != nil)
	world.player.position.x += 2
	expect_none(t, world, "too far away")
	world.player.position.x -= 2
	world.player.aim += math.PI
	world.player.yaw += math.PI
	expect_none(t, world, "looking away")
	look_at(world, 0, {1, 7})
	world.timeline.age, world.timeline.future = 1, true
	expect_none(t, world, "a ruin")
}

@(test)
a_drink_is_bought_once_and_drunk_once :: proc(t: ^testing.T) {
	world := customer()
	defer free(world)
	bought := world.output.offer.?
	testing.expect_value(t, key_press(world, .E), Action.Use)
	testing.expect_value(t, key_press(world, .Q), Action.Drink)
	world_use(world)
	world_use(world) // Impatient.
	heard := wait(world, .4)
	testing.expect(t, world.output.carried == nil, "it is still in the rack")
	heard += wait(world, .8)
	testing.expect_value(t, heard, #partial [Drink_Sound]int{.Paid = 1, .Released = 1, .Opened = 0, .Gulped = 0})
	testing.expect(t, world.output.offer == nil && !world.output.can_drink)
	testing.expect_value(t, world.output.carried.?.loose, 1)
	testing.expect_value(t, world.output.card, vending.FIRST_BALANCE - bought.price)
	_ = wait(world, 2.3)
	testing.expect_value(t, world.output.carried.?, Carried{drink = bought.drink, left = 1})
	testing.expect_value(t, world.output.hands.raised, 1)
	testing.expect(t, world.output.can_drink)

	// It comes along, also into 2126.
	world.player.position = {2, 20}
	world.timeline.age, world.timeline.future = 1, true
	_ = wait(world, 1)
	testing.expect(t, world.output.can_drink)
	// The seal of a bottle breaks once, and its cap goes back on until it is empty.
	testing.expect(t, bought.drink not_in vending.CANS)
	for serving in 1 ..= SERVINGS {
		world_drink(world)
		heard = wait(world, 6.5)
		testing.expect_value(t, heard, #partial [Drink_Sound]int{.Paid = 0, .Released = 0, .Opened = int(serving == 1), .Gulped = 3})
		if serving < SERVINGS {
			c := world.output.carried.?
			testing.expect(t, abs(c.left - (1 - f64(serving) / SERVINGS)) < 1e-9 && c.turned == 0 && c.uncapped == 0)
			testing.expect(t, world.output.can_drink)
		}
	}
	testing.expect(t, world.output.carried == nil && !world.output.can_drink)
}

@(test)
a_drink_waits_in_the_tray :: proc(t: ^testing.T) {
	world := customer()
	defer free(world)
	world_use(world)
	at := world.player.position
	world.player.position.y += 5
	heard := wait(world, 6)
	testing.expect_value(t, heard[.Released], 1)
	testing.expect_value(t, world.output.carried.?.loose, 1)
	testing.expect_value(t, world.output.crouch, 0)
	world.player.position = at
	_ = wait(world, 2.5)
	testing.expect(t, world.output.can_drink)
	world_restart(world)
	_ = wait(world, .1)
	testing.expect(t, world.output.carried == nil)
	testing.expect_value(t, world.output.card, vending.FIRST_BALANCE)
}

// The last one in is the first one out, and none is lost.
@(test)
more_drinks_go_into_the_bag :: proc(t: ^testing.T) {
	world := customer()
	defer free(world)
	world.purchase.card = vending.MOST_BALANCE
	bought: [5]vending.Drink
	for &drink, i in bought {
		look_at(world, 0, {1, i})
		drink = world.output.offer.?.drink
		world_use(world)
		_ = wait(world, 4)
		testing.expect(t, world.output.can_drink)
		testing.expect_value(t, world.output.carried.?.drink, drink)
	}
	card := world.output.card
	testing.expect_value(t, world.output.offer.?.kind, type_of(vending.Offer{}.kind).Bag_Full)
	world_use(world)
	_ = wait(world, .1)
	testing.expect_value(t, world.output.card, card)
	#reverse for drink in bought {
		testing.expect_value(t, world.output.carried.?.drink, drink)
		for world.output.carried != nil && world.output.carried.?.drink == drink {
			world_drink(world)
			_ = wait(world, 1)
		}
		_ = wait(world, .6)
	}
	testing.expect(t, world.output.carried == nil)
}

@(test)
the_card_pays_until_it_is_empty :: proc(t: ^testing.T) {
	world := customer()
	defer free(world)
	world.purchase.card = 100
	world_update(world, 0, 0)
	testing.expect_value(t, world.output.offer.?.kind, type_of(vending.Offer{}.kind).Too_Dear)
	world_use(world)
	testing.expect_value(t, world.purchase.card, 100)
	// The machine says so.
	aimed := world.output.button.?
	testing.expect_value(t, wait(world, .4), #partial [Drink_Sound]int{.Refused = 1})
	pressed := world.output.button.?
	testing.expect(t, pressed.is_refused && pressed.pressed > .9 && aimed.pressed == 0 && pressed.at == aimed.at)
	_ = wait(world, 1)
	testing.expect_value(t, world.output.button.?, aimed)
	testing.expect(t, world.output.offer != nil && world.output.carried == nil)

	for m in vending.ticket_machines {
		p := &world.player
		at := vending.place_of(m, {0, 0, 1.2})
		p.position, p.height = at.xz, at.y
		p.yaw, p.aim, p.pitch, p.tilt = m.side * math.PI / 2, m.side * math.PI / 2, -.2, -.2
		world_update(world, 0, 0)
		testing.expect_value(t, world.output.offer.?, vending.Offer{kind = .Top_Up, price = vending.TOP_UP})
		before := world.purchase.card
		world_use(world)
		heard := wait(world, 1.5)
		testing.expect_value(t, heard[.Paid], 1)
		testing.expect_value(t, world.output.card, before + vending.TOP_UP)
	}
	world.purchase.card = vending.MOST_BALANCE - vending.TOP_UP + 1
	world_update(world, 0, 0)
	testing.expect(t, world.output.offer == nil, "the card is full")
}

@(test)
streaming_players_can_buy_and_drink :: proc(t: ^testing.T) {
	world := customer()
	defer free(world)
	world.player.facing = world.player.yaw
	for world.chase.mode != .Stream {
		world_next_mode(world)
	}
	_ = wait(world, 2)
	testing.expect(t, world.output.stream)
	offer, ok := world.output.offer.?
	testing.expect(t, ok && offer.kind == .Sale)
	testing.expect_value(t, key_press(world, .E), Action.Use)
	world_use(world)
	_ = wait(world, 3.5)
	testing.expect_value(t, world.output.carried.?.drink, offer.drink)
	testing.expect(t, world.output.can_drink)
	world_drink(world)
	testing.expect_value(t, wait(world, 6.5)[.Gulped], 3)
}

// Shares must not jump from one frame to the next, or the hands would.
@(test)
hands_move_smoothly :: proc(t: ^testing.T) {
	world := customer()
	defer free(world)
	world_use(world)
	last: Hands
	last_carried: Maybe(Carried)
	emptied := 0
	for frame in 0 ..< 60 * 45 {
		if world.purchase.stage == .Held {
			if emptied == 0 && world.purchase.bagged == 0 {
				world_use(world)
			}
			if world.purchase.bagged > 0 || emptied > 0 {
				world_drink(world)
			}
		}
		had := world.output.carried != nil
		world_update(world, FRAME, f64(frame) * FRAME)
		now := world.output.hands
		if had && world.output.carried == nil {
			emptied += 1
			testing.expect(t, now.raised + now.reaching < .06, "dropped it")
		}
		for change in ([?]f64{
			now.raised - last.raised, now.sipping - last.sipping, now.reaching - last.reaching,
			now.touching - last.touching, now.opening - last.opening,
		}) {
			testing.expectf(t, abs(change) < .09, "%v to %v at %v", last, now, frame)
		}
		testing.expectf(t, abs(now.twist - last.twist) < .3 || max(now.opening, last.opening) < .06, "%v to %v at %v", last, now, frame)
		if c, ok := world.output.carried.?; ok {
			if l, was := last_carried.?; was && l.drink == c.drink && c.left <= l.left {
				testing.expectf(t, l.left - c.left < .02 && abs(c.turned - l.turned) < .1 && abs(c.uncapped - l.uncapped) < .25, "%v to %v", l, c)
			}
			// It only turns in closed fingers, and never comes off before it is all unscrewed.
			testing.expect(t, c.uncapped == 0 || c.turned == 1)
			if l, was := last_carried.?; was && l.turned != c.turned {
				testing.expectf(t, max(now.gripping, last.gripping) > .9 && now.opening > .99, "%v turns %v", now, c)
			}
		}
		last, last_carried = now, world.output.carried
	}
	testing.expect(t, emptied >= 2 && world.purchase.stage == .None)
}

// It stays open, and is empty before it is thrown away.
@(test)
a_can_is_torn_open_before_it_is_drunk :: proc(t: ^testing.T) {
	world := customer()
	defer free(world)
	world.purchase.stage, world.purchase.held = .Held, {.Black_Coffee, 1}
	world_update(world, 0, 0)
	world_drink(world)
	last := Carried{drink = .Black_Coffee, left = 1}
	highest: f64
	opened, gulped: int
	for frame in 0 ..< 5 * 60 {
		world_update(world, FRAME, f64(frame) * FRAME)
		opened += int(.Opened in world.output.drink_sounds)
		gulped += int(.Gulped in world.output.drink_sounds)
		c := world.output.carried.? or_break
		h := world.output.hands
		testing.expect(t, c.torn >= last.torn && c.left <= last.left && c.uncapped == 0)
		testing.expect(t, c.lifted == 0 || h.opening == 1, "the finger is on the tab while it moves")
		testing.expect(t, c.torn == last.torn || c.lifted > 0, "only the tab opens it")
		testing.expect(t, c.left == last.left || c.torn == 1 && h.opening == 0 && h.sipping > .99)
		highest = max(highest, c.lifted)
		last = c
	}
	testing.expect(t, highest > .99 && last.left == 0 && last.torn == 1)
	testing.expect_value(t, [2]int{opened, gulped}, [2]int{1, 3})
	testing.expect(t, world.output.carried == nil)
}

// Somebody before a seat who looks at it.
@(private = "file")
visitor :: proc(seat: benches.Seat, mode := Mode.First_Person) -> ^World {
	world := new(World)
	world_init(world)
	world.input.fov = 61
	for z in benches.places {
		length := benches.SEATS * benches.PITCH + .11
		append(&world.obstacles, Obstacle{0, z, benches.HALF_DEPTH, length / 2, benches.HEIGHT, 0})
	}
	p := &world.player
	front := benches.front_of(seat)
	p.position = front + {seat.side * .35, .2}
	low, high := benches.room_of(seat)
	middle := (low + high) / 2
	p.aim = math.atan2(p.position.x - middle.x, p.position.y - middle.z)
	p.tilt = -math.atan2(EYE_HEIGHT - middle.y, math.hypot(p.position.x - middle.x, p.position.y - middle.z)) - .134
	p.yaw, p.pitch, p.facing = p.aim, p.tilt, p.aim
	world.chase.mode = mode
	publish_mode(world)
	chase_restart(&world.chase)
	world_update(world, 0, 0)
	return world
}

@(test)
every_seat_can_be_sat_on_and_left :: proc(t: ^testing.T) {
	for _, bench in benches.places {
		for i in 0 ..< 2 * benches.SEATS {
			seat := benches.Seat{bench, i / 2, 1 if i % 2 == 1 else -1}
			world := visitor(seat)
			defer free(world)
			found, offer := seat_aim(world)
			testing.expectf(t, offer == .Sit && found == seat && world.output.seat_offer == .Sit, "%v: %v %v", seat, offer, found)
			// The key that brought them here may still be down.
			world.input.forward = 1
			world_use(world)
			_ = wait(world, .2)
			world.input.forward = 0
			eyes := world.output.camera_y
			_ = wait(world, 2.6)
			testing.expectf(t, world.sitting.stage == .Seated && world.output.seat_offer == .Rise, "%v: %v", seat, world.sitting)
			testing.expect(t, abs(eyes - world.output.camera_y - SEATED_DROP) < .02)
			low, high := benches.room_of(seat)
			testing.expect(t, world.output.camera_x > low.x && world.output.camera_x < high.x && abs(world.output.camera_z - (low.z + high.z) / 2) < .05)
			// They look out from it.
			testing.expect(t, -math.sin(world.output.camera_yaw) * seat.side > .99)
			if i % 2 == 0 {
				world_use(world)
			} else {
				world.input.strafe = 1
			}
			_ = wait(world, 1.5)
			world.input.strafe = 0
			p := world.player.position
			testing.expectf(t, world.sitting.stage == .None && world.output.seated == 0, "%v: %v", seat, world.sitting)
			testing.expect(t, constrain(world.obstacles[:], p, 0) == p && seat.side * p.x > benches.HALF_DEPTH)
		}
	}
}

@(test)
seats_are_only_for_whoever_can_use_them :: proc(t: ^testing.T) {
	seat := benches.Seat{0, 2, -1}
	testing.expect(t, benches.is_missing(seat))
	world := visitor(seat)
	defer free(world)
	world_use(world)
	_ = wait(world, 3)
	testing.expect_value(t, world.output.seated, 1)
	testing.expect(t, purchase_offers_nothing(world))
	// It is gone a hundred years later.
	world.timeline.age, world.timeline.future = 1, true
	_ = wait(world, 1)
	testing.expect_value(t, world.output.seated, 0)
	testing.expect(t, world.output.seat_offer != .Rise)
	aim, offer := seat_aim(world)
	testing.expect(t, offer == .None || !benches.is_missing(aim))

	// Something in the way ends it.
	other := visitor({2, 2, 1})
	defer free(other)
	// A drink that they left in a tray does not.
	other.purchase.stage = .Paid
	front := benches.front_of({2, 2, 1})
	append(&other.obstacles, Obstacle{front.x, front.y, .1, .1, 2, 0})
	world_use(other)
	testing.expect(t, other.sitting.stage == .Coming)
	_ = wait(other, 3.2)
	testing.expect(t, other.sitting.stage == .None && other.output.seated == 0)

	purchase_offers_nothing :: proc(w: ^World) -> bool {
		_, ok := purchase_aim(w)
		return !ok
	}
}

// Nothing about it may jump, whatever the view.
@(test)
sitting_down_is_smooth :: proc(t: ^testing.T) {
	for mode in Mode {
		world := visitor({3, 1, 1}, mode)
		defer free(world)
		world_use(world)
		if mode == .Stream {
			w := world
			w.sitting = {seat = {3, 1, 1}}
			sit_stage(&w.sitting, .Coming)
		}
		lens: [3]f64
		facing, seated: f64
		for frame in 0 ..< 60 * 5 {
			if frame == 200 {
				world_use(world)
			}
			world_update(world, FRAME, f64(frame) * FRAME)
			o := &world.output
			now := [3]f64{o.camera_x, o.camera_y, o.camera_z}
			if frame > 0 {
				step := now - lens
				moved := math.sqrt(step.x * step.x + step.y * step.y + step.z * step.z)
				testing.expectf(t, moved < .07, "%v moved %v at %v", mode, moved, frame)
				testing.expectf(t, abs(o.facing - facing) < .12 && abs(o.seated - seated) < .05, "%v at %v", mode, frame)
			}
			if frame == 199 {
				testing.expectf(t, o.seated == 1, "%v: %v", mode, world.sitting)
			}
			lens, facing, seated = now, o.facing, o.seated
		}
		testing.expect(t, world.sitting.stage == .None)
	}
}

// Somebody before a bench or at `at` on the platform, with drinks in hand and in the bag, who
// looks at `target`.
@(private = "file")
look_down_at :: proc(world: ^World, at: [2]f64, target: [3]f64) {
	p := &world.player
	p.position = at
	// The lens moves as well.
	for _ in 0 ..< 30 {
		world_update(world, 0, 0)
		lens, _ := sight(world)
		to := target - lens
		steepness := math.atan2(to.y, math.hypot(to.x, to.z))
		p.aim = math.atan2(-to.x, -to.z)
		if world.output.stream {
			p.facing, p.tilt = p.aim, steepness
		} else {
			p.tilt = steepness - (world.output.camera_pitch - p.pitch)
		}
		p.yaw, p.pitch = p.aim, p.tilt
	}
	world_update(world, 0, 0)
}

@(private = "file")
stock_up :: proc(world: ^World) {
	p := &world.purchase
	p.stage, p.held = .Held, {.Cola, 2}
	p.bag[0], p.bagged = {.Coffee, 1}, 1
}

@(test)
what_is_left_in_2026_is_found_in_2126 :: proc(t: ^testing.T) {
	OPEN_GROUND :: [3]f64{2, 0, 10}
	for mode in Mode {
		for seat in ([?]Maybe(benches.Seat){benches.Seat{3, 1, 1}, benches.Seat{2, 4, -1}, nil}) {
			at, from := OPEN_GROUND, OPEN_GROUND.xz + {.4, .8}
			s, is_on_bench := seat.?
			if is_on_bench {
				at, from = benches.cushion_of(s), benches.front_of(s) + {s.side * .35, .1}
			}
			world := visitor(s if is_on_bench else {3, 1, 1}, mode)
			defer free(world)
			world_update(world, 0, 0)
			testing.expect_value(t, world.output.keep, vending.Keep{})
			stock_up(world)
			look_down_at(world, from, at)
			testing.expectf(t, world.output.keep == {.Leave, .Cola}, "%v %v: %v", mode, seat, world.output.keep)
			testing.expect_value(t, key_press(world, .G), Action.Keep)
			world_keep(world)
			world_keep(world) // Impatient.
			_ = wait(world, 4.5)
			testing.expect_value(t, len(world.output.kept), 1)
			k := world.output.kept[0]
			testing.expectf(t, k.drink == .Cola && linalg.distance(k.then.at, at) < .02, "%v %v: %v", mode, seat, k)
			testing.expect_value(t, k.left, 2. / SERVINGS)
			// The next one is in hand by now.
			testing.expect_value(t, world.output.carried.?.drink, vending.Drink.Coffee)
			testing.expect(t, world.output.can_drink)

			world.timeline.age, world.timeline.future = 1, true
			look_down_at(world, from, k.late.at)
			testing.expect_value(t, world.output.keep, vending.Keep{.Found, .Cola})
			world_keep(world)
			_ = wait(world, 1)
			testing.expect_value(t, len(world.kept), 1)
			// It is still on its seat, or has fallen over where that is gone.
			stands := is_on_bench && !benches.is_missing(s)
			testing.expect_value(t, k.late == k.then, stands)
			top := linalg.quaternion_mul_vector3(k.late.turn, [3]f64{0, 1, 0}).y
			testing.expect(t, top > .98 if stands else abs(top) < 1e-9)

			// Whoever takes it back does not find it.
			world.timeline.age, world.timeline.future = 0, false
			look_down_at(world, from, at + {0, .06, 0})
			testing.expect_value(t, world.output.keep, vending.Keep{.Take, .Cola})
			if is_on_bench {
				testing.expect(t, world.output.seat_offer != .Sit || seat_aimed(world) != s, "somebody would sit on it")
			}
			world_keep(world)
			_ = wait(world, 4.5)
			testing.expect_value(t, world.output.carried.?, Carried{drink = .Cola, left = 2. / SERVINGS})
			testing.expect(t, world.output.can_drink && world.purchase.bagged == 1)
			testing.expect(t, len(world.kept) == 0 && len(world.output.kept) == 0)
		}
	}
}

@(private = "file")
seat_aimed :: proc(world: ^World) -> benches.Seat {
	seat, _ := seat_aim(world)
	return seat
}

@(test)
what_was_just_left_can_be_taken_back :: proc(t: ^testing.T) {
	for mode in ([?]Mode{.First_Person, .Third_Person}) {
		for seat in ([?]Maybe(benches.Seat){benches.Seat{3, 1, 1}, benches.Seat{2, 4, -1}, nil}) {
			at, from := [3]f64{2, 0, 10}, [2]f64{2.4, 10.8}
			if s, ok := seat.?; ok {
				at, from = benches.cushion_of(s), benches.front_of(s) + {s.side * .35, .1}
			}
			world := visitor({3, 1, 1}, mode)
			defer free(world)
			world.purchase.stage, world.purchase.held = .Held, {.Cola, 2}
			look_down_at(world, from, at)
			world_keep(world)
			_ = wait(world, 4)
			testing.expectf(t, world.output.keep == {.Take, .Cola}, "%v %v: %v", mode, seat, world.output.keep)
			world_keep(world)
			_ = wait(world, 4)
			testing.expect(t, len(world.kept) == 0 && world.purchase.stage == .Held)
		}
	}
}

@(test)
whoever_walks_away_keeps_their_drink :: proc(t: ^testing.T) {
	world := visitor({3, 1, 1})
	defer free(world)
	stock_up(world)
	look_down_at(world, {2.4, 11}, {2, 0, 10})
	for _ in 0 ..< 2 {
		// Neither leaving it nor taking it up goes on.
		before := len(world.kept)
		held := world.purchase.held
		world_keep(world)
		testing.expect(t, world.purchase.stage == .Left || world.purchase.stage == .Taken)
		_ = wait(world, .2)
		world.input.strafe = 1
		_ = wait(world, 1.5)
		world.input.strafe = 0
		testing.expect(t, world.purchase.stage == .Held && world.purchase.held == held && world.purchase.bagged == 1)
		testing.expect_value(t, len(world.kept), before)
		look_down_at(world, {2.4, 11}, {2, 0, 10})
		if before == 0 {
			world_keep(world)
			_ = wait(world, 4)
			testing.expect_value(t, len(world.kept), 1)
			stock_up(world)
			look_down_at(world, {2.4, 11}, {2, .06, 10})
		}
	}
	world_restart(world)
	_ = wait(world, .1)
	testing.expect_value(t, len(world.output.kept), 0)
}

@(test)
drinks_are_only_left_where_there_is_room :: proc(t: ^testing.T) {
	world := visitor({3, 1, 1})
	defer free(world)
	stock_up(world)
	expect_none :: proc(t: ^testing.T, world: ^World, why: string, loc := #caller_location) {
		testing.expect(t, world.output.keep == {}, why, loc = loc)
		world_keep(world)
		testing.expect(t, world.purchase.stage == .Held, why, loc = loc)
	}
	look_down_at(world, {2.4, 14}, {2, 0, 10})
	expect_none(t, world, "too far away")
	look_down_at(world, {1.3, -13}, {.6, 0, -13.2})
	expect_none(t, world, "down the stairs")
	look_down_at(world, {2.4, 0}, {4.2, 0, 0})
	expect_none(t, world, "onto the track")
	look_down_at(world, benches.front_of(benches.NEWSPAPER) + {.3, 0}, benches.cushion_of(benches.NEWSPAPER))
	expect_none(t, world, "on the newspaper")
	for i in 0 ..< vending.MOST_KEPT {
		append(&world.kept, Kept{{.Water, 1}, {2, 0, 20 + f64(i)}, nil})
	}
	look_down_at(world, {2.4, 11}, {2, 0, 10})
	testing.expect_value(t, world.output.keep, vending.Keep{.No_Room, .Cola})
	world_keep(world)
	testing.expect_value(t, world.purchase.stage, type_of(world.purchase.stage).Held)
}

// Somebody in the men's toilet before its first urinal.
@(private = "file")
guest :: proc(mode := Mode.First_Person) -> ^World {
	URINAL :: 4
	world := new(World)
	world_init(world)
	world.input.fov = 61
	f := restroom.fixtures[URINAL]
	at := restroom.place(f, 0)
	append(&world.obstacles, Obstacle{at.x + .165, at.z, .165, .2, 1.14, 0})
	world.obstacles[0].base = stairs.FLOOR
	p := &world.player
	p.height = stairs.FLOOR
	p.position = restroom.front_of(f) + {.35, .15}
	facing := restroom.out_of(f) * math.PI / 2
	p.aim, p.yaw, p.facing, p.tilt, p.pitch = facing, facing, facing, -.5, -.5
	world.chase.mode = mode
	publish_mode(world)
	chase_restart(&world.chase)
	world_update(world, 0, 0)
	return world
}

@(test)
urinal_view_switch :: proc(t: ^testing.T) {
	world := guest()
	defer free(world)
	world_use(world)
	_ = wait(world, 2)
	o := &world.output
	pitch := o.camera_pitch
	for returning in ([2]bool{false, true}) {
		world_next_mode(world)
		if returning {
			world_next_mode(world)
		}
		for frame in 0 ..< 60 {
			world_update(world, FRAME, f64(frame) * FRAME)
			testing.expect(t, o.water.trickle == 1 && o.unzip == 1 && o.grip == 1)
			testing.expect(t, abs(o.camera_pitch - pitch) < .2)
			testing.expect(t, o.fly_reach == 0 || o.opacity == 0)
			pitch = o.camera_pitch
		}
		testing.expect_value(t, o.fly_reach == 1, returning)
		testing.expect_value(t, o.opacity == 0, returning)
	}
}

@(test)
urinals_are_used_and_flush :: proc(t: ^testing.T) {
	for mode in Mode {
		world := guest(mode)
		defer free(world)
		o := &world.output
		world.restroom.visit = {fixture = 4}
		if mode == .First_Person {
			world.restroom = {}
			testing.expect_value(t, o.fixture_offer, restroom.Offer.Go)
			world_use(world)
		}
		visit_stage(&world.restroom.visit, .Coming)
		zips, trickled, flushed: int
		relieved, facing: f64 = 0, o.facing
		for frame in 0 ..< 60 * 16 {
			world_update(world, FRAME, f64(frame) * FRAME)
			testing.expect(t, o.water.trickle == 0 || o.grip == 1)
			testing.expect(t, o.grip == 0 || o.unzip == 1)
			if mode == .First_Person && o.water.trickle > 0 {
				testing.expect(t, o.camera_pitch < -1)
			}
			zips += int(o.zipped)
			trickled += int(o.water.trickle > 0)
			flushed += int(o.flows[4] > .9)
			testing.expect(t, o.water.trickle == 0 || o.relieved == 1, "nothing runs before the hands are there")
			testing.expectf(t, abs(o.relieved - relieved) < .06 && abs(o.facing - facing) < .12, "%v jumps at %v", mode, frame)
			relieved, facing = o.relieved, o.facing
		}
		testing.expectf(t, zips == 2 && trickled > 60 * 6 && flushed > 60 * 3, "%v: %v %v %v", mode, zips, trickled, flushed)
		testing.expect(t, o.relieved == 0 && o.unzip == 0 && o.flows == {} && world.restroom.visit.stage == .None)
	}
	// Whoever walks on is done early.
	world := guest()
	defer free(world)
	world_use(world)
	_ = wait(world, 4)
	testing.expect_value(t, world.output.fixture_offer, restroom.Offer.Finish)
	world.input.forward = -1
	_ = wait(world, 2)
	testing.expect(t, world.restroom.visit.stage == .None && world.output.relieved == 0 && world.output.flows[4] > .9)
}

@(test)
urinal_cancel_reverses_the_slider :: proc(t: ^testing.T) {
	world := guest()
	defer free(world)
	world_use(world)
	o := &world.output
	for frame in 0 ..< 180 {
		world_update(world, FRAME, f64(frame) * FRAME)
		if o.unzip >= .45 {
			break
		}
	}
	testing.expect(t, o.unzip >= .45 && o.unzip < .55)
	world.input.forward = -1
	for frame in 0 ..< 90 {
		before := o.unzip
		world_update(world, FRAME, 3 + f64(frame) * FRAME)
		testing.expect(t, o.unzip <= before && before - o.unzip < .07 && o.water.trickle == 0)
	}
	testing.expect(t, o.unzip == 0 && world.restroom.visit.stage == .None)
}

@(test)
the_water_is_off_in_2126 :: proc(t: ^testing.T) {
	world := guest()
	defer free(world)
	world_use(world)
	world.restroom.left[0] = 9
	_ = wait(world, 3)
	testing.expect(t, world.output.flows[0] == 1 && world.output.water.tap > 0)
	world.timeline.age, world.timeline.future = 1, true
	_ = wait(world, 6)
	testing.expect(t, world.output.flows == {} && world.output.fixture_offer == .None && world.output.relieved == 0)
}
