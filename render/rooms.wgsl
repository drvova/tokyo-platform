// Interior mapping: the rooms behind the windows of the city, which have no geometry. A ray goes on
// from the glass to the walls of a box behind it, past the furniture and the curtains.

const ROOM = vec3f(3.1, 3.1, 3.8); // Width, height and depth in meters, of about every bay.
const CURTAIN = .05; // How deep into the room it hangs, as shares of the depth.
const FURNITURE = .5;

struct Room {
  color: vec3f, // What daylight finds.
  light: vec3f, // What the lamps show.
}

fn chance(room: f32, i: f32) -> f32 {
  return fract(sin(room * 12.9898 + i * 78.233) * 43758.5453);
}

// What is seen through the glass at `at`, from the lower left of the bay, by a ray that runs to the
// right, up and inwards. `room` tells the rooms apart, and `pixel` is how much of the bay one covers.
fn room_behind(at: vec2f, ray: vec3f, room: f32, is_office: bool, lit: f32, pixel: f32) -> Room {
  let step_in = ray / ROOM;
  let d = select(step_in, vec3f(.0001), abs(step_in) < vec3f(.0001));
  let entry = vec3f(at, 0);
  let to_wall = (step(vec3f(), d) - entry) / d;
  let t = min(to_wall.x, min(to_wall.y, to_wall.z));
  var hit = entry + d * t;

  let plaster = mix(vec3f(.76, .7, .6), vec3f(.6, .66, .65), chance(room, 1));
  var color = plaster * .85;
  if (t == to_wall.y) {
    color = select(select(vec3f(.36, .22, .12), vec3f(.27, .3, .33), is_office), vec3f(.8), d.y > 0);
  } else if (t == to_wall.z) {
    // A door or a shelf, and a picture beside it.
    let left = .1 + .5 * chance(room, 2);
    let tall = .45 + .3 * chance(room, 3);
    let is_shelf = hit.x > left && hit.x < left + .3 && hit.y < tall;
    let print = abs(vec2f(hit.x - fract(left + .55), hit.y - .58)) - vec2f(.09, .07);
    color = select(plaster, vec3f(.25, .16, .1) + .2 * chance(room, 4), is_shelf);
    color = select(color, vec3f(.2, .3, .38), max(print.x, print.y) < 0);
  }
  let place = entry + d * (FURNITURE / d.z);
  if (FURNITURE / d.z < t) {
    let from_middle = abs(place.x - .3 - .4 * chance(room, 5));
    let is_seat = from_middle < .26 && place.y < .26;
    // A plant at home, screens at work.
    let above = vec2f(from_middle - .1, abs(place.y - .33) - .07);
    if (is_seat || max(above.x, above.y) < 0) {
      hit = place;
      color = select(vec3f(.08, .12, .06), mix(vec3f(.3, .13, .09), vec3f(.13, .18, .25), chance(room, 6)), is_seat);
    }
  }

  let lamp = vec3f(.5, .95, .5);
  let away = (hit - lamp) * ROOM;
  let bulb = select(vec3f(1, .52, .2), vec3f(1, .78, .52), is_office) * lit;
  var light = color * bulb * 2.6 / (.7 + dot(away, away));
  light += bulb * 2 * step(length(away.xz), .3) * step(.99, hit.y);
  color *= .55 * exp(-2 * hit.z);

  // Folds and slats finer than a pixel fade to their average.
  let cloth = entry + d * (CURTAIN / d.z);
  let detail = 1 - smoothstep(.004, .016, pixel);
  let drawn = select(.1 + .22 * chance(room, 7), 1., chance(room, 8) < .25);
  let is_covered = select(abs(cloth.x - .5) > .5 - drawn, 1 - cloth.y < .16 + .6 * chance(room, 7), is_office);
  if (is_covered) {
    let wave = select(sin(cloth.x * 95 + 2 * sin(cloth.x * 23)), sin(cloth.y * 210), is_office);
    let fabric = mix(vec3f(.62, .57, .48), vec3f(.47, .53, .52), chance(room, 9)) * (.8 + .2 * wave * detail);
    color = fabric * .6;
    light = fabric * bulb * .8;
  }
  return Room(color, light);
}
