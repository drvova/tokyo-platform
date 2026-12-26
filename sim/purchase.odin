package sim

import "core:math"

import "../vending"

// How far one reaches for a button, and into the tray.
@(private)
REACH      :: 1.5
@(private)
TRAY_REACH :: 1.7

// Seconds after paying.
@(private)
DROPS_AT, TAKEN_FROM, TAKEN_AT :: .8, 1.25, 1.95
// Seconds after opening it.
@(private)
FINISHED_AT :: 3.0
@(private, rodata)
gulps := [?]f64{1.05, 1.45, 1.85}

@(private)
Purchase :: struct {
	stage:   enum {
		None,
		Paid, // Until it is taken from the tray.
		Held,
		Opened, // Until it is empty and put away.
	},
	age:     f64, // Of the stage, in seconds.
	drink:   vending.Drink,
	machine: int,
}

// What one can do now, with a drink that costs `price` or that is in hand already.
Offer :: struct {
	drink: vending.Drink,
	price: Maybe(int),
}

// The drink on its way from the machine to the mouth. Shares run from 0 to 1.
Carried :: struct {
	drink:   vending.Drink,
	machine: int, // In `vending.machines`.
	taken:   f64, // From the tray into the hand. Nobody sees it before.
	raised:  f64, // The hand, from beside the body.
	sipping: f64, // From the hand to the mouth.
}

Drink_Sound :: enum {
	Paid,
	Dropped,
	Opened,
	Gulped,
}

// The machines are ruins in 2126, and a streaming player has no hand free.
@(private, require_results)
purchase_offer :: proc "contextless" (w: ^World) -> Maybe(Offer) {
	if w.output.stream {
		return nil
	}
	p := w.purchase
	#partial switch p.stage {
	case .Held: return Offer{p.drink, nil}
	case .None:
		if machine, slot, ok := within_reach(w); ok {
			return Offer{vending.stocked(vending.machines[machine], slot), vending.price(slot)}
		}
	}
	return nil
}

// The drink in the middle of the picture, whichever way it is seen.
@(private, require_results)
within_reach :: proc "contextless" (w: ^World) -> (machine: int, slot: vending.Slot, ok: bool) {
	if w.timeline.age > 0 {
		return
	}
	o := &w.output
	sin_yaw, cos_yaw := math.sincos(o.camera_yaw)
	sin_pitch, cos_pitch := math.sincos(o.camera_pitch)
	lens := [3]f64{o.camera_x, o.camera_y, o.camera_z}
	at: [3]f64
	machine, slot, at = vending.aimed_at(lens, {-sin_yaw * cos_pitch, sin_pitch, -cos_yaw * cos_pitch}) or_return
	return machine, slot, is_near(w.player, at, REACH) && w.player.height == vending.machines[machine].position.y
}

@(private, require_results)
is_near :: proc "contextless" (p: Player, at: [3]f64, distance: f64) -> bool {
	return math.hypot(p.position.x - at.x, p.position.y - at.z) < distance
}

// Take up the offer, if there is one.
world_use :: proc "contextless" (w: ^World) {
	p := &w.purchase
	offer, ok := purchase_offer(w).?
	if !ok {
		return
	}
	if p.stage == .Held {
		p.stage, p.age = .Opened, 0
		return
	}
	machine, _, _ := within_reach(w)
	p^ = {stage = .Paid, drink = offer.drink, machine = machine}
}

@(private)
purchase_update :: proc "contextless" (w: ^World, dt: f64) {
	p, out := &w.purchase, &w.output
	before := p.age
	p.age += dt
	now :: proc "contextless" (before, after, moment: f64) -> bool {
		return before <= moment && after > moment
	}
	out.drink_sounds = {}
	out.carried = nil
	switch p.stage {
	case .None:
	case .Paid:
		if w.timeline.age > 0 {
			p^ = {} // Lost in the wreck.
			break
		}
		if now(before, p.age, 0) {
			out.drink_sounds += {.Paid}
		}
		if now(before, p.age, DROPS_AT) {
			out.drink_sounds += {.Dropped}
		}
		// It waits for whoever has walked away.
		tray := vending.place_of(vending.machines[p.machine], vending.TRAY)
		if before <= TAKEN_FROM && !is_near(w.player, tray, TRAY_REACH) {
			p.age = min(p.age, TAKEN_FROM)
		}
		if p.age >= TAKEN_AT {
			p.stage, p.age = .Held, 0
			out.carried = Carried{p.drink, p.machine, 1, 1, 0}
		} else if p.age > TAKEN_FROM {
			taken := math.smoothstep(TAKEN_FROM, TAKEN_AT, p.age)
			out.carried = Carried{p.drink, p.machine, taken, taken, 0}
		}
	case .Held:
		out.carried = Carried{p.drink, p.machine, 1, 1, 0}
	case .Opened:
		if now(before, p.age, 0) {
			out.drink_sounds += {.Opened}
		}
		for gulp in gulps {
			if now(before, p.age, gulp) {
				out.drink_sounds += {.Gulped}
			}
		}
		if p.age >= FINISHED_AT {
			p^ = {}
			break
		}
		out.carried = Carried{
			drink   = p.drink,
			machine = p.machine,
			taken   = 1,
			raised  = 1 - math.smoothstep(2.4, FINISHED_AT, p.age),
			sipping = math.smoothstep(.35, .95, p.age) - math.smoothstep(2.0, 2.5, p.age),
		}
	}
	out.offer = purchase_offer(w)
}
