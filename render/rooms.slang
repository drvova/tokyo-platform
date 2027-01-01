// Interior mapping: the rooms behind the windows of the city, which have no geometry. A ray goes on
// from the glass to the walls of a box behind it, past the furniture and the curtains.

float stationRoomChance(float room, float i) {
    return frac(sin(room * 12.9898 + i * 78.233) * 43758.5453);
}

// RGB is daylight albedo, alpha is window coverage. The atlas has eight bays per side.
float4 stationWindow(float2 uv, float2 footprint, float3 normal, float3 viewRay,
                     float room, float metal, float lamp, out float3 emission) {
    emission = float3(0);
    float glass = smoothstep(.25, .42, metal) * step(abs(normal.y), .5);
    if (glass == 0) return float4(0);
    float3 right = normalize(cross(float3(0, 1, 0), normal));
    float3 ray = float3(dot(viewRay, right), viewRay.y, max(-dot(viewRay, normal), .02));
    float row = floor((1 - uv.y) * 8);
    bool is_office = row == 1 || row == 3 || row == 6;
    float lit = smoothstep(.02, .2, lamp);
    float pixel = max(footprint.x, footprint.y) * 8;
    float2 at = frac(uv * 8);
    const float3 ROOM = float3(3.1, 3.1, 3.8);
    const float CURTAIN = .05;
    const float FURNITURE = .5;
    float3 step_in = ray / ROOM;
    float3 d = select(abs(step_in) < float3(.0001), float3(.0001), step_in);
    float3 entry = float3(at, 0);
    float3 to_wall = (step(float3(0), d) - entry) / d;
    float t = min(to_wall.x, min(to_wall.y, to_wall.z));
    float3 hit = entry + d * t;

    float3 plaster = lerp(float3(.76, .7, .6), float3(.6, .66, .65), stationRoomChance(room, 1));
    float3 color = plaster * .85;
    if (t == to_wall.y) {
        color = (d.y > 0 ? float3(.8) : (is_office ? float3(.27, .3, .33) : float3(.36, .22, .12)));
    } else if (t == to_wall.z) {
        // A door or a shelf, and a picture beside it.
        float left = .1 + .5 * stationRoomChance(room, 2);
        float tall = .45 + .3 * stationRoomChance(room, 3);
        bool is_shelf = hit.x > left && hit.x < left + .3 && hit.y < tall;
        float2 picture = abs(float2(hit.x - frac(left + .55), hit.y - .58)) - float2(.09, .07);
        color = (is_shelf ? float3(.25, .16, .1) + .2 * stationRoomChance(room, 4) : plaster);
        color = (max(picture.x, picture.y) < 0 ? float3(.2, .3, .38) : color);
    }
    float3 place = entry + d * (FURNITURE / d.z);
    if (FURNITURE / d.z < t) {
        float from_middle = abs(place.x - .3 - .4 * stationRoomChance(room, 5));
        bool is_seat = from_middle < .26 && place.y < .26;
        // A plant at home, screens at work.
        float2 above = float2(from_middle - .1, abs(place.y - .33) - .07);
        if (is_seat || max(above.x, above.y) < 0) {
            hit = place;
            color = (is_seat ? lerp(float3(.3, .13, .09), float3(.13, .18, .25), stationRoomChance(room, 6)) : float3(.08, .12, .06));
        }
    }

    float3 center = float3(.5, .95, .5);
    float3 away = (hit - center) * ROOM;
    float3 bulb = (is_office ? float3(1, .78, .52) : float3(1, .52, .2)) * lit;
    float3 light = color * bulb * 2.6 / (.7 + dot(away, away));
    light += bulb * 2 * step(length(away.xz), .3) * step(.99, hit.y);
    color *= .55 * exp(-2 * hit.z);

    // Folds and slats finer than a pixel fade to their average.
    float3 cloth = entry + d * (CURTAIN / d.z);
    float detail = 1 - smoothstep(.004, .016, pixel);
    float drawn = (stationRoomChance(room, 8) < .25 ? 1. : .1 + .22 * stationRoomChance(room, 7));
    bool is_covered = (is_office ? 1 - cloth.y < .16 + .6 * stationRoomChance(room, 7) : abs(cloth.x - .5) > .5 - drawn);
    if (is_covered) {
        float wave = (is_office ? sin(cloth.y * 210) : sin(cloth.x * 95 + 2 * sin(cloth.x * 23)));
        float3 fabric = lerp(float3(.62, .57, .48), float3(.47, .53, .52), stationRoomChance(room, 9)) * (.8 + .2 * wave * detail);
        color = fabric * .6;
        light = fabric * bulb * .8;
    }
    emission = light * glass * .86;
    return float4(color, glass);
}
