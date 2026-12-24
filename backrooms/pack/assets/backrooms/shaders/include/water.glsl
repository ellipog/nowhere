// The water on the floor, for what's drawn in it too. It comes after lamps.glsl.

// How the surface of the water leans: slow waves, rings where drops come down, and those around whoever wades through it. `me`
// is where it is from the camera.
vec2 waves(vec2 xz, vec2 me, float time) {
    const float ROUND = 6.2831853 / 240.0;
    vec2 a = vec2(37.0, 61.0) * ROUND;
    vec2 b = vec2(-73.0, 41.0) * ROUND;
    vec2 c = vec2(118.0, -87.0) * ROUND;
    vec2 lean = a * 0.0030 * cos(dot(xz, a) + time * 0.9) + b * 0.0022 * cos(dot(xz, b) - time * 1.1) + c * 0.0016 * cos(dot(xz, c) + time * 1.7);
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

// How much of somebody one sees in the floor of an area: water, glazed tiles, old polish or bare concrete. It's a little more than of the
// rooms, or one would hardly notice them.
float shown_of(int kind, vec3 way) {
    vec2 on = kind == 2 ? vec2(1.0, 0.002) : kind == 3 ? vec2(0.85, 0.02) : kind == 4 || kind == 6 ? vec2(0.55, 0.05) : vec2(0.0);
    return min(1.8 * shown_in(clamp(-way.y, 0.0, 1.0), on.x, on.y), 0.9);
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

vec3 turned_over(vec3 eye, vec3 from, float up, vec2 at, float time, vec2 ahead) {
    if (dot(eye.xz, eye.xz) < OWN * OWN) {
        float high = eye.y + up + 64.0 - UNDER_FLOOR;
        eye.xz -= ahead * LEANS * clamp(1.0 - high / 1.62, -0.1, 1.0);
    }
    eye.y = -(eye.y + up + 64.0 - UNDER_FLOOR) - up;
    // where on the floor that is
    float t = (-up - from.y) / min(eye.y - from.y, -0.01);
    vec3 way = eye - from;
    vec2 on = from.xz + way.xz * min(t, 1.0);
    vec2 lean = waves(at + on, on, time);
    eye.xz -= 2.0 * lean * abs(way.y) * (1.0 - min(t, 1.0));
    return eye;
}
