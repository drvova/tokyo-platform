package sim

import "core:math"
import "core:math/linalg"

import "../vending"

// A drink that falls into the tray of a machine, and the flap before that. The drink is a solid
// cylinder which lies along the machine's X. It tilts and turns so little that its angles add up.
@(private)
Drop :: struct {
	at, velocity: [3]f64, // Of its middle, in the machine.
	// Around X, Y and Z: how far it has rolled, how far it is askew, and which end is up.
	angles, rates: [3]f64,
	half:          f64, // Of its length.
	age:           f64, // In seconds.
	quiet:         f64, // For how long it has hardly moved.
	flap, swing:   f64, // How far the flap is open, in radians, and how fast it opens.
}

// What there was to hear, by its speed in meters per second.
Knocks :: struct {
	drink, flap: f64,
}

// Where a drink stands that does not stand in a hand: its foot, and how it is turned.
Lying :: struct {
	at:   [3]f64,
	turn: quaternion256,
}

@(private, require_results)
drop_from :: proc "contextless" (slot: vending.Slot, drink: vending.Drink) -> (d: Drop) {
	SLACK :: .01
	d.half = (vending.CAN_HEIGHT if drink in vending.CANS else vending.BOTTLE_HEIGHT) / 2
	shaft := (vending.tray[0].x + vending.tray[len(vending.tray) - 1].x) / 2
	ends := vending.TRAY_ENDS
	// The racks lead down to the tray from the columns beside it as well.
	d.at = {
		clamp(vending.button(slot).x, ends[0] + d.half + SLACK, ends[1] - d.half - SLACK),
		vending.SHELF_BOTTOM + f64(slot.row) * vending.SHELF_RISE,
		shaft,
	}
	// It leaves the rack with one end first. Which one is up to the column.
	side := f64(slot.column % 2 * 2 - 1)
	d.angles = {0, .05 * side, .12 * side}
	d.rates = {-3, 0, -.6 * side}
	return
}

// Whether it can be taken.
@(private, require_results)
is_still :: proc "contextless" (d: Drop) -> bool {
	LONGEST :: 3 // It would be stuck.
	return d.quiet > .12 || d.age > LONGEST
}

// `is_there` is whether the drink is still in the tray, and `held` how far a hand opens the flap,
// from 0 to 1.
@(private)
drop_update :: proc "contextless" (d: ^Drop, dt, held: f64, is_there: bool) -> (knocks: Knocks) {
	STEP :: 1. / 960
	if dt <= 0 {
		return
	}
	d.age += dt
	steps := math.ceil(dt / STEP)
	h := dt / steps
	for _ in 0 ..< int(steps) {
		if is_there {
			hit, push := drop_step(d, h)
			knocks.drink = max(knocks.drink, hit)
			LIGHT :: 2 // How much faster than what hits it the flap swings, in radians per meter.
			d.swing += push * LIGHT
		}
		knocks.flap = max(knocks.flap, flap_step(d, h, held))
	}
	QUIET :: .02
	fastest := max(abs(d.velocity.y), abs(d.velocity.z), abs(d.rates.x) * vending.DRINK_RADIUS)
	d.quiet = d.quiet + dt if fastest < QUIET else 0
	return
}

// Returns how fast it hit something, and what it hit the flap with.
@(private = "file")
drop_step :: proc "contextless" (d: ^Drop, h: f64) -> (hit, push: f64) {
	GRAVITY :: 9.81
	RADIUS :: vending.DRINK_RADIUS
	// In the shaft, brakes keep a drink from being shaken or dented.
	BRAKED_TO :: 1.9
	FRICTION :: .28
	BOUNCE :: .34
	// Slower than this it stays where it lands.
	DULL :: .12
	FLAP :: 2 // The side of the outline that is the flap.
	// Per mass, squared: around the ends and around its own axis.
	across := d.half * d.half / 3 + RADIUS * RADIUS / 4
	along :: RADIUS * RADIUS / 2.

	d.velocity.y -= GRAVITY * h
	if d.at.y > vending.SHAFT_TOP {
		d.velocity.y += GRAVITY / BRAKED_TO * -d.velocity.y * h
	}
	// What is inside sloshes, and the label sticks a little.
	d.rates *= 1 - 2.5 * h
	d.at += d.velocity * h
	d.angles += d.rates * h

	for end in ([2]f64{-d.half, d.half}) {
		// The rim at this end, along Z and Y.
		rim := [2]f64{d.at.z - end * d.angles.y, d.at.y + end * d.angles.z}
		for corner, side in vending.tray[:len(vending.tray) - 1] {
			from, to := corner, vending.tray[side + 1]
			// The shaft goes on above.
			if side == 0 {
				from.y = max(from.y, rim.y + RADIUS)
			} else if side == len(vending.tray) - 2 {
				to.y = max(to.y, rim.y + RADIUS)
			}
			wall := to - from
			nearest := from + wall * clamp(linalg.dot(rim - from, wall) / linalg.dot(wall, wall), 0, 1)
			away := rim - nearest
			distance := linalg.length(away)
			if distance >= RADIUS || distance == 0 {
				continue
			}
			normal := away / distance
			tangent := [2]f64{normal.y, -normal.x}
			speed := [2]f64{d.velocity.z - end * d.rates.y, d.velocity.y + end * d.rates.z}
			// Half of it, as the other end may push as well.
			out := .5 * (RADIUS - distance) * normal
			d.at.zy += out
			approach := -linalg.dot(speed, normal)
			if approach <= 0 {
				continue
			}
			lever := end * end / across
			strength := approach * (1 + (BOUNCE if approach > DULL else 0)) / (1 + lever)
			slides := linalg.dot(speed, tangent) - d.rates.x * RADIUS
			grip := clamp(-slides / (1 + lever + RADIUS * RADIUS / along), -FRICTION * strength, FRICTION * strength)
			impulse := strength * normal + grip * tangent
			d.velocity.zy += impulse
			d.rates.z += impulse.y * end / across
			d.rates.y -= impulse.x * end / across
			d.rates.x -= grip * RADIUS / along
			d.velocity.x -= clamp(d.velocity.x, -FRICTION * strength, FRICTION * strength)
			hit = max(hit, approach)
			if side == FLAP && approach > DULL {
				push += strength
			}
		}
	}
	return
}

// It hangs from its upper edge, closed by its own weight. Returns how fast it fell shut.
@(private = "file")
flap_step :: proc "contextless" (d: ^Drop, h, held: f64) -> (shut: f64) {
	// Of a plate that swings around its edge.
	PULL :: 1.5 * 9.81 / vending.FLAP_DROP
	d.swing -= (PULL * math.sin(d.flap) + 3 * d.swing) * h
	d.flap += d.swing * h
	if open := held * vending.FLAP_OPENS; held > 0 && d.flap < open {
		d.flap, d.swing = open, 0
	}
	if d.flap <= 0 {
		shut = -d.swing * vending.FLAP_DROP
		d.flap = 0
		d.swing = -.3 * d.swing if shut > .1 else 0
	}
	return
}

// Whether there is nothing left to move.
@(private, require_results)
flap_rests :: proc "contextless" (d: Drop) -> bool {
	return d.flap == 0 && d.swing == 0
}

@(private, require_results)
lying :: proc "contextless" (m: vending.Machine, d: Drop) -> Lying {
	about := linalg.quaternion_angle_axis_f64
	X, Y, Z :: [3]f64{1, 0, 0}, [3]f64{0, 1, 0}, [3]f64{0, 0, 1}
	turn := about(m.side * math.PI / 2, Y) * about(d.angles.z, Z) * about(d.angles.y, Y) * about(d.angles.x, X)
	// Its top is to the left, where the thumb of the hand that takes it is.
	turn *= about(math.PI / 2, Z)
	return {vending.place_of(m, d.at) - d.half * linalg.quaternion_mul_vector3(turn, Y), turn}
}
