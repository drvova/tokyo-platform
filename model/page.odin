package model

// What the page does with its canvases for the model.
Page :: struct {
	// Draw what `name` stands for in src/pictures.ts on a new canvas.
	paint:     proc "contextless" (name: string, seed: ^Random, size: ^[2]i32) -> Picture_Id,
	new_sheet: proc "contextless" (width, height: i32) -> Picture_Id,
	// Copy a picture to `x` and `y` on a sheet, and repeat its border around it.
	place:     proc "contextless" (sheet, picture: Picture_Id, x, y, margin: i32),
}

// Set these before building anything.
page: Page
// The width and height of the sheets that signs are gathered on. The default holds two
// signs of 2048 pixels side by side.
atlas_size := 4160
