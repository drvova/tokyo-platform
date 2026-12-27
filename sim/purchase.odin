package sim

import "core:math"

import "../vending"

// How far one reaches for a button, and into the tray.
@(private)
REACH      :: 1.5
@(private)
TRAY_REACH :: 1.7

// Seconds after reaching for a button.
@(private)
PRESSED_AT, TOUCHED_FOR :: .3, .85
// Seconds after paying. A drink in hand goes into the bag first.
@(private)
PUT_AWAY_AT, DROPS_AT, REACHES_FROM, TAKEN_AT, RAISED_AT :: .45, 1.0, 1.25, 1.75, 2.4
// Seconds after starting to open it.
@(private)
OPENS_AT, FINISHED_AT :: .5, 3.6
@(private, rodata)
gulps := [?]f64{1.6, 2.0, 2.4}
@(private)
DRAWN_AT :: .5

@(private)
Purchase :: struct {
	card:       int, // What is left on it, in yen.
	stage:      enum {
		None,
		Paid, // Until it is taken from the tray.
		Drawn, // From the bag.
		Held,
		Opened, // Until it is empty and thrown away.
	},
	age:        f64, // Of the stage, in seconds.
	drink:      vending.Drink,
	machine:    int,
	puts_away:  bool, // The last one in the bag was in hand when this one was paid for.
	bag:        [4]vending.Drink,
	bagged:     int,
	touch:      Maybe(Touch),
}

@(private)
Touch :: struct {
	at:  [3]f64,
	age: f64,
}

Carried :: struct {
	drink:   vending.Drink,
	is_open: bool,
}

// What the hands do. Shares run from 0 to 1.
Hands :: struct {
	// The right one, from beside the body to before it, from there to the mouth, and to `tray`.
	raised, sipping, reaching: f64,
	tray:                      [3]f64,
	// The left one, to `button` and to the top of the drink.
	touching, opening:         f64,
	button:                    [3]f64,
}

Drink_Sound :: enum {
	Paid,
	Dropped,
	Opened,
	Gulped,
}

@(private)
purchase_init :: proc "contextless" (p: ^Purchase) {
	p^ = {card = vending.FIRST_BALANCE}
}

@(private)
Aim :: struct {
	offer:   vending.Offer,
	machine: int, // In the list of its kind.
	button:  [3]f64,
}

// What the machine that the player looks at would do. They are ruins in 2126.
@(private, require_results)
purchase_aim :: proc "contextless" (w: ^World) -> (aim: Aim, ok: bool) {
	p := &w.purchase
	if w.timeline.age > 0 || p.touch != nil || p.stage != .None && p.stage != .Held {
		return
	}
	from, direction := sight(w)
	if machine, at, meets := vending.charger_at(from, direction); meets {
		m := vending.ticket_machines[machine]
		aim = {{kind = .Top_Up, price = vending.TOP_UP}, machine, vending.place_of(m, vending.CHARGE_BUTTON)}
		return aim, is_near(w.player, at, REACH) && w.player.height == m.position.y && p.card + vending.TOP_UP <= vending.MOST_BALANCE
	}
	machine, slot, at := vending.aimed_at(from, direction) or_return
	m := vending.machines[machine]
	aim = {{.Sale, vending.stocked(m, slot), vending.price(slot)}, machine, vending.place_of(m, vending.button(slot))}
	if p.stage == .Held && p.bagged == len(p.bag) {
		aim.offer.kind = .Bag_Full
	} else if aim.offer.price > p.card {
		aim.offer.kind = .Too_Dear
	}
	return aim, is_near(w.player, at, REACH) && w.player.height == m.position.y
}

// Through the middle of the picture. The lens of a stream looks back at the avatar, so there
// it is from the avatar's eyes, as steep as the player last looked.
@(private, require_results)
sight :: proc "contextless" (w: ^World) -> (from, direction: [3]f64) {
	EYES :: 1.56
	o := &w.output
	from = {o.camera_x, o.camera_y, o.camera_z}
	yaw, pitch := o.camera_yaw, o.camera_pitch
	if o.stream {
		from = {w.player.position.x, w.player.height + EYES, w.player.position.y}
		yaw, pitch = w.player.facing, w.player.pitch
	}
	sin_yaw, cos_yaw := math.sincos(yaw)
	sin_pitch, cos_pitch := math.sincos(pitch)
	return from, {-sin_yaw * cos_pitch, sin_pitch, -cos_yaw * cos_pitch}
}

@(private, require_results)
is_near :: proc "contextless" (p: Player, at: [3]f64, distance: f64) -> bool {
	return math.hypot(p.position.x - at.x, p.position.y - at.z) < distance
}

// Take up what the machine offers, if it does.
world_use :: proc "contextless" (w: ^World) {
	p := &w.purchase
	aim, ok := purchase_aim(w)
	if !ok {
		return
	}
	switch aim.offer.kind {
	case .Too_Dear, .Bag_Full:
		return
	case .Top_Up:
		p.card += aim.offer.price
	case .Sale:
		p.card -= aim.offer.price
		p.puts_away = p.stage == .Held
		if p.puts_away {
			p.bag[p.bagged] = p.drink
			p.bagged += 1
		}
		p.stage, p.age = .Paid, 0
		p.drink, p.machine = aim.offer.drink, aim.machine
	}
	p.touch = Touch{at = aim.button}
}

// Drink what is in hand, if it is not on its way already.
world_drink :: proc "contextless" (w: ^World) {
	p := &w.purchase
	if p.stage == .Held && p.touch == nil {
		p.stage, p.age = .Opened, 0
	}
}

// The hand is free for the next one from the bag.
@(private)
draw_next :: proc "contextless" (p: ^Purchase) {
	p.stage, p.age = .None, 0
	if p.bagged > 0 {
		p.bagged -= 1
		p.stage, p.drink = .Drawn, p.bag[p.bagged]
	}
}

@(private)
purchase_update :: proc "contextless" (w: ^World, dt: f64) {
	p, out := &w.purchase, &w.output
	now :: proc "contextless" (before, after, moment: f64) -> bool {
		return before <= moment && after > moment
	}
	out.drink_sounds = {}
	out.carried = nil
	hands: Hands
	if touch, ok := &p.touch.?; ok {
		before := touch.age
		touch.age += dt
		if now(before, touch.age, PRESSED_AT) {
			out.drink_sounds += {.Paid}
		}
		hands.button = touch.at
		hands.touching = math.smoothstep(0.0, PRESSED_AT, touch.age) - math.smoothstep(PRESSED_AT + .1, TOUCHED_FOR, touch.age)
		if touch.age >= TOUCHED_FOR {
			p.touch = nil
		}
	}

	before := p.age
	p.age += dt
	switch p.stage {
	case .None:
	case .Paid:
		if w.timeline.age > 0 {
			draw_next(p) // This one is lost in the wreck.
			break
		}
		if now(before, p.age, DROPS_AT) {
			out.drink_sounds += {.Dropped}
		}
		if p.puts_away && p.age < PUT_AWAY_AT {
			out.carried = Carried{p.bag[p.bagged - 1], false}
			hands.raised = 1 - math.smoothstep(0.0, PUT_AWAY_AT, p.age)
		}
		// It waits for whoever has walked away.
		hands.tray = vending.place_of(vending.machines[p.machine], vending.TRAY)
		if before <= REACHES_FROM && !is_near(w.player, hands.tray, TRAY_REACH) {
			p.age = min(p.age, REACHES_FROM)
		}
		if p.age >= TAKEN_AT {
			out.carried = Carried{p.drink, false}
			hands.raised = math.smoothstep(TAKEN_AT, RAISED_AT, p.age)
			hands.reaching = 1 - hands.raised
		} else if p.age > REACHES_FROM {
			hands.reaching = math.smoothstep(REACHES_FROM, TAKEN_AT, p.age)
		}
		if p.age >= RAISED_AT {
			p.stage, p.age = .Held, 0
		}
	case .Drawn:
		out.carried = Carried{p.drink, false}
		hands.raised = math.smoothstep(0.0, DRAWN_AT, p.age)
		if p.age >= DRAWN_AT {
			p.stage, p.age = .Held, 0
		}
	case .Held:
		out.carried = Carried{p.drink, false}
		hands.raised = 1
	case .Opened:
		if now(before, p.age, OPENS_AT) {
			out.drink_sounds += {.Opened}
		}
		for gulp in gulps {
			if now(before, p.age, gulp) {
				out.drink_sounds += {.Gulped}
			}
		}
		if p.age >= FINISHED_AT {
			draw_next(p)
			break
		}
		out.carried = Carried{p.drink, p.age > OPENS_AT}
		hands.raised = 1 - math.smoothstep(3.0, FINISHED_AT, p.age)
		hands.sipping = math.smoothstep(.95, 1.5, p.age) - math.smoothstep(2.6, 3.1, p.age)
		hands.opening = math.smoothstep(0.0, .35, p.age) - math.smoothstep(.65, 1.0, p.age)
	}
	out.hands = hands
	out.card = p.card
	aim, ok := purchase_aim(w)
	out.offer = aim.offer if ok else nil
	out.can_drink = p.stage == .Held && p.touch == nil
}
