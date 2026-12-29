package model

// Nothing has power anymore. Changes the materials themselves, so 2026 cannot be gathered
// after this.
@(private)
switch_off :: proc(node: ^Node) {
	switch &finish in node.finish {
	case Paint:
		if finish == DAYLIGHT {
			finish.color = 0xc9e6cf // Of a green summer.
			break
		}
		if finish.glow > 1 {
			finish.color = 0x8e8b79
		}
		finish.glow = 0
	case ^Material:
		if finish.organic {
			break
		}
		if finish.glow > 1.8 && finish.glow_map != nil {
			finish.tint *= .038
		}
		finish.glow = 0
		finish.glow_map = nil
		// Many parts share a material.
		if finish.aging > 0 {
			finish.opacity = min(finish.opacity * finish.aging, 1)
			finish.relief *= finish.aging
			finish.aging = 0
		}
	}
	for child in node.children {
		switch_off(child)
	}
}
