// The water on the floor, for what's drawn in it too. It comes after lamps.glsl.

#include <backrooms:swell.glsl>

// How the surface of the water leans: slow waves, rings where drops come down, and those around whoever wades through it. `me`
// is where it is from the camera.
vec2 waves(vec2 xz, vec2 me, float time) {
    const float ROUND = 6.2831853 / 240.0;
    vec2 lean = swell(xz, time);
    vec2 d = vec2(-191.0, -223.0) * ROUND;
    lean += d * 0.0008 * cos(dot(xz, d) + time * 2.6);
    vec2 e = vec2(313.0, -152.0) * ROUND;
    lean += e * 0.0005 * cos(dot(xz, e) - time * 3.3);
    // nobody stands quite still
    float off = length(me);
    lean += me / max(off, 0.05) * 0.050 * exp(-off * 0.9) * smoothstep(0.10, 0.35, off) * cos(off * 15.0 - time * 5.5) * (0.65 + 0.35 * sin(time * 0.8));
    vec2 q = xz / 2.0;
    vec2 cell = floor(q);
    for (int k = -1; k <= 1; k++) {
        for (int i = -1; i <= 1; i++) {
            vec2 s = cell + vec2(float(i), float(k));
            vec2 name = mod(s, 120.0);
            float each = 2.6 + 5.0 * hash(name + 41.0);
            float beat = time / each + hash(name + 47.0);
            // only some places drip
            if (hash(name + 53.0) > 0.45) {
                continue;
            }
            float age = fract(beat) * each;
            vec2 from = (q - s - 0.2 - 0.6 * vec2(hash(name + 59.0), hash(name + 61.0))) * 2.0;
            float far = length(from);
            float ring = far - age * 0.55;
            float much = exp(-age * 1.1) * exp(-ring * ring * 60.0) * smoothstep(2.0, 1.2, far);
            lean += from / max(far, 0.02) * 0.16 * much * cos(ring * 48.0);
        }
    }
    return lean;
}

// How much one sees in a floor, straight down at 1 and along it at 0. Water shows more than it would, as it's dark in it.
float shown_in(float straight, float gloss, float rough) {
    return gloss * (mix(0.035, 0.12, smoothstep(0.010, 0.003, rough)) + 0.80 * pow(1.0 - straight, 5.0) / (1.0 + 6.0 * rough));
}

// What the stains do to a floor. `stain` or stain_r and stain_g say what those are at a place.
//
// How long nobody has seen to it, from 0 to 1.
float left_long(float big) {
    return smoothstep(0.46, 0.70, big);
}

// How deep water stands on the floor, in no particular unit: over 0 there's some, and just under it's wet.
// Where another area only just begins there's none, or it'd end along the edge of a block, as `much` is 0 from there on.
float depth_of(float big, float mid, float much) {
    return 0.6 * smoothstep(0.0, 0.12, much) - 0.6 + much * 1.12 - 0.92 + (big - 0.5) * 1.5 + (mid - 0.5) * 0.35;
}

// How much of another area it takes until its own floor shows, where the carpet is torn. It would be `when` if that ended straight.
float carpet_until(float rag, float shred, float when, float other) {
    // well inside, nothing of the edge is left
    float most = mix(1.0, 0.3, smoothstep(0.75, 0.99, other));
    if (other > 0.99) {
        return min(when, most);
    }
    return clamp(0.5 + 0.75 * (rag - 0.5) + 0.05 * (shred - 0.5), 0.04, min(most, 0.96));
}

// Whether a tile has come off.
float tile_off(vec2 tile, float left, float weak) {
    return step(0.998 - (0.004 + 0.45 * smoothstep(0.58, 0.80, weak)) * left, hash(tile + 31.0));
}

// How worn a floor of vinyl is.
float walked_on(float big, float mid) {
    return smoothstep(0.35, 0.75, big * 0.7 + mid * 0.35);
}

// How much of somebody one sees at a place on the floor, by what `area_at` says is there: in water, glazed tiles, old polish or bare
// concrete, but not in what's between the tiles, nor beside a puddle. It's a little more than of the rooms, or one would hardly notice them.
// A pixel is this `wide` there.
float shown_of(vec2 area, vec3 way, vec2 xz, float wide) {
    int kind = int(area.x + 0.5);
    if (kind < 2 || kind == 5) {
        return 0.0;
    }
    float pool = kind == 4 ? 0.0 : smoothstep(-0.004, 0.015, depth_of(stain_g(xz / 20.0 + 0.41), stain_r(xz.yx / 6.0), area.y * (kind == 2 ? 1.0 : kind == 3 ? 0.80 : 0.62)));
    vec2 on = vec2(0.0, 0.1);
    bool bare_ = kind > 2 && area.y > carpet_until(stain_g(xz / 5.0), stain_g(xz / 0.8), 0.5, area.y);
    if (kind == 6 && !bare_) {
        // no water gets on the carpet by a cellar
        pool = 0.0;
    }
    if (kind == 3 && bare_) {
        vec2 q = xz * 8.0;
        vec2 off = 0.5 - abs(fract(q) - 0.5);
        float joint = max(line_cover(off.x, 0.028, wide * 8.0), line_cover(off.y, 0.028, wide * 8.0));
        vec2 tile = mod(floor(q), 1920.0);
        float off_ = tile_off(tile, left_long(stain_r(xz / 60.0 + vec2(0.37, 0.11))), stain_g((tile + 0.5) / 30.0));
        on = vec2(0.85 * (1.0 - joint) * (1.0 - off_), 0.02);
    } else if (kind == 4 && bare_) {
        vec2 off = (0.5 - abs(fract(xz * 2.0) - 0.5)) * 0.5;
        float joint = max(line_cover(off.x, 0.0022, wide), line_cover(off.y, 0.0022, wide));
        float worn = walked_on(stain_g(xz / 15.0), stain_g(xz.yx / 4.0));
        on = vec2(mix(0.80, 0.28, worn) * (1.0 - 0.5 * joint), mix(0.015, 0.09, worn));
    } else if (kind == 6 && bare_) {
        on = vec2(0.42, 0.07);
    }
    on = mix(on, vec2(1.0, 0.002), pool);
    return min(1.8 * shown_in(clamp(-way.y, 0.0, 1.0), on.x, on.y), 0.9);
}

// Where on the floor one sees something that's in it, `eye` and `from` from the camera, which is `up` over it and `at` in the level.
vec2 on_floor(vec3 eye, vec3 from, float up, vec2 at) {
    vec3 way = eye - from;
    return at + (from + way * min((-up - from.y) / min(way.y, -0.01), 1.0)).xz;
}

// Which way the camera looks along the floor, also where it looks straight down.
vec2 looks_along(mat4 view) {
    vec2 right = normalize(vec2(view[0][0], view[2][0]) + 1e-6);
    return vec2(right.y, -right.x);
}

// Whether something this high is somebody's image in there. plugin/puddles.calx has it stand right under the carpet, upright.
const float UNDER_FLOOR = 62.2;

bool in_the_floor(float y) {
    return y > UNDER_FLOOR - 0.2 && y < 64.3;
}

// The flames on it, which it's known by, reach higher.
bool flames_in_the_floor(float y) {
    return y >= 64.3 && y < 65.0;
}

// Where a corner of that is to be seen, `eye` as it stands there and `from` where it's seen from, both from the camera, which is `up` over
// the floor. It's upside down, and goes with the water. `at` is where the camera is in the level.
//
// Whoever looks at themself in there bends over it. Their own image leans the way they look, `ahead`, or its feet would be before all the rest
// of it: the head is under the camera and the feet are a step behind that.
const float LEANS = 0.78;
const float OWN = 0.85;

// `in_water` is the same for what really is over the floor, from where it is.
vec3 with_waves(vec3 eye, vec3 from, float up, vec2 at, float time) {
    // where on the floor that is
    float t = (-up - from.y) / min(eye.y - from.y, -0.01);
    vec3 way = eye - from;
    vec2 on = from.xz + way.xz * min(t, 1.0);
    vec2 lean = waves(at + on, on, time);
    eye.xz -= 2.0 * lean * abs(way.y) * (1.0 - min(t, 1.0));
    return eye;
}

vec3 in_water(vec3 eye, vec3 from, float up, vec2 at, float time) {
    return with_waves(vec3(eye.x, -max(eye.y + up, 0.0) - up, eye.z), from, up, at, time);
}

vec3 turned_over(vec3 eye, vec3 from, float up, vec2 at, float time, vec2 ahead) {
    if (dot(eye.xz, eye.xz) < OWN * OWN) {
        float high = eye.y + up + 64.0 - UNDER_FLOOR;
        eye.xz -= ahead * LEANS * clamp(1.0 - high / 1.62, -0.1, 1.0);
    }
    eye.y = -(eye.y + up + 64.0 - UNDER_FLOOR) - up;
    return with_waves(eye, from, up, at, time);
}
