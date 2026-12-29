// Models the manufactured parts of the station with Sculta (https://github.com/wrong-nebula/sculta), whose
// solids are exact and closed, and saves them for model/kit.odin:
//   npm run fittings
// Sculta has Z up and the model Y, so that x, y and z here are x, -z and y there.
//
// The file has each part in the order of `Carving` there, as in scripts/kit.js: how many vertices and
// indices it has, then the positions, normals and UVs as floats, and the indices.
import {readFile, writeFile} from 'node:fs/promises';
import {loadSculta} from 'sculta-3d';

const OUTPUT = 'model/fittings.bin';

// `Leg`, `Foot`, `Seat` and what is of the gates stand on the floor, and the `Flap` turns around its
// origin. `Anchor`, `Bolt` and `Button` start where they are screwed down, `Rail_Bracket` where it holds
// the rail. What follows `Button` faces
// +z in the model or hangs from a ceiling. The others are around the middle of the armrest's own parts, where 2126 looks for them.
const PARTS = ['Leg', 'Foot', 'Anchor', 'Bracket', 'Rear_Arm', 'Front_Arm', 'Pad', 'Bolt', 'Seat',
  'Gate_Body', 'Gate_Plinth', 'Gate_Top', 'Flap', 'Rail_Bracket', 'Button',
  'Button_Ring', 'Handle', 'Clock_Case', 'Clock_Rim', 'Dial', 'Lever', 'Cup', 'Tray', 'Screen', 'Bin_Rim', 'Speaker', 'Dome_Base',
  'Wheelset', 'Bogie_Side', 'Air_Spring', 'Under_Case', 'Roof_Shell', 'Aircon', 'Pan_Head', 'Gangway', 'Long_Seat', 'Strap',
  'Door_Lamp', 'Skirt', 'Coupler', 'Headlight', 'Wiper',
  'Rail', 'Rail_Head', 'Fishplate', 'Rail_Seat', 'Rail_Clips', 'Beacon', 'Track_Box', 'Insulator', 'Line_Post', 'Pole_Band', 'Pole_Cabinet', 'Signal_Head',
  'Lamp_Housing', 'Post_Shoe', 'Cabinet_Door',
  'Guard', 'Leaf_Frame', 'Leaf_Gasket', 'Hatch', 'Panel_Cap', 'Cabinet_Cap', 'Poster_Frame',
  'Display_Post', 'Display_Foot', 'Display_Frame', 'Display_Crown', 'Stair_Post', 'Parapet_Panel', 'Collar', 'Batten', 'Exit_Frame',
  'Water_Tank', 'Roof_Unit', 'Transformer', 'Street_Lamp',
  'Rafter', 'Splice', 'Brace', 'Beam_End', 'Pipe_Clip', 'Drink_Button', 'Coping', 'Pipe_Post', 'Wall_Unit', 'Antenna', 'Roof_Door', 'Slot',
  'Reader', 'Pan_Base',
  'Machine_Body', 'Machine_Header', 'Flap_Frame', 'Bin_Body', 'Tray_Side', 'Gutter', 'Truss_Chord', 'Pole_Foot', 'Truss_Head',
  'Board_Lamp', 'Cross_Arm', 'Pole_Box', 'Lantern_Cap', 'Lantern_Glass', 'Arch_Pier', 'Stop_Housing', 'Nosing', 'Parapet_Cap',
  'Exit_Case', 'End_Post',
  'Ticket_Body', 'Ticket_Shelf', 'Fence_Bar', 'Lens_Hood', 'Ladder', 'Relay_Case', 'Cable_Box', 'Pipe_Hanger', 'Corner_Guard', 'Curb',
  'Balcony_Slab', 'Balcony_Wall', 'Balcony_Rail', 'Balcony_Post', 'Parapet', 'Roof_Trim', 'Story_Band', 'Window_Trim', 'Sign_Case', 'Office_Rib',
  'Bottle', 'Bottle_Cap', 'Can', 'Pay_Panel', 'Bill_Slot', 'Lock', 'Bin_Front', 'Bin_Well', 'Clock_Glass',
  'Doughnut', 'Locker_Door',
  'Shop_Shelf', 'Cooler_Body', 'Cooler_Grille', 'Cooler_Shelf', 'Pastry_Case', 'Snack_Tray', 'Till_Base', 'Till_Stand',
  'Till_Screen', 'Counter_Top', 'Counter_Slat', 'Magazine_Rack', 'Noodle_Cup', 'Lunch_Box', 'Snack_Box', 'Shutter_Rail',
  'Fascia', 'Locker_Case', 'Locker_Crown', 'Key_Tag', 'Screen_Case',
  'Stall_Wall', 'Stall_Post', 'Stall_Door', 'Stall_Foot', 'Toilet_Pan', 'Toilet_Seat', 'Toilet_Lid', 'Toilet_Tank', 'Tank_Spout',
  'Washlet', 'Washlet_Panel', 'Paper_Holder', 'Paper_Roll', 'Urinal', 'Sensor_Plate', 'Urinal_Screen', 'Vanity',
  'Tap', 'Soap', 'Hand_Dryer', 'Baby_Table', 'Waste_Bin', 'Mirror_Frame', 'Doorway', 'Toilet_Sign_Case'];
// A drink from its outline in vending/vending.odin, where the renderer has it from too.
const vending = await readFile(new URL('../vending/vending.odin', import.meta.url), 'utf8');
const lid = vending.match(/^CAN_LID +:: ([\d.]+)$/m)[1];
const outline = name => {
  const [, rings] = vending.match(new RegExp(`^${name} := \\[\\?\\]\\[2\\]f64\\{(.*?)\\}\\n`, 'ms'));
  return [...rings.replace('CAN_LID', lid).matchAll(/\{([\d.]+), ([\d.]+)\}?/g)].map(([, y, radius]) => `(${radius},${y})`).join(', ');
};

// An ellipse as a section to loft through.
const oval = (width, depth, y, x = 0) => `[${Array.from({length: 20}, (_, i) => {
  const turn = i * Math.PI / 10;
  return `(${(x + width * Math.cos(turn)).toFixed(5)},${(y + depth * Math.sin(turn)).toFixed(5)})`;
}).join(', ')}]`;
const basin = x => `loft([(0.735,${oval(.09, .055, -.21, x)}), (0.75,${oval(.16, .1, -.21, x)}), (0.8,${oval(.2, .13, -.21, x)}), (0.86,${oval(.215, .143, -.21, x)})])`;

const CODE = `
_rim = [(-0.478,0.028), (0.478,0.028), (0.478,0.056,0.008), (0.385,0.056,0.02), (0.33,0.085,0.03), (0.285,0.155,0.06), (0.325,0.235,0.05), (0.45,0.277,0.012), (0.45,0.301), (-0.45,0.301), (-0.45,0.277,0.012), (-0.325,0.235,0.05), (-0.285,0.155,0.06), (-0.33,0.085,0.03), (-0.385,0.056,0.02), (-0.478,0.056,0.008)]
_opening = [(-0.232,0.088,0.025), (0.232,0.088,0.025), (0.212,0.155,0.05), (0.245,0.238,0.02), (-0.245,0.238,0.02), (-0.212,0.155,0.05)]
Leg = extrude2d(fillet2d(_rim, segs=4) | cut2d(fillet2d(_opening, segs=4)), -0.026, 0.026, plane="yz") | bevel(sharp, 0.0026) | smooth(angle=40)
Foot = revolve([(0,0), (0.05,0), (0.052,0.004), (0.045,0.02), (0.03,0.029), (0,0.029)], segs=20) | smooth(angle=40)
Anchor = cyl(0.017, 0.003, segs=20, z0=0) | add(cyl(0.013, 0.011, segs=6, z0=0.003)) | add(cyl(0.007, 0.007, segs=12, z0=0.014)) | smooth(angle=30)
Bracket = extrude2d(fillet2d([(-0.069,-0.062), (0.069,-0.062), (0.069,-0.01,0.02), (0.05,0.062,0.018), (-0.05,0.05,0.018), (-0.069,-0.01,0.02)], segs=4), -0.0195, 0.0195, plane="yz") | bevel(sharp, 0.004, segs=2) | smooth(angle=40)
Rear_Arm = sweep(ellipse2d(0.02, 0.014, segs=14), bezier([(0,-0.0555,-0.1035), (0,-0.06,0), (0,0.03,0.02), (0,0.0555,0.1035)], segs=9), scale_end=0.8) | smooth(angle=50)
Front_Arm = sweep(ellipse2d(0.02, 0.014, segs=14), bezier([(0,0.048,-0.0965), (0,0.052,0), (0,-0.025,0.02), (0,-0.048,0.0965)], segs=9), scale_end=0.8) | smooth(angle=50)
Pad = extrude2d(fillet2d([(-0.1775,-0.034,0.012), (-0.15,-0.0225,0.03), (0.17,-0.0225,0.012), (0.1775,0.012,0.012), (0.1,0.0225,0.1), (-0.13,0.0225,0.05), (-0.1775,0.004,0.02)], segs=4), -0.025, 0.025, plane="yz") | bevel(sharp, 0.007, segs=3) | smooth(angle=50)
Bolt = revolve([(0,0), (0.0125,0), (0.0125,0.0016), (0.0098,0.0016), (0.0095,0.0035), (0.0075,0.006), (0.005,0.007), (0,0.007)], segs=16) | cut(cyl(0.0042, 0.01, segs=6, z0=0.0035)) | smooth(angle=30)
Seat = load("seat.obj") | subsurf(1) | smooth(angle=60)
Gate_Body = extrude2d(rect2d(0.24, 1.7, r=0.06, segs=6), 0.08, 0.99) | smooth(angle=30)
Gate_Plinth = extrude2d(rect2d(0.2, 1.64, r=0.05, segs=5), 0, 0.08) | smooth(angle=30)
Gate_Top = extrude2d(rect2d(0.256, 1.716, r=0.068, segs=6), 0.99, 1.03) | bevel(top_rim, 0.012, segs=3) | smooth(angle=40)
Flap = extrude2d(fillet2d([(0.012,-0.21,0.02), (0.3,-0.17,0.12), (0.425,0.02,0.09), (0.4,0.21,0.06), (0.012,0.21,0.02)], segs=6), -0.014, 0.014, plane="xz") | bevel(sharp, 0.004) | add(cyl(0.021, 0.46, segs=16)) | smooth(angle=40)
Rail_Bracket = tube([(0,0,0), (0,0,-0.045), (0.004,0,-0.072), (0.016,0,-0.092), (0.036,0,-0.102), (0.099,0,-0.104)], r=0.011) | add(cyl(0.034, 0.007, segs=20, axis=x), at=(0.0955,0,-0.104)) | smooth(angle=40)
Button = revolve([(0,0), (0.03,0), (0.03,0.012), (0.044,0.014), (0.047,0.02), (0.043,0.028), (0.028,0.034), (0,0.036)], segs=24) | smooth(angle=60)
Button_Ring = revolve([(0.056,0), (0.084,0), (0.084,0.018), (0.079,0.026), (0.066,0.026), (0.056,0.016)], segs=28) | cut(cyl(0.056, 0.1)) | rot(90,0,0) | smooth(angle=40)
Handle = tube([(0,0.004,-0.055), (0,-0.022,-0.055), (0,-0.034,-0.049), (0,-0.038,-0.036), (0,-0.038,0.036), (0,-0.034,0.049), (0,-0.022,0.055), (0,0.004,0.055)], r=0.008) | smooth(angle=50)
Clock_Case = revolve([(0,-0.104), (0.258,-0.104), (0.274,-0.099), (0.284,-0.085), (0.284,0.085), (0.274,0.099), (0.258,0.104), (0,0.104)], segs=48) | rot(90,0,0) | smooth(angle=50)
Clock_Rim = revolve([(0.26,0), (0.286,0), (0.294,0.008), (0.293,0.02), (0.284,0.028), (0.272,0.028), (0.262,0.02)], segs=48) | cut(cyl(0.262, 0.1)) | rot(90,0,0) | smooth(angle=50)
Dial = revolve([(0,0), (0.066,0), (0.066,0.006), (0.057,0.01), (0.055,0.035), (0.05,0.041), (0,0.041)], segs=32) | cut(cyl(0.006, 0.06, segs=8), at=[(0.059*cos(2*pi*i/12), 0.059*sin(2*pi*i/12), 0.041) for i in range(12)]) | cut(box(0.011, 0.07, 0.012), at=(0,0,0.041)) | rot(90,0,0) | smooth(angle=35)
Lever = cyl(0.029, 0.03, segs=24, z0=0) | add(extrude2d(fillet2d([(-0.02,-0.013,0.008), (0.05,-0.009,0.006), (0.066,-0.014,0.01), (0.066,0.014,0.01), (0.05,0.009,0.006), (-0.02,0.013,0.008)], segs=4), 0.026, 0.044)) | rot(0,0,-20) | rot(90,0,0) | smooth(angle=35)
Cup = extrude2d(rect2d(0.2, 0.132, r=0.02, segs=5) | cut2d(rect2d(0.168, 0.1, r=0.016, segs=3)), 0, 0.024) | bevel(between(top, sides), 0.003) | rot(90,0,0) | smooth(angle=40)
Tray = extrude2d(rect2d(0.5, 0.17, r=0.024, segs=5) | cut2d(rect2d(0.43, 0.11, r=0.018, segs=4)), 0, 0.026) | bevel(between(top, sides), 0.005) | rot(90,0,0) | smooth(angle=40)
Screen = extrude2d(rect2d(0.6, 0.47, r=0.026, segs=5) | cut2d(rect2d(0.53, 0.395, r=0.012, segs=4)), 0, 0.032) | bevel(between(top, sides), 0.006) | rot(90,0,0) | smooth(angle=40)
Bin_Rim = revolve([(0.081,0), (0.106,0), (0.113,0.005), (0.112,0.013), (0.103,0.022), (0.091,0.022), (0.082,0.013)], segs=32) | cut(cyl(0.082, 0.1)) | rot(90,0,0) | smooth(angle=50)
Speaker = revolve([(0,-0.012), (0.02,-0.012), (0.022,-0.008), (0.036,-0.008), (0.038,-0.012), (0.052,-0.012), (0.054,-0.008), (0.068,-0.008), (0.07,-0.012), (0.084,-0.012), (0.086,-0.008), (0.098,-0.008), (0.1,-0.016), (0.112,-0.016), (0.12,-0.008), (0.12,0), (0,0)], segs=32) | smooth(angle=30)
Dome_Base = revolve([(0,-0.035), (0.064,-0.035), (0.078,-0.03), (0.085,-0.018), (0.085,0), (0,0)], segs=28) | smooth(angle=50)
_wheel = [(0,-0.93), (0.07,-0.93), (0.07,-0.66), (0.12,-0.65), (0.13,-0.585), (0.34,-0.565), (0.36,-0.625), (0.41,-0.625), (0.416,-0.51), (0.442,-0.5), (0.442,-0.472), (0.36,-0.48), (0.34,-0.535), (0.13,-0.52), (0.11,-0.46), (0.08,-0.45)]
Wheelset = revolve(_wheel + [(_wheel[15-i][0], -_wheel[15-i][1]) for i in range(16)], segs=20) | rot(0,90,0) | smooth(angle=35)
Bogie_Side = extrude2d(fillet2d([(-1.45,-0.7,0.05), (-0.8,-0.7,0.08), (-0.5,-0.84,0.1), (0.5,-0.84,0.1), (0.8,-0.7,0.08), (1.45,-0.7,0.05), (1.45,-0.46,0.06), (0.72,-0.46,0.1), (0.42,-0.6,0.1), (-0.42,-0.6,0.1), (-0.72,-0.46,0.1), (-1.45,-0.46,0.06)], segs=4), -0.065, 0.065, plane="yz") | add(cyl(0.17, 0.2, segs=20, axis=x), at=[(0.01,-0.99,-0.68), (0.01,0.99,-0.68)]) | smooth(angle=40)
Air_Spring = revolve([(0,-0.6), (0.2,-0.6), (0.2,-0.54), (0.25,-0.5), (0.26,-0.46), (0.24,-0.42), (0.21,-0.405), (0.24,-0.39), (0.26,-0.35), (0.25,-0.31), (0.2,-0.28), (0,-0.28)], segs=20) | smooth(angle=50)
Under_Case = box(2.3, 2.2, 0.44) | bevel(vertical, 0.05, segs=2) | bevel(bottom_rim, 0.03) | cut(box(0.05, 1.7, 0.022), at=[(s*1.15, 0, -0.12+0.05*i) for s in [-1,1] for i in range(6)]) | smooth(angle=35)
Roof_Shell = extrude2d([(1.4245,2.266), (1.4245,2.37), (1.4,2.47), (1.34,2.55), (1.22,2.615), (1,2.66), (0.6,2.7), (0.2,2.722), (-0.2,2.722), (-0.6,2.7), (-1,2.66), (-1.22,2.615), (-1.34,2.55), (-1.4,2.47), (-1.4245,2.37), (-1.4245,2.266)], -9.775, 9.775, plane="xz") | smooth(angle=40)
Aircon = box(1.84, 4.9, 0.24, z0=2.68) | bevel(vertical, 0.12, segs=3) | bevel(top_rim, 0.05, segs=2) | cut(cyl(0.4, 0.12, segs=28), at=[(0,-1.65,2.92), (0,-0.55,2.92), (0,0.55,2.92), (0,1.65,2.92)]) | cut(box(0.05, 0.1, 0.11), at=[(s*0.92, -2+0.2*i, 2.79) for s in [-1,1] for i in range(21)]) | smooth(angle=35)
Pan_Head = tube([(-0.96,0,-0.16), (-0.9,0,-0.07), (-0.8,0,-0.012), (-0.68,0,0), (0.68,0,0), (0.8,0,-0.012), (0.9,0,-0.07), (0.96,0,-0.16)], r=0.024) | smooth(angle=50)
Gangway = loft([(-0.14+0.028*i, rect2d(1.97-0.09*(i%2), 2.36-0.09*(i%2), r=0.14, segs=3)) for i in range(11)]) | rot(90,0,0) | flat()
Long_Seat = union([extrude2d(fillet2d([(-0.25,-0.08,0.03), (0.25,-0.08), (0.25,0.545,0.03), (0.14,0.545,0.05), (0.1,0.13,0.06), (-0.235,0.09,0.05)], segs=3), -0.226, 0.226, plane="yz") | move(0.47*i,0,0) for i in range(-3,4)]) | smooth(angle=40)
_ring = fillet2d([(-0.07,-0.107,0.018), (0.07,-0.107,0.018), (0,0.016,0.014)], segs=2)
Strap = extrude2d(_ring | cut2d(offset2d(_ring, -0.013)), -0.008, 0.008, plane="xz") | add(box(0.028, 0.02, 0.28, z0=-0.002)) | smooth(angle=40)
Door_Lamp = extrude2d(rect2d(0.056, 0.122, r=0.02, segs=3), 0, 0.042) | bevel(top_rim, 0.005) | rot(90,0,0) | smooth(angle=40)
Skirt = extrude2d([(-1.28,0.126), (-1.28,-0.02), (-1.2,-0.07), (-1,-0.105), (-0.6,-0.135), (0,-0.146), (0.6,-0.135), (1,-0.105), (1.2,-0.07), (1.28,-0.02), (1.28,0.126)], -0.194, 0.194) | bevel(bottom_rim, 0.02) | cut(box(0.66, 0.5, 0.34), at=(0,0,-0.07)) | smooth(angle=30)
Coupler = box(0.36, 0.2, 0.32) | bevel(vertical, 0.03, segs=2) | add(box(0.18, 0.4, 0.18), at=(0,0.25,0)) | add(cone(0.085, 0.045, 0.12, segs=20) | rot(90,0,0), at=(-0.085,-0.15,0)) | cut(cyl(0.078, 0.24, segs=20, axis=y), at=(0.085,-0.1,0)) | smooth(angle=35)
Headlight = extrude2d(rect2d(0.33, 0.18, r=0.045, segs=4) | cut2d(rect2d(0.276, 0.128, r=0.03, segs=4)), 0, 0.034) | bevel(between(top, sides), 0.005) | rot(90,0,0) | smooth(angle=40)
Wiper = cyl(0.03, 0.05, segs=16, axis=y) | add(tube([(0,-0.012,0), (-0.17,-0.03,0.175), (-0.235,-0.024,0.24)], r=0.013)) | add(box(0.734, 0.018, 0.026) | rot(0,-12,0), at=(-0.225,-0.02,0.232)) | smooth(angle=40)
_rail = [(0.072,0), (0.072,0.011), (0.03,0.021), (0.012,0.034), (0.0085,0.06), (0.0085,0.1), (0.014,0.122), (0.03,0.13), (0.03,0.151)]
Rail = extrude2d(_rail + [(-_rail[8-i][0], _rail[8-i][1]) for i in range(9)], -180, 180, plane="xz") | smooth(angle=35)
Rail_Head = extrude2d([(0.0345,0.143), (0.0345,0.157), (0.031,0.165), (0.016,0.169), (-0.016,0.169), (-0.031,0.165), (-0.0345,0.157), (-0.0345,0.143)], -180, 180, plane="xz") | smooth(angle=50)
Fishplate = box(0.052, 0.67, 0.078) | bevel(vertical, 0.01) | bevel(top_rim, 0.006) | add(cyl(0.017, 0.084, segs=6, axis=x), at=[(0,-0.24,0), (0,-0.08,0), (0,0.08,0), (0,0.24,0)]) | smooth(angle=35)
Rail_Seat = box(0.325, 0.187, 0.024) | bevel(vertical, 0.02, segs=2) | bevel(top_rim, 0.004) | add(box(0.018, 0.14, 0.016, z0=0.008), at=[(-0.083,0,0), (0.083,0,0)]) | smooth(angle=35)
_leaf = [(0.053,0.024), (0.066,0.028), (0.088,0.045), (0.112,0.045), (0.131,0.029), (0.145,0.01), (0.153,0.012), (0.139,0.035), (0.117,0.053), (0.084,0.053), (0.062,0.036), (0.052,0.032)]
_clip = extrude2d(_leaf, -0.035, 0.035, plane="xz") | add(union([cyl(0.02, 0.018, segs=6, z0=0.052), cyl(0.01, 0.075, segs=8, z0=0.005)]), at=(0.1,0,0))
Rail_Clips = union([_clip, _clip | rot(0,0,180)]) | smooth(angle=35)
Beacon = box(0.483, 0.414, 0.075) | bevel(vertical, 0.05, segs=3) | bevel(top_rim, 0.018, segs=2) | cut(box(0.012, 0.3, 0.02), at=[(-0.15,0,0.036), (0.15,0,0.036)]) | add(cyl(0.014, 0.014, segs=6, z0=0.034), at=[(-0.195,-0.15,0), (0.195,-0.15,0), (-0.195,0.15,0), (0.195,0.15,0)]) | smooth(angle=35)
Track_Box = box(0.274, 0.429, 0.18) | bevel(vertical, 0.02, segs=2) | add(box(0.312, 0.462, 0.034, z0=0.076) | bevel(vertical, 0.026, segs=2) | bevel(top_rim, 0.012, segs=2)) | add(box(0.02, 0.05, 0.06), at=[(-0.142,-0.12,0.06), (-0.142,0.12,0.06), (0.142,-0.12,0.06), (0.142,0.12,0.06)]) | smooth(angle=35)
def sheds(count, pitch, radius) = revolve([(0,0)] + [q for i in range(count) for q in [(0.04,0.012+pitch*i), (radius,0.016+pitch*i), (radius,0.022+pitch*i), (0.046,0.04+pitch*i)]] + [(0.04,pitch*count+0.004), (0,pitch*count+0.004)], segs=16) | smooth(angle=35)
Insulator = sheds(5, 0.065, 0.105)
Line_Post = sheds(4, 0.06, 0.086)
Pole_Band = cyl(0.162, 0.06, segs=20) | cut(cyl(0.14, 0.1, segs=20)) | add(box(0.05, 0.05, 0.06), at=[(-0.178,0,0), (0.178,0,0)]) | add(cyl(0.012, 0.085, segs=6, axis=y), at=[(-0.184,0,0), (0.184,0,0)]) | smooth(angle=35)
Pole_Cabinet = box(0.1, 0.284, 0.807) | bevel(vertical, 0.014, segs=2) | bevel(top_rim, 0.01) | add(box(0.012, 0.25, 0.75) | bevel(vertical, 0.004), at=(0.052,0,0)) | cut(box(0.03, 0.15, 0.012), at=[(0.058,0,-0.3+0.03*i) for i in range(6)]) | add(box(0.03, 0.02, 0.1), at=(0.066,-0.09,0.05)) | smooth(angle=35)
_visor = extrude2d(circle2d(0.166, segs=24) | cut2d(circle2d(0.154, segs=24)), 0.17, 0.52) | cut(box(0.5, 0.5, 0.6) | rot(-22,0,0), at=(0,-0.29,0.46))
Signal_Head = extrude2d(rect2d(0.566, 1.256, r=0.18, segs=5), -0.18, 0.18) | bevel(top_rim, 0.02, segs=2) | bevel(bottom_rim, 0.02) | add(_visor, at=[(0,-0.357,0), (0,-0.001,0), (0,0.355,0)]) | rot(90,0,0) | smooth(angle=35)
Lamp_Housing = extrude2d([(-0.125,0), (-0.118,0), (-0.098,0.056), (0.098,0.056), (0.118,0), (0.125,0), (0.108,0.066), (0.076,0.082), (0.06,0.16), (-0.06,0.16), (-0.076,0.082), (-0.108,0.066)], -1.367, 1.367, plane="xz") | smooth(angle=30)
_rib = extrude2d([(0.2,-0.135), (0.262,-0.135), (0.262,-0.12), (0.2,0.09)], -0.008, 0.008, plane="xz")
Post_Shoe = extrude2d(rect2d(0.42, 0.42, r=0.015, segs=2), -0.135, 0.135) | bevel(top_rim, 0.008) | add(union([_rib | move(0,o,0) | rot(0,0,90*i) for i in range(4) for o in (-0.09, 0.09)])) | smooth(angle=30)
Cabinet_Door = extrude2d(rect2d(0.297, 0.408, r=0.012, segs=2), -0.011, 0.011) | bevel(top_rim, 0.004) | cut(extrude2d(rect2d(0.24, 0.35, r=0.01, segs=2), 0.007, 0.03)) | cut(box(0.13, 0.008, 0.02), at=[(0,-0.09-0.02*i,0.008) for i in range(4)]) | add(cyl(0.007, 0.07, segs=8, axis=y), at=[(-0.15,-0.13,0.006), (-0.15,0.13,0.006)]) | rot(90,0,0) | smooth(angle=35)
Guard = extrude2d([(-1.2,0.16), (-1.12,-0.02), (-0.7,-0.13), (-0.25,-0.17), (0.25,-0.17), (0.7,-0.13), (1.12,-0.02), (1.2,0.16), (1.16,0.17), (1.09,0.01), (0.69,-0.095), (0.25,-0.135), (-0.25,-0.135), (-0.69,-0.095), (-1.09,0.01), (-1.16,0.17)], -0.67, -0.43) | cut(box(0.62, 0.5, 0.1), at=(0,-0.1,-0.42)) | add(box(0.09, 0.1, 0.44), at=[(-0.82,-0.03,-0.43), (0.82,-0.03,-0.43)]) | smooth(angle=30)
Leaf_Frame = extrude2d(rect2d(1.089, 0.994, r=0.012, segs=2) | cut2d(rect2d(0.989, 0.764, r=0.035, segs=4)), -0.0345, 0.0345) | bevel(between(top, sides), 0.005) | rot(90,0,0) | smooth(angle=35)
Leaf_Gasket = extrude2d(rect2d(1.02, 0.8, r=0.04, segs=4) | cut2d(rect2d(0.965, 0.74, r=0.026, segs=4)), -0.02, 0.02) | rot(90,0,0) | smooth(angle=35)
Hatch = extrude2d(rect2d(0.808, 0.667, r=0.02, segs=3), -0.0465, 0.0465) | bevel(top_rim, 0.006) | cut(extrude2d(rect2d(0.7, 0.56, r=0.03, segs=3), 0.0405, 0.06)) | cut(box(0.24, 0.01, 0.03), at=[(0,-0.19-0.022*i,0.035) for i in range(4)]) | rot(90,0,0) | smooth(angle=35)
Panel_Cap = extrude2d([(-0.129,-0.025), (0.129,-0.025), (0.132,-0.018), (0.132,0.006), (0.122,0.018), (0.07,0.0245), (-0.07,0.0245), (-0.122,0.018), (-0.132,0.006), (-0.132,-0.018)], -0.818, 0.818, plane="yz") | smooth(angle=40)
Cabinet_Cap = extrude2d(rect2d(0.584, 0.317, r=0.022, segs=3), -0.018, 0.017) | bevel(top_rim, 0.009, segs=2) | add(extrude2d(rect2d(0.55, 0.283, r=0.012, segs=2), -0.04, 0)) | smooth(angle=35)
Poster_Frame = extrude2d(rect2d(1.02, 1.38, r=0.012, segs=2) | cut2d(rect2d(0.94, 1.29, r=0.008, segs=2)), 0, 0.05) | bevel(between(top, sides), 0.007) | rot(90,0,0) | smooth(angle=35)
Display_Post = extrude2d(rect2d(0.07, 0.162, r=0.022, segs=3), -1.076, 1.076) | bevel(top_rim, 0.006) | cut(box(0.02, 0.012, 1.9), at=[(-0.035,-0.045,0), (-0.035,0.045,0), (0.035,-0.045,0), (0.035,0.045,0)]) | smooth(angle=35)
Display_Foot = extrude2d(rect2d(0.139, 0.505, r=0.03, segs=3), 0, 0.0455) | bevel(top_rim, 0.008) | add(extrude2d(rect2d(0.092, 0.205, r=0.03, segs=3), 0.03, 0.18) | bevel(top_rim, 0.01)) | smooth(angle=35)
Display_Frame = extrude2d(rect2d(1.82, 1.372, r=0.02, segs=2) | cut2d(rect2d(1.784, 1.306, r=0.012, segs=2)), -0.016, 0.016) | bevel(between(top, sides), 0.005) | add(box(0.024, 1.33, 0.024) | bevel(vertical, 0.004)) | rot(90,0,0) | smooth(angle=35)
Display_Crown = extrude2d([(-0.096,-0.032), (0.096,-0.032), (0.1,-0.024), (0.1,-0.004), (0.086,0.014), (0.045,0.028), (-0.045,0.028), (-0.086,0.014), (-0.1,-0.004), (-0.1,-0.024)], -1.013, 1.013, plane="yz") | smooth(angle=40)
Stair_Post = revolve([(0,0), (0.075,0), (0.075,0.01), (0.036,0.018), (0.028,0.03), (0.028,1.0), (0,1.0)], segs=16) | add(box(0.05, 0.03, 0.07), at=[(0,0,0.83), (0,0,1.0)]) | add(cyl(0.009, 0.014, segs=6, z0=0.006), at=[(0.055,0,0), (-0.055,0,0), (0,0.055,0), (0,-0.055,0)]) | smooth(angle=35)
Parapet_Panel = extrude2d(rect2d(0.586, 0.815, r=0.014, segs=2), -0.013, 0.013) | bevel(top_rim, 0.004) | cut(extrude2d(rect2d(0.5, 0.73, r=0.03, segs=3), 0.006, 0.03)) | rot(90,0,0) | smooth(angle=35)
Collar = revolve([(0,-0.037), (0.05,-0.037), (0.05,-0.029), (0.033,-0.022), (0.03,0.01), (0.036,0.012), (0.036,0.03), (0.024,0.037), (0,0.037)], segs=12) | smooth(angle=35)
Batten = extrude2d([(-0.1,0), (-0.1,-0.018), (-0.07,-0.052), (-0.035,-0.06), (0.035,-0.06), (0.07,-0.052), (0.1,-0.018), (0.1,0)], -0.75, 0.75, plane="xz") | smooth(angle=30)
Exit_Frame = extrude2d(rect2d(2.62, 2.34, r=0.02, segs=2), -0.04, 0.05) | bevel(top_rim, 0.01) | cut(extrude2d(rect2d(2.4, 2.4), -0.1, 0.1), at=(0,-0.14,0)) | rot(90,0,0) | smooth(angle=35)
Water_Tank = revolve([(0,0.1), (0.93,0.1), (0.93,0.25), (0.98,0.27), (0.98,0.31), (0.93,0.33), (0.93,1.05), (0.98,1.07), (0.98,1.11), (0.93,1.13), (0.93,1.78), (0.85,1.92), (0.6,2.02), (0.25,2.07), (0.25,2.13), (0,2.13)], segs=20) | add(box(0.16, 1.8, 0.14), at=[(-0.5,0,0.06), (0.5,0,0.06)]) | smooth(angle=35)
Roof_Unit = extrude2d(rect2d(1.5, 0.88, r=0.05, segs=2), -0.36, 0.45) | bevel(top_rim, 0.03) | cut(cyl(0.3, 0.12, segs=18), at=[(-0.36,0,0.45), (0.36,0,0.45)]) | add(box(0.1, 0.9, 0.14), at=[(-0.55,0,-0.4), (0.55,0,-0.4)]) | cut(box(1.2, 0.05, 0.03), at=[(0,s*0.44,-0.2+0.1*i) for s in [-1,1] for i in range(5)]) | smooth(angle=35)
Transformer = revolve([(0,0), (0.33,0), (0.36,0.03), (0.36,1.05), (0.39,1.06), (0.39,1.13), (0.3,1.19), (0,1.21)], segs=16) | add(union([box(0.07, 0.02, 0.7) | move(0.38,0,0.5) | rot(0,0,22.5*i) for i in range(16)])) | smooth(angle=35)
Street_Lamp = extrude2d(fillet2d([(-0.4,-0.06,0.03), (0.4,-0.06,0.03), (0.4,0,0.03), (0.15,0.085,0.1), (-0.25,0.1,0.1), (-0.4,0.03,0.05)], segs=3), -0.185, 0.185, plane="xz") | smooth(angle=40)
_beam = [(0.0885,-0.19), (0.0885,-0.172), (0.034,-0.166), (0.0195,-0.15), (0.0195,0.15), (0.034,0.166), (0.0885,0.172), (0.0885,0.19)]
Rafter = extrude2d(_beam + [(-_beam[7-i][0], _beam[7-i][1]) for i in range(8)], -2.078, 2.078, plane="yz") | add(box(0.02, 0.158, 0.34), at=[(-1.814+0.668*i,0,0) for i in range(6)]) | smooth(angle=30)
Splice = box(0.438, 0.021, 0.298) | bevel(vertical, 0.004) | add(cyl(0.02, 0.036, segs=6, axis=y), at=[(-0.139+0.124*i,s*0.0185,-0.1+0.19*j) for i in range(3) for j in range(2) for s in [-1,1]]) | smooth(angle=35)
Brace = extrude2d([(-0.0135,-0.042), (0.055,-0.042), (0.055,-0.028), (0.008,-0.024), (0.001,-0.016), (0.001,0.042), (-0.0135,0.042)], -0.676, 0.676, plane="yz") | smooth(angle=35)
Beam_End = box(0.035, 0.27, 0.32) | bevel(top_rim, 0.006) | add(cyl(0.022, 0.04, segs=6, axis=x), at=[(0.026,-0.09,-0.09), (0.026,0.09,-0.09), (0.026,-0.09,0.09), (0.026,0.09,0.09)]) | smooth(angle=35)
Pipe_Clip = extrude2d(rect2d(0.078, 0.06, r=0.02, segs=3), -0.0125, 0.0125) | bevel(top_rim, 0.004) | add(cyl(0.009, 0.012, segs=6, axis=y), at=(0,0.034,0)) | smooth(angle=35)
Drink_Button = extrude2d(rect2d(0.054, 0.023, r=0.0113, segs=4), -0.007, 0.007) | bevel(top_rim, 0.002) | cut(extrude2d(rect2d(0.042, 0.018, r=0.0088, segs=4), 0.004, 0.02)) | rot(90,0,0) | smooth(angle=40)
Coping = extrude2d([(-0.173,-0.05), (-0.15,-0.05), (-0.145,-0.036), (0.145,-0.036), (0.15,-0.05), (0.173,-0.05), (0.173,0.022), (0.155,0.036), (0,0.05), (-0.155,0.036), (-0.173,0.022)], -1.488, 1.488, plane="xz") | smooth(angle=25)
Pipe_Post = extrude2d(rect2d(0.09, 0.088, r=0.012, segs=2), -0.21, 0.21) | bevel(top_rim, 0.008) | add(box(0.12, 0.05, 0.11), at=[(0,0,0.08), (0,0,-0.1)]) | smooth(angle=35)
Wall_Unit = extrude2d(rect2d(0.83, 0.58, r=0.04, segs=3), -0.205, 0.2) | bevel(top_rim, 0.012) | add(box(0.05, 0.05, 0.44), at=[(-0.3,-0.3,0), (0.3,-0.3,0)]) | rot(90,0,0) | smooth(angle=35)
_boom = union([cyl(0.024, 1.4, segs=6, axis=x) | move(-0.11,0,0), union([cyl(0.013, 0.9-0.06*i, segs=4, axis=y) | move(-0.75+0.24*i,0,0) for i in range(6)])])
Antenna = cyl(0.04, 2.8, segs=8, z0=0) | add(cyl(0.11, 0.05, segs=8, z0=0)) | add(_boom, at=[(0,0,1.9), (0,0,2.5)]) | smooth(angle=35)
Roof_Door = extrude2d(rect2d(0.88, 1.86, r=0.01, segs=1), -0.045, 0.045) | bevel(top_rim, 0.008) | cut(extrude2d(rect2d(0.7, 0.75, r=0.02, segs=2), 0.03, 0.1), at=[(0,0.44,0), (0,-0.44,0)]) | add(box(0.03, 0.14, 0.05), at=(0.38,0,0.06)) | rot(90,0,0) | smooth(angle=35)
Slot = extrude2d(rect2d(0.17, 0.1, r=0.018, segs=3), -0.0125, 0.0125) | bevel(top_rim, 0.004) | cut(extrude2d(rect2d(0.13, 0.026, r=0.008, segs=2), 0.004, 0.03), at=(0,-0.012,0)) | rot(90,0,0) | smooth(angle=35)
Reader = extrude2d(rect2d(0.17, 0.24, r=0.035, segs=4), -0.0175, 0.0175) | bevel(top_rim, 0.006) | cut(extrude2d(rect2d(0.115, 0.115, r=0.015, segs=2), 0.014, 0.03)) | smooth(angle=35)
Pan_Base = box(1.63, 0.1, 0.06, z0=0.02) | add(box(1.63, 0.1, 0.06, z0=0.02), at=[(0,-0.9,0), (0,0.9,0)]) | add(box(0.1, 1.9, 0.06, z0=0.02), at=[(-0.5,0,0), (0.5,0,0)]) | add(revolve([(0,-0.09), (0.05,-0.09), (0.05,-0.06), (0.085,-0.05), (0.05,-0.03), (0.085,-0.02), (0.05,0), (0.05,0.03), (0,0.03)], segs=12), at=[(-0.7,-0.9,0), (0.7,-0.9,0), (-0.7,0.9,0), (0.7,0.9,0)]) | smooth(angle=35)
Machine_Body = extrude2d(rect2d(1.224, 0.643, r=0.032, segs=4), -0.902, 0.902) | bevel(top_rim, 0.022) | cut(box(0.012, 0.012, 1.7), at=[(-0.612,0.2,0), (0.612,0.2,0)]) | smooth(angle=35)
Machine_Header = extrude2d(fillet2d([(-0.1035,-0.0695,0), (0.1035,-0.0695,0.012), (0.1035,0.0695,0.03), (-0.1035,0.0695,0)], segs=4), -0.612, 0.612, plane="yz") | rot(0,0,180) | smooth(angle=40)
Flap_Frame = extrude2d(rect2d(0.689, 0.223, r=0.02, segs=4), -0.0215, 0.0215) | bevel(top_rim, 0.005) | cut(extrude2d(rect2d(0.62, 0.156, r=0.012, segs=3), -0.1, 0.1), at=(0,0.008,0)) | rot(90,0,0) | smooth(angle=35)
Bin_Body = extrude2d(rect2d(0.65, 0.554, r=0.04, segs=4), -0.5215, 0.5215) | bevel(top_rim, 0.03) | cut(box(0.7, 0.012, 0.012), at=[(0,-0.277,0.48), (0,0.277,0.48)]) | cut(cyl(0.09, 0.44, segs=24, axis=y), at=[(-0.141,-0.277,0.357), (0.141,-0.277,0.357)]) | smooth(angle=35)
Tray_Side = extrude2d([(-0.011,-0.056), (0.022,-0.056), (0.022,-0.048), (-0.003,-0.048), (-0.003,0.048), (0.016,0.048), (0.016,0.056), (-0.011,0.056)], -49.99, 49.99, plane="xz") | smooth(angle=30)
Gutter = extrude2d([(-0.048,-0.195), (0.036,-0.195), (0.05,-0.18), (0.05,-0.09), (0.036,-0.075), (0.036,0.12), (0.056,0.14), (0.056,0.182), (0.043,0.195), (-0.048,0.195)], -1, 1, plane="xz") | smooth(angle=30)
Truss_Chord = extrude2d([(-0.149,-0.0675), (-0.115,-0.0675), (-0.115,-0.053), (0.115,-0.053), (0.115,-0.0675), (0.149,-0.0675), (0.149,0.0675), (0.115,0.0675), (0.115,0.053), (-0.115,0.053), (-0.115,0.0675), (-0.149,0.0675)], -8.06, 8.06, plane="yz") | smooth(angle=30)
Pole_Foot = extrude2d(rect2d(0.438, 0.484, r=0.03, segs=2), -0.3065, 0.3065) | bevel(top_rim, 0.05) | smooth(angle=35)
Truss_Head = box(0.408, 0.459, 0.723) | bevel(vertical, 0.02) | add(box(0.46, 0.51, 0.05), at=[(0,0,-0.33), (0,0,0.33)]) | add(cyl(0.022, 0.5, segs=6, axis=y), at=[(-0.13,0,-0.18), (0.13,0,-0.18), (-0.13,0,0.18), (0.13,0,0.18)]) | smooth(angle=35)
Board_Lamp = extrude2d(fillet2d([(-0.09,-0.05,0.01), (0.09,-0.05,0.01), (0.09,-0.01,0.02), (0.03,0.05,0.03), (-0.09,0.05,0.03)], segs=3), -0.22, 0.22, plane="yz") | add(cyl(0.035, 0.09, segs=8, axis=y), at=(0,0.09,0.02)) | smooth(angle=35)
Cross_Arm = extrude2d([(-0.045,-0.06), (0.045,-0.06), (0.045,-0.044), (-0.029,-0.044), (-0.029,0.044), (0.045,0.044), (0.045,0.06), (-0.045,0.06)], -1.42, 1.42, plane="yz") | add(cyl(0.018, 0.15, segs=6), at=[(-1.24,0,0), (-0.12,0,0), (0.12,0,0), (1.24,0,0)]) | smooth(angle=30)
Pole_Box = extrude2d(rect2d(0.57, 0.53, r=0.025, segs=3), -0.145, 0.145) | bevel(top_rim, 0.01) | cut(extrude2d(rect2d(0.49, 0.45, r=0.015, segs=2) | cut2d(rect2d(0.476, 0.436, r=0.012, segs=2)), 0.135, 0.2)) | add(box(0.03, 0.09, 0.03), at=(0.2,0,0.15)) | rot(90,0,0) | smooth(angle=35)
Lantern_Cap = extrude2d(rect2d(0.42, 0.39, r=0.02, segs=2), -0.045, 0) | add(extrude2d(rect2d(0.34, 0.31, r=0.02, segs=2), -0.01, 0.045) | bevel(top_rim, 0.03)) | smooth(angle=35)
Lantern_Glass = extrude2d(rect2d(0.31, 0.31, r=0.06, segs=3), -0.11, 0.11) | bevel(bottom_rim, 0.03) | smooth(angle=40)
Arch_Pier = extrude2d(rect2d(0.72, 0.82, r=0.03, segs=2), -1.075, 1.075) | add(extrude2d(rect2d(0.82, 0.92, r=0.03, segs=2), 0.93, 1.05)) | add(extrude2d(rect2d(0.8, 0.9, r=0.03, segs=2), -1.075, -0.87)) | cut(extrude2d(rect2d(0.46, 1.4, r=0.03, segs=2), -0.02, 0.02) | rot(90,0,0), at=[(0,-0.41,0), (0,0.41,0)]) | smooth(angle=35)
Stop_Housing = extrude2d(rect2d(0.247, 0.377, r=0.03, segs=4), -0.105, 0.105) | bevel(top_rim, 0.01) | add(box(0.247, 0.02, 0.05), at=(0,0.178,0.12)) | rot(90,0,0) | smooth(angle=35)
Nosing = extrude2d([(-0.025,-0.03), (-0.019,-0.03), (-0.019,-0.002), (0.024,-0.002), (0.024,0.0045), (0.016,0.0045), (0.014,0.003), (0.008,0.003), (0.006,0.0045), (-0.002,0.0045), (-0.004,0.003), (-0.01,0.003), (-0.012,0.0045), (-0.022,0.0045), (-0.025,0.002)], -0.997, 0.997, plane="yz") | smooth(angle=30)
Parapet_Cap = extrude2d(fillet2d([(-0.0785,-0.034,0.005), (0.0785,-0.034,0.005), (0.0785,0.034,0.025), (-0.0785,0.034,0.025)], segs=4), -1.095, 1.095, plane="yz") | smooth(angle=40)
Exit_Case = extrude2d(rect2d(2.1, 0.55, r=0.035, segs=4), -0.08, 0.08) | bevel(top_rim, 0.008) | bevel(bottom_rim, 0.008) | rot(90,0,0) | smooth(angle=35)
End_Post = extrude2d(rect2d(0.077, 0.077, r=0.014, segs=3), 0, 1.132) | bevel(top_rim, 0.01) | add(extrude2d(rect2d(0.161, 0.193, r=0.02, segs=2), 0, 0.03)) | add(cyl(0.011, 0.018, segs=6, z0=0.026), at=[(-0.06,-0.076,0), (0.06,-0.076,0), (-0.06,0.076,0), (0.06,0.076,0)]) | smooth(angle=35)
Ticket_Body = extrude2d(rect2d(0.92, 0.4, r=0.03, segs=4), -0.9, 0.9) | bevel(top_rim, 0.02) | cut(box(0.012, 0.012, 1.5), at=[(-0.46,0.1,-0.05), (0.46,0.1,-0.05)]) | smooth(angle=35)
Ticket_Shelf = extrude2d(fillet2d([(-0.07,-0.025,0.004), (0.045,-0.025,0.012), (0.07,-0.005,0.01), (0.07,0.025,0.012), (-0.07,0.025,0.004)], segs=4), -0.44, 0.44, plane="yz") | rot(0,0,180) | smooth(angle=40)
Fence_Bar = extrude2d(rect2d(0.025, 0.052, r=0.009, segs=3), -0.345, 0.345) | smooth(angle=40)
Lens_Hood = revolve([(0.146,0), (0.161,0), (0.161,0.16), (0.151,0.16)], segs=20) | cut(cyl(0.148, 1, segs=20)) | cut(box(0.5, 0.2, 0.2), at=(0,-0.19,0.13)) | rot(90,0,0) | smooth(angle=35)
Ladder = union([extrude2d(rect2d(0.052, 0.053, r=0.01, segs=2), -1.6695, 1.6695) | move(s*0.204,0,0) for s in [-1,1]]) | add(cyl(0.017, 0.42, segs=8, axis=x), at=[(0,0,-1.507+0.279*i) for i in range(12)]) | smooth(angle=35)
Relay_Case = extrude2d(rect2d(1.168, 0.735, r=0.02, segs=2), -0.6, 0.56) | add(extrude2d(rect2d(1.341, 0.91, r=0.03, segs=2), -1.047, -0.548) | bevel(top_rim, 0.03)) | add(extrude2d(rect2d(1.26, 0.847, r=0.03, segs=2), 0.55, 0.652) | bevel(top_rim, 0.025)) | cut(box(0.34, 0.03, 0.02), at=[(x,y,0.3-0.05*i) for x in [-0.28,0.28] for y in [-0.3675,0.3675] for i in range(4)]) | smooth(angle=35)
Cable_Box = extrude2d(rect2d(0.314, 0.516, r=0.02, segs=2), -0.108, 0.108) | bevel(top_rim, 0.015) | smooth(angle=35)
Pipe_Hanger = extrude2d([(-0.0225,-0.012), (0.0225,-0.012), (0.0225,0.012), (0.0175,0.012), (0.0175,-0.006), (-0.0175,-0.006), (-0.0175,0.012), (-0.0225,0.012)], -0.165, 0.165, plane="yz") | add(cyl(0.006, 0.15, segs=6, z0=-0.01), at=(-0.15,0,0)) | add(cyl(0.012, 0.012, segs=6, z0=-0.02), at=(-0.15,0,0)) | smooth(angle=30)
Corner_Guard = extrude2d(rect2d(0.07, 1, r=0.012, segs=3), -0.006, 0.006) | bevel(top_rim, 0.003) | add(cyl(0.008, 0.016, segs=8), at=[(0,-0.44,0), (0,0,0), (0,0.44,0)]) | rot(90,0,0) | smooth(angle=35)
Curb = extrude2d(fillet2d([(-0.72,-0.07,0), (0.72,-0.07,0), (0.72,0.07,0.04), (0.56,0.07,0), (0.55,0.06,0), (0.54,0.07,0), (-0.54,0.07,0), (-0.55,0.06,0), (-0.56,0.07,0), (-0.72,0.07,0.04)], segs=3), -139, 139, plane="xz") | smooth(angle=35)
Balcony_Slab = extrude2d([(-0.5775,-0.105), (0.5,-0.105), (0.51,-0.09), (0.53,-0.09), (0.54,-0.105), (0.5775,-0.105), (0.5775,0.09), (0.5625,0.105), (-0.5775,0.105)], -0.5, 0.5, plane="yz") | rot(0,0,180) | smooth(angle=30)
Balcony_Wall = extrude2d([(-0.0575,-0.42), (0.0575,-0.42), (0.0575,-0.33), (0.045,-0.32), (0.045,0.32), (0.0575,0.33), (0.0575,0.42), (-0.0575,0.42)], -0.5, 0.5, plane="yz") | rot(0,0,180) | smooth(angle=30)
Balcony_Rail = extrude2d(fillet2d([(-0.035,-0.03,0.01), (0.035,-0.03,0.01), (0.035,0.03,0.025), (-0.035,0.03,0.025)], segs=3), -0.5, 0.5, plane="yz") | smooth(angle=40)
Balcony_Post = extrude2d(rect2d(0.06, 0.059, r=0.01, segs=2), -0.545, 0.545) | add(box(0.1, 0.075, 0.05), at=[(0,0.012,-0.5), (0,0.012,0.46)]) | smooth(angle=35)
Parapet = extrude2d([(-0.085,-0.27), (0.085,-0.27), (0.085,0.15), (0.11,0.165), (0.11,0.25), (0.09,0.27), (-0.085,0.27)], -0.5, 0.5, plane="yz") | rot(0,0,180) | smooth(angle=30)
Roof_Trim = extrude2d([(-0.11,-0.0395), (0.11,-0.0395), (0.125,-0.03), (0.125,0.02), (0.1,0.0395), (-0.11,0.0395)], -0.5, 0.5, plane="yz") | rot(0,0,180) | smooth(angle=30)
Story_Band = extrude2d([(-0.155,-0.125), (0.1,-0.125), (0.115,-0.05), (0.155,-0.035), (0.155,0.08), (0.14,0.095), (-0.155,0.125)], -0.5, 0.5, plane="yz") | rot(0,0,180) | smooth(angle=30)
Window_Trim = extrude2d([(-0.14,-0.04), (0.12,-0.04), (0.14,-0.025), (0.14,0.02), (0.12,0.035), (-0.14,0.04)], -0.5, 0.5, plane="yz") | rot(0,0,180) | smooth(angle=30)
Sign_Case = extrude2d(rect2d(0.32, 1.17, r=0.03, segs=3), -0.5, 0.5) | cut(box(0.04, 1.1, 2), at=[(-0.16,0,0), (0.16,0,0)]) | smooth(angle=35)
Office_Rib = extrude2d([(-0.0765,0.16), (-0.0765,-0.09), (-0.05,-0.12), (-0.05,-0.16), (0.05,-0.16), (0.05,-0.12), (0.0765,-0.09), (0.0765,0.16)], -0.5, 0.5) | smooth(angle=30)
Bottle = revolve([(0,0), ${outline('bottle')}, (0,0.199)], segs=16) | smooth(angle=50)
Bottle_Cap = revolve([(0,0.1835), (0.0152,0.1835), (0.0152,0.1862), (0.0146,0.1864), (0.0154,0.1868), (0.0154,0.1985), (0.0142,0.201), (0,0.201)], segs=16) | smooth(angle=35)
Can = revolve([(0,0), ${outline('can')}, (0.0279,0.14), (0.0268,0.14), (0.0268,${lid}), (0,${lid})], segs=16) | smooth(angle=35)
Pay_Panel = extrude2d(rect2d(0.415, 0.356, r=0.018, segs=4), -0.0155, 0.0155) | bevel(top_rim, 0.005) | add(cyl(0.007, 0.004, segs=6, z0=0.0145), at=[(-0.19,-0.16,0), (0.19,-0.16,0), (-0.19,0.16,0), (0.19,0.16,0)]) | rot(90,0,0) | smooth(angle=35)
Bill_Slot = extrude2d(rect2d(0.232, 0.071, r=0.015, segs=4), -0.0195, 0.026) | bevel(top_rim, 0.006) | cut(extrude2d(rect2d(0.186, 0.026, r=0.005, segs=2), 0, 0.05)) | rot(90,0,0) | smooth(angle=35)
Lock = revolve([(0,0), (0.024,0), (0.024,0.006), (0.019,0.01), (0.012,0.01), (0.012,0.006), (0,0.006)], segs=20) | cut(box(0.004, 0.014, 0.01), at=(0,0,0.006)) | rot(90,0,0) | smooth(angle=35)
Bin_Front = extrude2d(rect2d(0.605, 0.424, r=0.016, segs=3), -0.0115, 0.0115) | bevel(top_rim, 0.004) | cut(cyl(0.09, 0.1, segs=24), at=[(-0.141,0.057,0), (0.141,0.057,0)]) | rot(90,0,0) | smooth(angle=35)
Bin_Well = cyl(0.0895, 0.21, segs=24, z0=-0.21) | cut(cyl(0.085, 0.21, segs=24, z0=-0.2)) | rot(90,0,0) | smooth(angle=35)
Clock_Glass = revolve([(0,0), (0.262,0), (0.215,0.007), (0.15,0.012), (0.08,0.015), (0,0.016)], segs=32) | rot(90,0,0) | smooth(angle=50)
Doughnut = revolve([(0,-0.017), (0.024,-0.018), (0.034,-0.015), (0.043,-0.008), (0.047,0), (0.043,0.01), (0.034,0.017), (0.024,0.018), (0.016,0.013), (0,0.013)], segs=20) | cut(cyl(0.012, 0.1, segs=20)) | smooth(angle=60)
Locker_Door = extrude2d(rect2d(0.406, 0.441, r=0.008, segs=2), -0.009, 0.009) | bevel(top_rim, 0.003) | cut(box(0.09, 0.1, 0.012), at=(0.15,-0.0,0.009)) | rot(90,0,0) | smooth(angle=35)
Shop_Shelf = extrude2d([(0,-0.024), (0.294,-0.024), (0.294,-0.032), (0.304,-0.032), (0.306,0.014), (0.299,0.018), (0.294,0), (0,0)], -1.1, 1.1, plane="yz") | rot(0,0,180) | smooth(angle=30)
Cooler_Body = extrude2d(rect2d(1.46, 2.14, r=0.035, segs=4), 0, 0.42) | bevel(top_rim, 0.012) | cut(extrude2d(rect2d(1.38, 1.6, r=0.02, segs=2), 0.04, 0.5), at=(0,0.16,0)) | rot(90,0,0) | smooth(angle=35)
Cooler_Grille = extrude2d(rect2d(1.36, 0.27, r=0.015, segs=2), 0, 0.014) | bevel(top_rim, 0.004) | cut(box(1.26, 0.014, 0.02), at=[(0,-0.09,0.014), (0,-0.054,0.014), (0,-0.018,0.014), (0,0.018,0.014), (0,0.054,0.014), (0,0.09,0.014)]) | rot(90,0,0) | smooth(angle=35)
Cooler_Shelf = extrude2d([(0,-0.014), (0.35,-0.014), (0.35,-0.03), (0.366,-0.03), (0.368,0.018), (0.361,0.018), (0.356,0), (0,0)], -0.688, 0.688, plane="yz") | rot(0,0,180) | smooth(angle=30)
Pastry_Case = extrude2d(rect2d(1.176, 0.414, r=0.014, segs=2), 0, 0.42) | bevel(top_rim, 0.005) | cut(box(1.144, 0.6, 0.376), at=(0,0,0.211)) | cut(box(2, 0.386, 0.376), at=(0,0,0.211)) | smooth(angle=35)
Snack_Tray = extrude2d(rect2d(0.474, 0.414, r=0.022, segs=3), 0, 0.07) | bevel(top_rim, 0.004) | cut(extrude2d(rect2d(0.446, 0.386, r=0.012, segs=3), 0.022, 0.1)) | cut(box(0.6, 0.11, 0.018), at=(0,0,0.05)) | smooth(angle=35)
Till_Base = extrude2d(rect2d(0.36, 0.36, r=0.02, segs=3), 0, 0.09) | bevel(top_rim, 0.008) | cut(box(0.34, 0.01, 0.004), at=[(0,-0.18,0.072), (0,-0.18,0.014)]) | cut(cyl(0.007, 0.01, segs=10, axis=y), at=(0.12,-0.18,0.045)) | smooth(angle=35)
Till_Stand = revolve([(0,0), (0.075,0), (0.075,0.006), (0.03,0.014), (0.018,0.03), (0.016,0.12), (0,0.12)], segs=16) | smooth(angle=40)
Till_Screen = extrude2d(rect2d(0.34, 0.23, r=0.014, segs=3), -0.0125, 0.0125) | bevel(top_rim, 0.004) | cut(extrude2d(rect2d(0.304, 0.194), 0.0075, 0.03)) | rot(90,0,0) | smooth(angle=35)
Counter_Top = extrude2d([(-0.29,-0.018), (0.285,-0.018), (0.297,-0.014), (0.302,-0.004), (0.302,0.004), (0.297,0.014), (0.285,0.018), (-0.29,0.018)], -1.95, 1.95, plane="yz") | rot(0,0,180) | smooth(angle=50)
Counter_Slat = extrude2d([(-0.026,0), (0.026,0), (0.026,-0.022), (0.02,-0.028), (-0.02,-0.028), (-0.026,-0.022)], -0.42, 0.42) | smooth(angle=30)
Magazine_Rack = extrude2d([(0,0.09), (0,-0.006), (0.078,-0.006), (0.078,0.05), (0.07,0.05), (0.07,0.002), (0.008,0.002), (0.008,0.09)], -0.81, 0.81, plane="yz") | rot(0,0,180) | smooth(angle=30)
Noodle_Cup = revolve([(0,0), (0.043,0), (0.045,0.004), (0.055,0.118), (0.058,0.119), (0.058,0.125), (0.054,0.127), (0,0.127)], segs=18) | smooth(angle=40)
Lunch_Box = extrude2d(rect2d(0.2, 0.16, r=0.022, segs=3), 0, 0.054) | bevel(top_rim, 0.008) | smooth(angle=50)
Snack_Box = extrude2d(rect2d(0.088, 0.056), -0.16, 0) | bevel(top_rim, 0.0025) | rot(90,0,0) | smooth(angle=30)
Shutter_Rail = extrude2d([(-0.05,-0.035), (0.05,-0.035), (0.05,0.035), (0.036,0.035), (0.036,-0.012), (-0.036,-0.012), (-0.036,0.035), (-0.05,0.035)], -1.18, 1.18) | rot(0,0,90) | smooth(angle=30)
Fascia = extrude2d(rect2d(3.84, 0.37, r=0.02, segs=3), 0, 0.112) | bevel(top_rim, 0.006) | cut(extrude2d(rect2d(3.79, 0.337, r=0.008, segs=2), 0.1, 0.2)) | rot(90,0,0) | smooth(angle=35)
Locker_Case = extrude2d([(0,0), (0.45,0), (0.45,0.09), (0.5,0.1), (0.5,1.92), (0,1.92)], -1.05, 1.05, plane="yz") | rot(0,0,180) | smooth(angle=30)
Locker_Crown = extrude2d(rect2d(2.1, 0.23, r=0.012, segs=2), 0, 0.522) | bevel(top_rim, 0.008) | cut(extrude2d(rect2d(1.92, 0.204, r=0.006, segs=2), 0.514, 0.6)) | rot(90,0,0) | smooth(angle=35)
Key_Tag = extrude2d(rect2d(0.022, 0.036, r=0.006, segs=2), -0.0025, 0.0025) | rot(90,0,0) | smooth(angle=35)
Screen_Case = extrude2d(rect2d(0.89, 1.528, r=0.02, segs=3), 0, 0.1) | bevel(top_rim, 0.01) | cut(extrude2d(rect2d(0.824, 1.462, r=0.004, segs=2), 0.09, 0.2)) | rot(90,0,0) | smooth(angle=35)
Stall_Wall = extrude2d(rect2d(1.3, 1.9, r=0.02, segs=3), -0.014, 0.014, plane="yz") | bevel(sharp, 0.003) | smooth(angle=35)
Stall_Post = extrude2d(rect2d(0.19, 1.98, r=0.004, segs=2), -0.016, 0.016) | bevel(top_rim, 0.003) | rot(90,0,0) | smooth(angle=35)
Stall_Door = extrude2d(rect2d(0.6, 1.84, r=0.006, segs=2, at=(0.3,0)), -0.014, 0.014) | bevel(top_rim, 0.003) | add(cyl(0.022, 0.014, segs=16, z0=0.013), at=(0.545,0,0)) | add(box(0.05, 0.012, 0.012), at=(0.545,0,0.032)) | rot(90,0,0) | smooth(angle=35)
Stall_Foot = cyl(0.026, 0.008, segs=16, z0=0) | add(cyl(0.011, 0.1, segs=12, z0=0.007)) | smooth(angle=35)
Toilet_Pan = loft([(0,${oval(.112, .2, -.36)}), (0.03,${oval(.106, .192, -.36)}), (0.2,${oval(.118, .2, -.38)}), (0.32,${oval(.172, .228, -.42)}), (0.385,${oval(.185, .236, -.43)})]) | add(extrude2d(rect2d(0.2, 0.3, r=0.03, segs=3, at=(0,-0.155)), 0, 0.375)) | cut(loft([(0.2,${oval(.05, .06, -.42)}), (0.27,${oval(.095, .13, -.43)}), (0.39,${oval(.142, .188, -.43)})])) | smooth(angle=50)
Toilet_Seat = extrude2d(ellipse2d(0.19, 0.24, at=(0,-0.432), segs=32) | cut2d(ellipse2d(0.125, 0.17, at=(0,-0.435), segs=24)), 0.388, 0.41) | bevel(sharp, 0.006, segs=2) | smooth(angle=50)
Toilet_Lid = extrude2d(ellipse2d(0.19, 0.235, at=(0,-0.2), segs=32) | intersect2d(rect2d(0.5, 0.435, at=(0,-0.2175))), 0, 0.018) | bevel(sharp, 0.005, segs=2) | smooth(angle=50)
Toilet_Tank = extrude2d(rect2d(0.39, 0.165, r=0.035, segs=4, at=(0,-0.0855)), 0.375, 0.82) | bevel(top_rim, 0.012, segs=2) | cut(loft([(0.79,${oval(.09, .035, -.085)}), (0.83,${oval(.15, .056, -.085)})])) | smooth(angle=40)
Tank_Spout = tube(bezier([(0,-0.03,0.8), (0,-0.03,0.94), (0,-0.09,0.94), (0,-0.095,0.87)], segs=8), r=0.008) | smooth(angle=60)
Washlet = extrude2d(rect2d(0.385, 0.1, r=0.025, segs=4, at=(0,-0.215)), 0.386, 0.45) | bevel(top_rim, 0.012, segs=2) | smooth(angle=45)
Washlet_Panel = extrude2d(rect2d(0.3, 0.11, r=0.014, segs=3), 0, 0.022) | bevel(top_rim, 0.005) | cut(box(0.05, 0.04, 0.006), at=[(-0.11,-0.012,0.022), (-0.045,-0.012,0.022), (0.02,-0.012,0.022)]) | rot(90,0,0) | smooth(angle=35)
Paper_Holder = extrude2d([(0,-0.05), (0.004,-0.05), (0.004,0.05), (0.05,0.066), (0.11,0.06), (0.128,0.03), (0.132,0.031), (0.113,0.064), (0.05,0.07), (0,0.056)], -0.13, 0.13, plane="yz") | rot(0,0,180) | smooth(angle=40)
Paper_Roll = extrude2d(circle2d(0.054, segs=20) | cut2d(circle2d(0.019, segs=12)), -0.052, 0.052, plane="yz") | smooth(angle=40)
Urinal = extrude2d(rect2d(0.4, 0.33, r=0.07, segs=5, at=(0,-0.165)), 0.14, 1.14) | bevel(sharp, 0.012, segs=2) | add(box(0.26, 0.06, 0.4), at=(0,-0.031,0.34)) | cut(extrude2d(rect2d(0.3, 0.34, r=0.11, segs=6, at=(0,-0.235)), 0.44, 1.07)) | cut(extrude2d(rect2d(0.29, 0.21, r=0.09, segs=6, at=(0,-0.18)), 0.26, 0.6)) | smooth(angle=40)
Sensor_Plate = extrude2d(rect2d(0.12, 0.12, r=0.01, segs=3), 0, 0.01) | bevel(top_rim, 0.003) | cut(cyl(0.016, 0.01, segs=14, z0=0.007), at=(0,0.02,0)) | rot(90,0,0) | smooth(angle=35)
Urinal_Screen = extrude2d(fillet2d([(0,-0.45), (0.3,-0.45,0.12), (0.4,0.0,0.3), (0.4,0.45,0.08), (0,0.45)], segs=5), -0.0125, 0.0125, plane="yz") | bevel(sharp, 0.003) | rot(0,0,180) | smooth(angle=35)
Vanity = extrude2d(rect2d(1.5, 0.42, r=0.012, segs=3, at=(0,-0.21)), 0.7, 0.84) | bevel(top_rim, 0.008, segs=2) | cut(${basin(-.37)}) | cut(${basin(.37)}) | add(box(1.5, 0.018, 0.09), at=(0,-0.009,0.88)) | smooth(angle=40)
Tap = cyl(0.024, 0.01, segs=18, z0=0) | add(tube(bezier([(0,0,0.005), (0,0,0.2), (0,-0.1,0.21), (0,-0.115,0.12)], segs=10), r=0.012)) | smooth(angle=45)
Soap = revolve([(0,0), (0.03,0), (0.032,0.004), (0.032,0.1), (0.024,0.115), (0.012,0.118), (0.012,0.135), (0,0.135)], segs=16) | add(box(0.018, 0.06, 0.01), at=(0,-0.018,0.138)) | smooth(angle=40)
Hand_Dryer = extrude2d(fillet2d([(0,-0.33), (0.15,-0.33,0.02), (0.21,-0.22,0.05), (0.21,0.2,0.05), (0.16,0.29,0.012), (0.145,0.29,0.004), (0.13,0.02,0.02), (0.075,0.02,0.02), (0.07,0.33,0.01), (0,0.33)], segs=3), -0.15, 0.15, plane="yz") | bevel(sharp, 0.006) | rot(0,0,180) | smooth(angle=35)
Baby_Table = extrude2d(rect2d(0.86, 0.5, r=0.05, segs=5), 0, 0.11) | bevel(top_rim, 0.02, segs=2) | cut(extrude2d(rect2d(0.3, 0.045, r=0.02, segs=4), 0.09, 0.2), at=(0,0.19,0)) | cut(box(0.7, 0.006, 0.01), at=(0,-0.18,0.11)) | rot(90,0,0) | smooth(angle=40)
Waste_Bin = extrude2d(rect2d(0.3, 0.24, r=0.04, segs=4, at=(0,-0.12)), 0, 0.64) | bevel(top_rim, 0.014, segs=2) | cut(box(0.2, 0.1, 0.07), at=(0,-0.23,0.54)) | smooth(angle=40)
Mirror_Frame = extrude2d(rect2d(1.5, 0.9, r=0.02, segs=3) | cut2d(rect2d(1.46, 0.86, r=0.004, segs=2)), 0, 0.024) | rot(90,0,0) | smooth(angle=35)
Doorway = extrude2d([(-0.55,0), (-0.5,0), (-0.5,2.16), (0.5,2.16), (0.5,0), (0.55,0), (0.55,2.21), (-0.55,2.21)], -0.175, 0.014) | rot(90,0,0) | smooth(angle=30)
Toilet_Sign_Case = extrude2d(rect2d(1.07, 0.45, r=0.014, segs=3), 0, 0.09) | bevel(top_rim, 0.006) | cut(extrude2d(rect2d(1.03, 0.41, r=0.006, segs=2), 0.082, 0.2)) | rot(90,0,0) | smooth(angle=35)
`;

// The moulded seat as a cage that Sculta rounds: a closed side profile swept across a shallow bowl, with
// the edges turned forward along the backrest and up along the cushion.
function seat() {
  const path = [
    [.337, .537], [.37, .552], [.427, .547], [.447, .514], [.451, .447], [.422, .244], [.43, .171], [.469, .13],
    [.525, .128], [.613, .105], [.729, .068], [.783, .052], [.799, .031], [.793, .008], [.77, .002], [.686, .024],
    [.568, .065], [.46, .082], [.411, .106], [.384, .179], [.39, .373], [.407, .478], [.387, .504], [.328, .508],
  ];
  const columns = [-1, -.962, -.82, -.5, 0, .5, .82, .962, 1];
  const lines = [], at = (i, j) => (i % path.length) * columns.length + j + 1;
  for (const [y, z] of path) {
    const back = Math.min(Math.max((y - .43) / .13, 0), 1);
    for (const p of columns) {
      const edge = p * p, lip = Math.abs(p) === 1 ? -.012 : 0;
      const turned = (back * .057 + (1 - back) * .029) * edge + lip;
      const width = .239 - .022 * back - .015 * (Math.max(.75, y) - .75) / .05;
      const up = y + turned * (1 - back) - .028 * edge ** 4 * back;
      const out = z + turned * back - .019 * edge ** 3 * (1 - back);
      lines.push(`v ${width * p} ${-out} ${up}`);
    }
  }
  for (let i = 0; i < path.length; i++) {
    for (let j = 0; j < columns.length - 1; j++) {
      lines.push(`f ${at(i, j)} ${at(i, j + 1)} ${at(i + 1, j + 1)} ${at(i + 1, j)}`);
    }
  }
  // Across the thickness at either side, from the front lip to the top.
  const last = columns.length - 1;
  for (let i = 0, k = path.length - 1; i + 1 < k; i++, k--) {
    const ring = [i, i + 1, k - 1, k].filter((v, n, all) => all.indexOf(v) === n);
    lines.push(`f ${ring.map(v => at(v, 0)).join(' ')}`, `f ${ring.reverse().map(v => at(v, last)).join(' ')}`);
  }
  return new TextEncoder().encode(lines.join('\n'));
}


// The only mesh of a binary glTF file, which has Y up.
function read(glb) {
  const file = Buffer.from(glb), length = file.readUInt32LE(12);
  const {accessors, bufferViews, meshes} = JSON.parse(file.toString('utf8', 20, 20 + length));
  const {attributes, indices} = meshes[0].primitives[0];
  const numbers = index => {
    const {bufferView, byteOffset = 0, componentType, count, type} = accessors[index];
    const Type = {5123: Uint16Array, 5125: Uint32Array, 5126: Float32Array}[componentType];
    const start = 28 + length + (bufferViews[bufferView].byteOffset ?? 0) + byteOffset;
    const size = count * {SCALAR: 1, VEC3: 3}[type] * Type.BYTES_PER_ELEMENT;
    return new Type(Uint8Array.from(file.subarray(start, start + size)).buffer);
  };
  return {positions: numbers(attributes.POSITION), normals: numbers(attributes.NORMAL), indices: numbers(indices)};
}

const session = (await loadSculta()).createSession();
session.insertAsset('seat.obj', seat());
const {ok, warnings, text} = session.eval(CODE, {strict: true});
if (!ok) {
  throw new Error(text);
}
// A profile that ends before the axis is filled up to it, so that a ring needs its opening cut.
for (const ring of ['Button_Ring', 'Clock_Rim', 'Cup', 'Tray', 'Screen', 'Bin_Rim', 'Strap', 'Headlight', 'Pole_Band', 'Leaf_Frame', 'Leaf_Gasket', 'Poster_Frame', 'Flap_Frame', 'Lens_Hood', 'Doughnut', 'Toilet_Seat', 'Paper_Roll', 'Mirror_Frame']) {
  if (session.invariants(ring).genus !== 1) {
    throw new Error(`${ring} is closed`);
  }
}
// It warns that rounding the seat may wrinkle it, which it does not.
warnings.forEach(warning => console.warn(warning));
const words = [];
for (const part of PARTS) {
  const {positions, normals, indices} = read(session.exportBytes('glb', {part}));
  const count = positions.length / 3;
  words.push(count, indices.length);
  for (const floats of [positions, normals, new Float32Array(count * 2)]) {
    words.push(...new Uint32Array(floats.buffer));
  }
  words.push(...indices);
  console.log(`${part}: ${indices.length / 3} triangles`);
}
await writeFile(OUTPUT, new Uint8Array(new Uint32Array(words).buffer));
