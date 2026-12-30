// What the eclipse does to surfaces and lamps. It sweeps along the platform from
// where the train met the viewer.

// Seconds after the crossing starts. Match sim/timeline.odin.
const REVEAL = 2.05;
const COLLAPSE = 12.25;

// Light leaving a surface, by where it came from.
struct Lit {
  key: vec3f, // The sun.
  bounce: vec3f, // The station and sky.
}

fn eclipsed(s: Surface, light: Lit) -> vec3f {
  return stationEclipse_0(s.position, s.normal, s.color, light.key, light.bounce,
    vec3f(frame.seconds, frame.disk, frame.crossing_z));
}

fn electricity(position: vec3f) -> vec3f {
  return stationElectricity_0(position, vec3f(frame.seconds, frame.disk, frame.crossing_z));
}
