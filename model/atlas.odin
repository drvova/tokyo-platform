#+private
package model

import "core:mem"
import "core:slice"

// Around each picture, with its border repeated so that filtering finds nothing else.
ATLAS_MARGIN :: 4

// Where a picture is on a larger one that many signs share.
Slot :: struct {
	sheet:            Picture,
	using at:         [2]int,
	width, height:    int,
}

// Pictures on sheets, by the picture. 2126 reuses the sheets of 2026.
slots: map[Picture_Id]Slot

Rectangle :: struct {
	x, y, width, height: int,
}

@(private="file")
Sheet :: struct {
	free:   [dynamic]Rectangle, // May overlap.
	placed: [dynamic]Slot,
	names:  [dynamic]Picture_Id,
	extent: [2]int,
}

// Put pictures that are not on a sheet yet onto as few as possible, each as low as it
// fits.
pack :: proc(pictures: []Picture) {
	if slots == nil { // In the allocator of the caller.
		slots = make(map[Picture_Id]Slot)
	}
	context.allocator = context.temp_allocator
	fresh := make([dynamic]Picture)
	for p in pictures {
		if p.id not_in slots {
			append(&fresh, p)
		}
	}
	slice.stable_sort_by_cmp(fresh[:], proc(a, b: Picture) -> slice.Ordering {
		area_a, area_b := a.size.x * a.size.y, b.size.x * b.size.y
		if area_a != area_b {
			return slice.cmp(area_b, area_a)
		}
		return slice.cmp(max(b.size.x, b.size.y), max(a.size.x, a.size.y))
	})

	sheets := make([dynamic]Sheet)
	for p in fresh {
		width, height := int(p.size.x) + 2 * ATLAS_MARGIN, int(p.size.y) + 2 * ATLAS_MARGIN
		target := -1
		spot := [2]int{0, max(int)}
		for sheet, i in sheets {
			for free in sheet.free {
				fits := width <= free.width && height <= free.height
				if fits && (free.y < spot.y || free.y == spot.y && free.x < spot.x) {
					target = i
					spot = {free.x, free.y}
				}
			}
		}
		if target < 0 {
			target = len(sheets)
			spot = 0
			append(&sheets, Sheet{})
			append(&sheets[target].free, Rectangle{0, 0, atlas_size, atlas_size})
		}
		sheet := &sheets[target]
		append(&sheet.names, p.id)
		append(&sheet.placed, Slot{at = spot + ATLAS_MARGIN, width = int(p.size.x), height = int(p.size.y)})
		sheet.extent = {max(sheet.extent.x, spot.x + width), max(sheet.extent.y, spot.y + height)}
		occupy(&sheet.free, {spot.x, spot.y, width, height})
	}
	for sheet in sheets {
		size := [2]i32{
			i32(min(atlas_size, mem.align_forward_int(sheet.extent.x, 16))),
			i32(min(atlas_size, mem.align_forward_int(sheet.extent.y, 16))),
		}
		id := painter.new_sheet(size)
		for slot, i in sheet.placed {
			slot := slot
			slot.sheet = {id = id, size = size, srgb = true, anisotropy = 8}
			painter.place(id, sheet.names[i], {i32(slot.x), i32(slot.y)}, {i32(slot.width), i32(slot.height)}, ATLAS_MARGIN)
			slots[sheet.names[i]] = slot
		}
	}
}

// Keep the largest rectangles around what is taken.
@(private="file")
occupy :: proc(free: ^[dynamic]Rectangle, taken: Rectangle) {
	pieces := make([dynamic]Rectangle)
	for r in free {
		right, bottom := r.x + r.width, r.y + r.height
		taken_right, taken_bottom := taken.x + taken.width, taken.y + taken.height
		if taken.x >= right || taken_right <= r.x || taken.y >= bottom || taken_bottom <= r.y {
			append(&pieces, r)
			continue
		}
		if taken.x > r.x {
			append(&pieces, Rectangle{r.x, r.y, taken.x - r.x, r.height})
		}
		if taken_right < right {
			append(&pieces, Rectangle{taken_right, r.y, right - taken_right, r.height})
		}
		if taken.y > r.y {
			append(&pieces, Rectangle{r.x, r.y, r.width, taken.y - r.y})
		}
		if taken_bottom < bottom {
			append(&pieces, Rectangle{r.x, taken_bottom, r.width, bottom - taken_bottom})
		}
	}
	clear(free)
	search: for a, i in pieces {
		for b, j in pieces {
			if i != j && a.x >= b.x && a.y >= b.y && a.x + a.width <= b.x + b.width && a.y + a.height <= b.y + b.height {
				continue search
			}
		}
		append(free, a)
	}
}
