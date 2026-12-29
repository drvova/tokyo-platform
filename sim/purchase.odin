package sim

import "core:math"

import "../benches"
import "../vending"

// How far one reaches for a button, and into the tray.
@(private)
REACH      :: 1.5
@(private)
TRAY_REACH :: 1.7

// Seconds after reaching for a button.
@(private)
PRESSED_AT, TOUCHED_FOR :: .3, .85
// The button stays lit for longer than the finger covers it.
@(private)
LIT_FOR :: 1.3
// Seconds after paying. A drink in hand goes into the bag first. The clock stops before reaching
// into the tray until the drink lies still.
@(private)
PUT_AWAY_AT, RELEASED_AT, FETCHED_FROM, REACHES_FROM, TAKEN_AT, RAISED_AT :: .45, .5, .6, 1.25, 1.75, 2.4
// While the hand closes around it.
@(private)
GRASPED :: [2]f64{TAKEN_AT - .12, TAKEN_AT + .1}

// Drinking, in seconds after starting to open it. A bottle is closed again, and a can is emptied
// at once.
@(private)
Sips :: struct {
	opens:         f64, // It gives way.
	rises, sinks:  [2]f64, // To the mouth and back.
	gulps:         [3]f64,
	thrown:        [2]f64, // Out of the hand, when it is empty.
}
@(private)
CAN_SIPS    :: Sips{.55, {1.3, 1.85}, {2.95, 3.45}, {1.95, 2.35, 2.75}, {3.35, 3.95}}
@(private)
BOTTLE_SIPS :: Sips{.5, {2.0, 2.55}, {3.7, 4.25}, {2.7, 3.1, 3.5}, {4.25, 4.8}}
// A finger of the left hand is under the tab of a can by the start of `TAB_RISES`, which tears the
// lid open, lays it back in `TAB_FALLS`, and goes away in `TAB_LEFT`.
@(private)
TAB_RISES, TEARS, TAB_FALLS, TAB_LEFT :: [2]f64{.4, .72}, [2]f64{.52, .72}, [2]f64{.8, 1.0}, [2]f64{1.0, 1.35}
// The left hand turns the cap from `UNSCREWS_AT` on, has it off by `CAP_OFF`, and takes it along
// in `LEAVES`. It is back in `RETURNS`, and turns the cap again once it is on by `CAP_ON`.
@(private)
UNSCREWS_AT, CAP_OFF, CAP_ON, CLOSED_AT :: .42, [2]f64{1.76, 1.88}, [2]f64{4.5, 4.62}, 6.4
@(private)
LEAVES, RETURNS :: [2]f64{1.85, 2.3}, [2]f64{4.1, 4.5}
// A turn of the wrist, and the same with letting go and going back for the next.
@(private)
TWIST_TIME, TURN_TIME :: .3, .52
@(private)
UNSCREW_TIME :: (vending.CAP_TURNS - 1) * TURN_TIME + TWIST_TIME

// How often one can drink from a bottle.
SERVINGS :: 3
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
		Opened, // Until it is closed again, or empty and thrown away.
		Left, // At `spot`.
		Taken, // From there.
	},
	age:        f64, // Of the stage, in seconds.
	using held: Stock,
	machine:    int,
	slot:       vending.Slot,
	drop:       Drop,
	is_dropped: bool, // Until it is taken and the flap has come to rest.
	fetch:      Fetch,
	spot:       Kept,
	puts_away:  bool, // The last one in the bag was in hand when this one was paid for or taken up.
	bag:        [4]Stock,
	bagged:     int,
	touch:      Maybe(Touch),
}

@(private)
Stock :: struct {
	drink: vending.Drink,
	left:  int, // Servings.
}

// How the player gets to the tray or to a drink that is left, unless they walk away.
@(private)
Fetch :: struct {
	is_on:    bool,
	is_there: bool,
	is_quiet: bool, // As for `Sitting`.
	age:      f64, // In seconds.
	tilt:     f64, // How they looked before.
	out:      [2]f64, // From a drink that is left towards the player, along X and Z.
}

@(private)
Touch :: struct {
	using button: Button_Place,
	age:          f64,
	is_refused:   bool,
}

// On the front of a machine. A button there gives way against `out`, along X.
@(private)
Button_Place :: struct {
	at:       [3]f64,
	out:      f64,
	is_wide:  bool, // The field on the screen of a ticket machine.
}

// The one that the player looks at or presses.
Button :: struct {
	using place: Button_Place,
	pressed:     f64, // How far it is in, from 0 to 1.
	lit:         f64, // How bright it is, from 0 for as always to 1.
	is_refused:  bool,
}

Carried :: struct {
	drink:    vending.Drink,
	left:     f64, // Of what was in it.
	// How far the cap is unscrewed, and how far it is from the bottle to the left hand.
	turned:   f64,
	uncapped: f64,
	// How far the tab of a can is up, and how far its mouth is open.
	lifted:   f64,
	torn:     f64,
	// Where it lies in the tray, and from 1 for there to 0 for in the hand.
	using lying: Lying,
	loose:    f64,
}

// The flap of a tray that moves: its hinge, which way along X it swings, and how far, in radians.
Flap :: struct {
	at:    [3]f64,
	out:   f64,
	angle: f64,
}

// What the hands do. Shares run from 0 to 1.
Hands :: struct {
	// The right one, from beside the body to before it, from there to the mouth, and to `tray`.
	raised, sipping, reaching: f64,
	tray:                      [3]f64,
	stands:                    bool, // What is at `tray`, rather than that it lies.
	// The left one, to `button` and to the top of the drink.
	touching, opening:         f64,
	button:                    [3]f64,
	// What the left one does at the top: how far its wrist is turned, from -1 to 1 where the cap
	// comes off, and how far its fingers are closed.
	twist, gripping:           f64,
	lifting:                   f64, // How far up it has the tab of a can.
}

Drink_Sound :: enum {
	Paid,
	Refused,
	Released, // From the rack.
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
	slot:    vending.Slot,
	button:  Button_Place,
}

// What the machine that the player looks at would do. They are ruins in 2126.
@(private, require_results)
purchase_aim :: proc "contextless" (w: ^World) -> (aim: Aim, ok: bool) {
	p := &w.purchase
	if w.timeline.age > 0 || p.touch != nil || p.stage != .None && p.stage != .Held || w.sitting.stage != .None {
		return
	}
	from, direction := sight(w)
	if machine, at, meets := vending.charger_at(from, direction); meets {
		m := vending.ticket_machines[machine]
		aim = {{kind = .Top_Up, price = vending.TOP_UP}, machine, {}, {vending.place_of(m, vending.CHARGE_BUTTON), m.side, true}}
		return aim, is_near(w.player, at, REACH) && w.player.height == m.position.y && p.card + vending.TOP_UP <= vending.MOST_BALANCE
	}
	machine, slot, at := vending.aimed_at(from, direction) or_return
	m := vending.machines[machine]
	aim = {{.Sale, vending.stocked(m, slot), vending.price(slot)}, machine, slot, {vending.place_of(m, vending.button(slot)), m.side, false}}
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

// Whether the player is about to take a drink out of the tray. It waits for whoever walks away.
@(private, require_results)
is_at_tray :: proc "contextless" (w: ^World) -> bool {
	p := &w.purchase
	return p.stage == .Paid && is_near(w.player, vending.place_of(vending.machines[p.machine], vending.TRAY), TRAY_REACH)
}

// Take up what the machine, the bench or the fixture of a toilet offers, if it does. A machine also takes notice of what it
// refuses.
world_use :: proc "contextless" (w: ^World) {
	p := &w.purchase
	aim, ok := purchase_aim(w)
	if !ok {
		seat, offer := seat_aim(w)
		switch offer {
		case .None:
			fixture_use(w)
		case .Sit:
			w.sitting = {seat = seat}
			sit_stage(&w.sitting, .Coming)
			player_halt(w)
		case .Rise:
			sit_stage(&w.sitting, .Rising)
		}
		return
	}
	switch aim.offer.kind {
	case .Too_Dear, .Bag_Full:
	case .Top_Up:
		p.card += aim.offer.price
	case .Sale:
		p.card -= aim.offer.price
		p.puts_away = p.stage == .Held
		if p.puts_away {
			p.bag[p.bagged] = p.held
			p.bagged += 1
		}
		p.stage, p.age = .Paid, 0
		p.held = {aim.offer.drink, 1 if aim.offer.drink in vending.CANS else SERVINGS}
		p.machine, p.slot = aim.machine, aim.slot
		p.is_dropped, p.fetch = false, {}
	}
	p.touch = Touch{button = aim.button, is_refused = aim.offer.kind == .Too_Dear || aim.offer.kind == .Bag_Full}
}

// Drink what is in hand, if it is not on its way already.
world_drink :: proc "contextless" (w: ^World) {
	p := &w.purchase
	if p.stage == .Held && p.touch == nil {
		p.stage, p.age = .Opened, 0
	}
}

// Step up to the tray, or to a drink that is left, and bend down to it. Takes the place of `walk`
// while `Fetch.is_on`, and returns the same.
@(private, require_results)
fetch :: proc "contextless" (w: ^World, dt: f64, wants_away: bool) -> (rotation, traveled: f64) {
	// From the middle of the machine, and how far the right hand is beside the player's middle.
	AWAY, ASIDE :: .86, .16
	LONGEST_WAY :: 2
	DOWN :: -.95
	p, player := &w.purchase, &w.player
	f := &p.fetch
	f.age += dt
	facing: f64
	place: [2]f64
	reaches, taken, down := REACHES_FROM, TAKEN_AT, DOWN
	if is_keeping(p^) {
		reaches, taken = KEEP_REACHES, KEPT_AT
		// As close as a bench allows, or to where the hand gets to the ground.
		away := .46
		if p.spot.seat != nil {
			away = benches.FEET - benches.CUSHION_OUT
		}
		facing = math.atan2(f.out.x, f.out.y)
		place = p.spot.at.xz + away * f.out - ASIDE * [2]f64{f.out.y, -f.out.x}
		down = -math.atan2(w.chase.height - p.spot.at.y - vending.DRINK_GRIP, away)
		f.tilt = -math.atan2(EYE_HEIGHT - p.spot.at.y - vending.DRINK_GRIP, away)
	} else {
		m := vending.machines[p.machine]
		facing = m.side * math.PI / 2
		place = vending.place_of(m, {p.drop.at.x - ASIDE, 0, AWAY}).xz
	}
	distance: f64
	distance, traveled = walk_to(w, place, dt)
	turn := wrap_angle(facing - player.facing)
	rotation = steps_steer(&w.steps, dt, turn)
	player.facing += rotation
	aim, haste := facing, 4.
	if is_keeping(p^) {
		// They look at it, also from beside it.
		from := player.position - p.spot.at.xz
		aim, haste = math.atan2(from.x, from.y), 9
	}
	f.is_there ||= distance < .04 && abs(turn) < .1 || f.age > LONGEST_WAY
	if w.chase.mode == .First_Person {
		player.aim += wrap_angle(aim - player.aim) * (1 - math.exp(-haste * dt))
		player.tilt = damp(player.tilt, down if p.age < taken else f.tilt, 5, dt)
	}
	// They may still be walking when they decide to take it up.
	leaves := wants_away && f.is_quiet
	f.is_quiet ||= !wants_away
	is_reaching := p.age > reaches && p.age < taken
	if p.stage != .Paid && !is_keeping(p^) || leaves && !is_reaching {
		f.is_on, f.is_quiet = false, false
	}
	return
}

// Start with that once the drink is on its way. In a stream the lens stays on the face.
@(private)
fetch_begin :: proc "contextless" (w: ^World, wants_away: bool) {
	p := &w.purchase
	f := &p.fetch
	if is_keeping(p^) {
		return // Already.
	}
	f.is_quiet ||= !wants_away
	if f.is_on || !f.is_quiet || wants_away || p.age < FETCHED_FROM || w.sitting.stage != .None || w.chase.mode == .Stream || !is_at_tray(w) {
		return
	}
	f^ = {is_on = true, is_quiet = true, tilt = w.player.tilt}
}

@(private, require_results)
bends_down :: proc "contextless" (p: Purchase) -> bool {
	return p.fetch.is_on && p.age < (KEPT_AT if is_keeping(p) else TAKEN_AT)
}

// The hand is free for the next one from the bag.
@(private)
draw_next :: proc "contextless" (p: ^Purchase) {
	p.stage, p.age = .None, 0
	if p.bagged > 0 {
		p.bagged -= 1
		p.stage, p.held = .Drawn, p.bag[p.bagged]
	}
}

@(private, require_results)
closed :: proc "contextless" (s: Stock) -> Carried {
	return {drink = s.drink, left = f64(s.left) / (1 if s.drink in vending.CANS else SERVINGS)}
}

@(private, require_results)
within :: proc "contextless" (span: [2]f64, age: f64) -> f64 {
	return math.smoothstep(span[0], span[1], age)
}

// The left hand and the cap `age` seconds after starting to open a bottle. Unless it `closes`,
// the hand stays away.
@(private)
unscrew :: proc "contextless" (hands: ^Hands, carried: ^Carried, age: f64, closes: bool) {
	// The way back on is the way off, backwards.
	SCREWED_AT :: CAP_ON[1] + UNSCREW_TIME
	is_closing := closes && age > RETURNS[0]
	t := SCREWED_AT - age if is_closing else age - UNSCREWS_AT
	turn := clamp(math.floor(t / TURN_TIME), 0, vending.CAP_TURNS - 1)
	since := t - turn * TURN_TIME
	forward := within({0, TWIST_TIME}, since)
	hands.twist = 2 * forward - 1
	hands.gripping = 1
	if turn < vending.CAP_TURNS - 1 {
		LOOSENS, LOOSE :: .08, .5
		hands.twist -= 2 * within({TWIST_TIME, TURN_TIME}, since)
		hands.gripping -= LOOSE * (within({TWIST_TIME, TWIST_TIME + LOOSENS}, since) - within({TURN_TIME - LOOSENS, TURN_TIME}, since))
	}
	// It comes to the cap and leaves it with open fingers.
	hands.gripping *= within({-.1, 0}, t)
	carried.turned = (turn + forward) / vending.CAP_TURNS

	hands.opening = within({0, .35}, age) - within(LEAVES, age)
	carried.uncapped = within(CAP_OFF, age)
	if closes {
		hands.opening += within(RETURNS, age) - within({SCREWED_AT + .06, CLOSED_AT}, age)
		carried.uncapped -= within(CAP_ON, age)
	}
}

// A button that sells stays lit. One that refuses blinks.
@(private, require_results)
pressed_button :: proc "contextless" (touch: Touch) -> (b: Button) {
	FALLS, RELEASED :: .07, .16
	BLINK :: .2
	b = {place = touch.button, is_refused = touch.is_refused}
	b.pressed = within({PRESSED_AT - FALLS, PRESSED_AT}, touch.age) - within({PRESSED_AT + RELEASED, PRESSED_AT + RELEASED + FALLS}, touch.age)
	since := touch.age - PRESSED_AT
	if since >= 0 && (!touch.is_refused || math.mod(since, BLINK) < BLINK / 2) {
		b.lit = 1 - within({LIT_FOR - .2, LIT_FOR}, touch.age)
	}
	return
}

@(private)
purchase_update :: proc "contextless" (w: ^World, dt: f64) {
	p, out := &w.purchase, &w.output
	now :: proc "contextless" (before, after, moment: f64) -> bool {
		return before <= moment && after > moment
	}
	out.drink_sounds = {}
	out.button = nil
	out.carried = nil
	out.flap = nil
	out.knocks = {}
	hands: Hands
	out.kept = {}
	for k in w.kept {
		append(&out.kept, kept_drink(k))
	}
	if touch, ok := &p.touch.?; ok {
		before := touch.age
		touch.age += dt
		if now(before, touch.age, PRESSED_AT) {
			out.drink_sounds += {.Refused if touch.is_refused else .Paid}
		}
		hands.button = touch.at
		hands.touching = math.smoothstep(0.0, PRESSED_AT, touch.age) - math.smoothstep(PRESSED_AT + .1, TOUCHED_FOR, touch.age)
		out.button = pressed_button(touch^)
		if touch.age >= LIT_FOR {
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
		m := vending.machines[p.machine]
		if now(before, p.age, RELEASED_AT) {
			out.drink_sounds += {.Released}
			p.drop, p.is_dropped = drop_from(p.slot, p.drink), true
		}
		if p.puts_away && p.age < PUT_AWAY_AT {
			out.carried = closed(p.bag[p.bagged - 1])
			hands.raised = 1 - math.smoothstep(0.0, PUT_AWAY_AT, p.age)
		}
		is_ready := is_still(p.drop) && is_at_tray(w) && (p.fetch.is_there && p.fetch.is_on || w.chase.mode == .Stream)
		if before <= REACHES_FROM && !is_ready {
			p.age = min(p.age, REACHES_FROM)
		}
		if p.is_dropped {
			hands.tray = vending.place_of(m, p.drop.at)
			carried := closed(p.held)
			carried.loose = 1 - within(GRASPED, p.age)
			if carried.loose > 0 {
				carried.lying = lying(m, p.drop)
			}
			out.carried = carried
		}
		if p.age >= TAKEN_AT {
			hands.raised = math.smoothstep(TAKEN_AT, RAISED_AT, p.age)
			hands.reaching = 1 - hands.raised
		} else if p.age > REACHES_FROM {
			hands.reaching = math.smoothstep(REACHES_FROM, TAKEN_AT, p.age)
		}
		if p.age >= RAISED_AT {
			p.stage, p.age = .Held, 0
		}
	case .Drawn:
		out.carried = closed(p.held)
		hands.raised = math.smoothstep(0.0, DRAWN_AT, p.age)
		if p.age >= DRAWN_AT {
			p.stage, p.age = .Held, 0
		}
	case .Held:
		out.carried = closed(p.held)
		hands.raised = 1
	case .Opened:
		is_can := p.drink in vending.CANS
		sips := CAN_SIPS if is_can else BOTTLE_SIPS
		is_last := p.left == 1
		is_new := is_can || p.left == SERVINGS
		if is_new && now(before, p.age, sips.opens) {
			out.drink_sounds += {.Opened} // Later there is no seal to break.
		}
		for gulp in sips.gulps {
			if now(before, p.age, gulp) {
				out.drink_sounds += {.Gulped}
			}
		}
		if is_last && p.age >= sips.thrown[1] {
			draw_next(p)
			break
		}
		if p.age >= CLOSED_AT {
			p.left -= 1
			p.stage, p.age = .Held, 0
			out.carried = closed(p.held)
			hands.raised = 1
			break
		}
		carried := closed(p.held)
		swallowed := (p.age - sips.gulps[0]) / (sips.gulps[2] + .2 - sips.gulps[0])
		carried.left -= clamp(swallowed, 0, 1) / (1 if is_can else SERVINGS)
		hands.raised = 1 - (within(sips.thrown, p.age) if is_last else 0)
		hands.sipping = within(sips.rises, p.age) - within(sips.sinks, p.age)
		if is_can {
			hands.opening = within({0, .35}, p.age) - within(TAB_LEFT, p.age)
			hands.lifting = within(TAB_RISES, p.age) - within(TAB_FALLS, p.age)
			carried.lifted = hands.lifting
			carried.torn = within(TEARS, p.age)
		} else {
			unscrew(&hands, &carried, p.age, !is_last)
		}
		out.carried = carried
	case .Left, .Taken:
		keep_update(w, before, &hands)
	}
	if w.timeline.age > 0 {
		p.is_dropped = false
	}
	if p.is_dropped {
		// The hand is at the flap for the last part of its way.
		is_there := p.stage == .Paid && p.age < GRASPED[0]
		out.knocks = drop_update(&p.drop, dt, within({.55, .9}, hands.reaching), is_there)
		m := vending.machines[p.machine]
		hinge := vending.FLAP_HINGE
		out.flap = Flap{vending.place_of(m, {vending.TRAY.x, hinge.y, hinge.x}), m.side, p.drop.flap}
		p.is_dropped = p.stage == .Paid || !flap_rests(p.drop)
	}
	out.hands = hands
	out.card = p.card
	aim, ok := purchase_aim(w)
	out.offer = aim.offer if ok else nil
	if ok && out.button == nil {
		AIMED :: .38
		out.button = Button{place = aim.button, lit = AIMED}
	}
	out.keep, _, _ = keep_aim(w)
	if ok {
		out.keep = {}
	}
	out.can_drink = p.stage == .Held && p.touch == nil
}
