package sim

import "core:math"
import "core:math/linalg"

import "../benches"
import "../stairs"
import "../vending"

// Seconds after putting something down or taking it up again. The clock stops before the hand
// reaches out until the player is there.
@(private)
KEEP_REACHES, KEPT_AT, KEEP_ENDS :: .6, 1.1, 1.7
@(private)
KEEP_GRASPED :: [2]f64{KEPT_AT - .12, KEPT_AT + .02}

// A drink that somebody left on the platform in 2026.
@(private)
Kept :: struct {
	using stock: Stock,
	at:          [3]f64, // Its foot.
	seat:        Maybe(benches.Seat), // That it stands on, rather than on the ground.
}

// How it is to be seen in either year.
Kept_Drink :: struct {
	drink:      vending.Drink,
	left:       f64, // Of what was in it.
	then, late: Lying, // In 2026 and in 2126.
}

@(private, require_results)
kept_drink :: proc "contextless" (k: Kept) -> (d: Kept_Drink) {
	about := linalg.quaternion_angle_axis_f64
	// Any will do, as long as it stays the same.
	heading := math.mod(abs(7.3 * k.at.x + 11.9 * k.at.z), 2 * math.PI)
	d.drink, d.left = k.drink, closed(k.stock).left
	d.then = {k.at, about(heading, {0, 1, 0})}
	ground := k.at.xz
	falls := true
	if seat, ok := k.seat.?; ok {
		// It leans back as the seat does.
		d.then.turn = about(seat.side * benches.CUSHION_SLOPE, {0, 0, 1}) * d.then.turn
		falls = benches.is_missing(seat)
		FELL_TO :: .8 // From the middle of the bench.
		ground.x = seat.side * FELL_TO
	}
	d.late = d.then
	if falls {
		// It has fallen over.
		turn := about(heading, {0, 1, 0}) * about(math.PI / 2, {0, 0, 1})
		half := half_length(k.drink) * linalg.quaternion_mul_vector3(turn, [3]f64{0, 1, 0})
		d.late = {[3]f64{ground.x, vending.DRINK_RADIUS, ground.y} - half, turn}
	}
	return
}

@(private, require_results)
half_length :: proc "contextless" (drink: vending.Drink) -> f64 {
	return (vending.CAN_HEIGHT if drink in vending.CANS else vending.BOTTLE_HEIGHT) / 2
}

@(private, require_results)
is_occupied :: proc "contextless" (w: ^World, seat: benches.Seat) -> bool {
	for k in w.kept {
		if k.seat == seat {
			return true
		}
	}
	return false
}

@(private, require_results)
is_keeping :: proc "contextless" (p: Purchase) -> bool {
	return p.stage == .Left || p.stage == .Taken
}

// What somebody can do about the kept drink or the free place that they look at. `index` is that
// of the drink, and `spot` is where the one in hand would go.
@(private, require_results)
keep_aim :: proc "contextless" (w: ^World) -> (offer: vending.Keep, index: int, spot: Kept) {
	NEAR :: 1.5
	p, player := &w.purchase, &w.player
	if p.touch != nil || p.stage != .None && p.stage != .Held || w.sitting.stage != .None || player.height != 0 {
		return
	}
	from, direction := sight(w)
	is_later := w.timeline.age >= .5
	// A drink is too small to ask for a good aim, most of all when there is none to leave beside it.
	nearest := .3 if p.stage == .Held else .6
	for k, i in w.kept {
		seen := kept_drink(k)
		lying := seen.late if is_later else seen.then
		middle := lying.at + half_length(k.drink) * linalg.quaternion_mul_vector3(lying.turn, [3]f64{0, 1, 0})
		to := middle - from
		along := linalg.dot(to, direction)
		aside := linalg.length(to - along * direction)
		if along > 0 && aside < nearest && is_near(player^, middle, NEAR) {
			nearest, index = aside, i
			offer = {.Found, k.drink}
		}
	}
	if w.timeline.age > 0 {
		return
	}
	if offer.kind == .Found {
		offer.kind = .Bag_Full if p.stage == .Held && p.bagged == len(p.bag) else .Take
		return
	}
	if p.stage != .Held {
		return
	}
	spot = {stock = p.held}
	if seat, can_sit := seat_aim(w); can_sit == .Sit {
		if seat == benches.NEWSPAPER {
			return
		}
		foot := benches.cushion_of(seat)
		spot.at, spot.seat = foot, seat
	} else {
		if direction.y >= 0 {
			return
		}
		distance := -from.y / direction.y
		spot.at = from + distance * direction
		spot.at.y = 0
		at := spot.at.xz
		// Where somebody could stand, there is room for it, and nothing in between.
		if !is_near(player^, spot.at, NEAR) || constrain(w.obstacles[:], at, 0) != at || is_by_stairs(at) {
			return
		}
		for o in w.obstacles {
			box := Box{{o.x - o.w, o.base, o.z - o.d}, {o.x + o.w, o.base + o.height, o.z + o.d}}
			if ray_box({from, direction}, box) < distance {
				return
			}
		}
	}
	offer = {.Leave if len(w.kept) < vending.MOST_KEPT else .No_Room, p.held.drink}
	return
}

// Leave what is in hand where the player looks, or take up again what was left there.
world_keep :: proc "contextless" (w: ^World) {
	p := &w.purchase
	offer, index, spot := keep_aim(w)
	switch offer.kind {
	case .None, .No_Room, .Bag_Full, .Found:
		return
	case .Leave:
		p.stage, p.spot = .Left, spot
	case .Take:
		p.puts_away = p.stage == .Held
		if p.puts_away {
			p.bag[p.bagged] = p.held
			p.bagged += 1
		}
		p.stage, p.spot = .Taken, w.kept[index]
	}
	p.age = 0
	from := w.player.position - p.spot.at.xz
	out := linalg.normalize0(from)
	if seat, is_on_bench := p.spot.seat.?; is_on_bench {
		out = {seat.side, 0}
	} else if out == 0 {
		out = {math.sin(w.player.facing), math.cos(w.player.facing)}
	}
	p.fetch = {is_on = w.chase.mode != .Stream, tilt = w.player.tilt, out = out}
}

// Goes on with that. Whoever walks away before reaching out has changed their mind.
@(private)
keep_update :: proc "contextless" (w: ^World, before: f64, hands: ^Hands) {
	p, out := &w.purchase, &w.output
	is_leaving := p.stage == .Left
	is_ready := p.fetch.is_on && p.fetch.is_there || w.chase.mode == .Stream
	if before <= KEEP_REACHES {
		if !p.fetch.is_on && w.chase.mode != .Stream {
			if is_leaving {
				p.stage, p.age = .Held, 0
				out.carried = closed(p.held)
				hands.raised = 1
			} else {
				draw_next(p)
			}
			return
		}
		if !is_ready {
			p.age = min(p.age, KEEP_REACHES)
		}
	}
	placed := kept_drink(p.spot).then
	up := linalg.quaternion_mul_vector3(placed.turn, [3]f64{0, 1, 0})
	hands.tray, hands.stands = placed.at + vending.DRINK_GRIP * up, true
	comes, goes := within({KEEP_REACHES, KEPT_AT}, p.age), within({KEPT_AT, KEEP_ENDS}, p.age)
	grasped := within(KEEP_GRASPED, p.age)
	hands.reaching = comes - goes
	if is_leaving {
		hands.raised = 1 - comes
		if before < KEPT_AT {
			carried := closed(p.held)
			carried.lying, carried.loose = placed, grasped
			out.carried = carried
			if p.age >= KEPT_AT {
				SOFTLY :: .35
				out.knocks.drink = SOFTLY
				append(&w.kept, p.spot)
			}
		}
	} else {
		hands.raised = goes
		if p.puts_away && p.age < PUT_AWAY_AT {
			out.carried = closed(p.bag[p.bagged - 1])
			hands.raised = 1 - within({0, PUT_AWAY_AT}, p.age)
		}
		if p.age > KEEP_REACHES {
			for k, i in w.kept {
				if k == p.spot {
					w.kept[i] = w.kept[len(w.kept) - 1]
					_, _ = pop_safe(&w.kept)
					break
				}
			}
			p.held = p.spot.stock
			carried := closed(p.held)
			carried.loose = 1 - grasped
			if carried.loose > 0 {
				carried.lying = placed
			}
			out.carried = carried
		}
	}
	if p.age >= KEEP_ENDS {
		if is_leaving {
			draw_next(p)
		} else {
			p.stage, p.age = .Held, 0
		}
	}
}

// Whether a place on the platform is over the opening of the stairs, or at its edge.
@(private = "file", require_results)
is_by_stairs :: proc "contextless" (at: [2]f64) -> bool {
	EDGE :: .15
	return abs(at.x) < 1 + EDGE && at.y < stairs.TOP + EDGE && at.y > stairs.OPENING_END - EDGE
}
