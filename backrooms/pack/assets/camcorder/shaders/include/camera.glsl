// Shared by every step of the camcorder.

const vec2 VIDEO = vec2(640.0, 480.0);
const float RANGE = 16.0;

float seconds() {
    return GameTime * 1200.0;
}

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

// Smooth noise along a line, from -1 to 1.
float wander(float x, float seed) {
    float i = floor(x);
    float f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
    return mix(hash(vec2(i, seed)), hash(vec2(i + 1.0, seed)), f) * 2.0 - 1.0;
}

// Light brighter than white, in eight bits a channel: the fourth says how much the rest is worth.
vec4 pack_light(vec3 c) {
    float m = clamp(max(c.r, max(c.g, c.b)) / RANGE, 1.0 / 255.0, 1.0);
    m = ceil(sqrt(m) * 255.0) / 255.0;
    return vec4(clamp(c / (m * m * RANGE), 0.0, 1.0), m);
}

vec3 unpack_light(vec4 t) {
    return t.rgb * t.a * t.a * RANGE;
}

vec3 light_at(sampler2D s, ivec2 p) {
    return unpack_light(texelFetch(s, clamp(p, ivec2(0), textureSize(s, 0) - 1), 0));
}

// A blurred picture made big again without its pixels showing.
vec3 spread_light(sampler2D s, vec2 uv) {
    vec2 at = uv * vec2(textureSize(s, 0)) - 0.5;
    ivec2 i = ivec2(floor(at));
    vec2 f = at - floor(at);
    vec4 x = vec4((1.0 - f.x) * (1.0 - f.x) * (1.0 - f.x), 4.0 - 6.0 * f.x * f.x + 3.0 * f.x * f.x * f.x, 0.0, f.x * f.x * f.x) / 6.0;
    vec4 y = vec4((1.0 - f.y) * (1.0 - f.y) * (1.0 - f.y), 4.0 - 6.0 * f.y * f.y + 3.0 * f.y * f.y * f.y, 0.0, f.y * f.y * f.y) / 6.0;
    x.z = 1.0 - x.x - x.y - x.w;
    y.z = 1.0 - y.x - y.y - y.w;
    vec3 sum = vec3(0.0);
    for (int k = 0; k < 4; k++) {
        for (int j = 0; j < 4; j++) {
            sum += light_at(s, i + ivec2(j - 1, k - 1)) * x[j] * y[k];
        }
    }
    return sum;
}

// A number from 0 to 1 in three bytes.
vec3 pack_number(float x) {
    x = clamp(x, 0.0, 0.9999999);
    vec3 v = fract(x * vec3(1.0, 255.0, 65025.0));
    v -= vec3(v.yz / 255.0, 0.0);
    return v;
}

float unpack_number(vec3 v) {
    return dot(v, vec3(1.0, 1.0 / 255.0, 1.0 / 65025.0));
}

// Seconds since whoever films got into the level, or out of it. The meter's last pixel has when that was, and by how opaque it is, which.
float crossed(sampler2D meter) {
    vec4 last = texelFetch(meter, ivec2(3, 0), 0);
    if (last.a < 0.25) {
        return 1000.0;
    }
    if ((last.a > 0.75) != in_there(CameraBlockPos)) {
        return 0.0;
    }
    return fract(GameTime - unpack_number(last.rgb) + 1.0) * 1200.0;
}

// Whether they're inside of a wall that they walk through.
bool in_a_wall(sampler2D meter) {
    return texelFetch(meter, ivec2(4, 0), 0).r > 0.5;
}

// How long the camera stays on once they're out.
const float GOING_OUT = 0.80;

bool rolls(sampler2D meter) {
    return in_there(CameraBlockPos) || crossed(meter) < GOING_OUT;
}

// How much the camera has turned up the light.
float exposure(sampler2D meter) {
    return unpack_number(texelFetch(meter, ivec2(0, 0), 0).rgb) * 8.0;
}
