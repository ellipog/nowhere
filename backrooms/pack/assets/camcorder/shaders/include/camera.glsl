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

// Seconds since a time that pack_number has. Right after it that can be a little under 0, which isn't a whole day.
float seconds_since(vec3 when) {
    float gone = fract(GameTime - unpack_number(when) + 1.0);
    return gone > 0.99 ? 0.0 : gone * 1200.0;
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
    return seconds_since(last.rgb);
}

// Whether they're inside of a wall that they walk through.
bool in_a_wall(sampler2D meter) {
    return texelFetch(meter, ivec2(4, 0), 0).r > 0.5;
}

// The ways somebody gets into the level and out of it. plugin/shifts.calx has them too.
const int COLLAPSE = 1;
const int THROUGH = 2;
const int BACKWARDS = 3;
const int BLINKING = 4;
const int DROPPED = 5;
const int EATEN = 6;
const int POWER_CUT = 7;
const int TUNNEL = 8;
const int PAPERED = 9;
const int FLICKERS = 10;

struct Shift {
    // Which it is, or 0
    int kind;
    // Whether they're on their way out, and whether that's by walking through a wall
    bool out_;
    bool walls;
    // Whether they're on the other side already
    bool over;
    // Seconds since it began, or since they got there
    float t;
};

// What cue.fsh found, from its two pixels, `first` of a texture. `since` is what `crossed` says.
Shift shift_of(sampler2D cue, int first, float since) {
    Shift s;
    int says = int(texelFetch(cue, ivec2(first, 0), 0).r * 255.0 + 0.5);
    s.kind = says & 63;
    s.out_ = (says & 64) != 0;
    s.walls = (says & 128) != 0;
    s.over = in_there(CameraBlockPos) != s.out_;
    s.t = s.over ? since : seconds_since(texelFetch(cue, ivec2(first + 1, 0), 0).rgb);
    return s;
}

// The same for all that comes after the meter, which has it too.
Shift shifts(sampler2D meter) {
    return shift_of(meter, 5, crossed(meter));
}

// How long the camera stays on once they're out.
const float GOING_OUT = 0.80;

bool rolls(sampler2D meter) {
    if (in_there(CameraBlockPos)) {
        return true;
    }
    Shift s = shifts(meter);
    if (s.kind > 0) {
        // two of them are about the tape, and those have it on out here too
        return (s.kind == DROPPED || s.kind == EATEN) && (!s.over || s.t < (s.kind == EATEN ? GOING_OUT : 1.6));
    }
    return crossed(meter) < GOING_OUT;
}

// How much the camera has turned up the light.
float exposure(sampler2D meter) {
    return unpack_number(texelFetch(meter, ivec2(0, 0), 0).rgb) * 8.0;
}
