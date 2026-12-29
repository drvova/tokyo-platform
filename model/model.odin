package model

import "../stairs"
import "../vending"

// The height of the water that floods the tracks in 2126.
TRACK_WATER :: -.5
// And of what has seeped into the concourse, which people still wade through.
HALL_WATER :: stairs.FLOOR + .16

// How long the train is. Matches station.wgsl.
TRAIN_LENGTH :: 240
// Where the line runs beside the platform.
TRAIN_X :: -5.99

// A hole in the roof of 2126 above one side of the platform, -1 or 1, along it.
Gap :: struct {
	side, from, to: f64,
}

@(rodata)
roof_gaps := [?]Gap{
	{1, -44, -32},
	{1, -25, -15},
	{1, -12, 10.8},
	{1, 14, 24},
	{1, 29, 45},
	{-1, -39, -33},
	{-1, -30, -21},
	{-1, -8, 6},
	{-1, 9, 16},
	{-1, 23, 36},
	{-1, 42, 50},
}

// Parts under `root`, to be passed to `gather`.
Scene :: struct {
	root:      ^Node,
	local:     ^Node, // The platform across the tracks.
	equipment: ^Node, // Signs, benches and machines on both.
}

// Builds a part of a scene that has a root, after the ones before it. The page can
// breathe in between.
Step :: proc(scene: ^Scene)

@(rodata)
station := [?]Step{
	proc(scene: ^Scene) {
		scene.local = opposite(scene.root)
		build_deck(scene.root)
		build_canopy(scene.root)
	},
	proc(scene: ^Scene) {
		build_rails(scene.root)
	},
	proc(scene: ^Scene) {
		build_city(scene.root)
	},
	proc(scene: ^Scene) {
		build_streets(scene.root)
	},
	proc(scene: ^Scene) {
		scene.equipment = build_station(scene.root, scene.local)
	},
}

@(rodata)
train := [?]Step{
	proc(scene: ^Scene) {
		build_train(scene.root)
	},
}

// Turns the scene of `station` into the same place a hundred years later. Whoever walks
// in it keeps the same space.
@(rodata)
ruins := [?]Step{
	proc(scene: ^Scene) {
		damage_roof(scene.root)
		after_station(scene.root, scene.equipment)
	},
	proc(scene: ^Scene) {
		after_rails(scene.root)
	},
	proc(scene: ^Scene) {
		after_city(scene.root)
	},
	proc(scene: ^Scene) {
		grow_over(scene.root)
		build_rubble(scene.root)
	},
	proc(scene: ^Scene) {
		switch_off(scene.root)
		plant_pond(scene.root)
		plant_river_grass(scene.root)
	},
}

Goods_Part :: enum {
	Label,
	Rest, // That is painted.
	Cap, // Or the tab of a can.
}

// One of each drink that the vending machines sell, standing on Y = 0. The bottles themselves
// are clear, and not among these.
goods: [vending.Drink][Goods_Part]Batch

// Forget everything built so far, before its memory goes away. Pictures stay.
forget :: proc() {
	slots = nil
	shapes = {}
	obstacles = nil
	lamps = nil
	looking_glasses = nil
	goods = {}
	forget_carvings()
	forget_letters()
}
