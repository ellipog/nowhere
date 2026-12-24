// The lifts: their doors, the car behind them, and what's in front of it. The car one sees from a room isn't there. The one people
// ride in is over the lift, high up, and is drawn by the same rules, so stepping in looks like nothing more than that.
//
// The plugin changes the blocks as a lift comes and goes, and each change begins with one of the game's rounds of 3.2 seconds, so
// this knows how far it is. See plugin/lifts.calx.

// What a lift does, from outside.
const int LIFT_SHUT = 0;
const int LIFT_COMES = 1;
const int LIFT_OPENS = 2;
const int LIFT_OPEN = 3;
const int LIFT_CLOSES = 4;
// And from inside: it waits and leaves in front of a room, and gets to somewhere that nobody can see from in there.
const int CAR_SHUT = 0;
const int CAR_WAITS = 1;
const int CAR_LEAVES = 2;
const int CAR_ARRIVES = 3;
const int CAR_THERE = 4;

// Half as wide as the car is, how high and how deep, from the wall's surface. Its doors are this thick, half as wide and as high.
const vec3 CAR = vec3(0.95, 2.4, 1.9);
const float CAR_DOOR = 0.08;
const vec2 LIFT_DOOR = vec2(0.75, 2.25);
// How far down the car's place in the level is under it.
const float CAR_UP = 136.0;

const vec3 STEEL = vec3(0.285, 0.29, 0.285);
const vec3 BRONZE = vec3(0.36, 0.235, 0.095);

// How far a change is, from 0 to 1. The block comes a little before its round begins.
float lift_since(float time) {
    float s = fract(time / 3.2);
    return s > 0.93 ? 0.0 : s;
}

float opening(float time) {
    return smoothstep(0.02, 0.44, lift_since(time));
}

// The number of the floor a place is on: a cellar, offices, the pools, a ward and a hotel.
int floor_here(Now now) {
    return now.cellar > 0.0 ? 0 : now.hotel > 0.0 ? 4 : now.area.w > 0.0 ? 3 : now.area.z > 0.0 ? 2 : 1;
}

// Where the needle over the doors is when nobody has called. The lift goes up and down by itself.
float wanders(float one, float time) {
    float slot = floor(time / 24.0);
    float was = floor(hash(vec2(slot - 1.0, one)) * 5.0);
    float to = floor(hash(vec2(slot, one)) * 5.0);
    return mix(was, to, smoothstep(0.0, 1.0, (time - slot * 24.0) / max(abs(to - was) * 2.2, 0.1)));
}

// One of the two doors, by how far a place is from where they meet and from the floor. It's brushed, so what's in front of it comes back
// only as a sheen, most of it at a slant. `straight` is 1 for whoever looks right at it.
vec3 lift_door(sampler2D atlas, ivec2 corner, vec2 at, float w, vec3 metal, vec3 light, float straight) {
    vec3 brushed = stain(atlas, corner, vec2(at.x * 2.3, at.y * 0.045));
    vec3 worn = stain(atlas, corner, at * 0.31);
    // two panels that are pressed into it, and rays in the upper one
    float lower = min(min(at.x - 0.10, 0.65 - at.x), min(at.y - 0.22, 0.86 - at.y));
    float upper = min(min(at.x - 0.10, 0.65 - at.x), min(at.y - 1.00, 2.05 - at.y));
    float in_ = max(lower, upper);
    bool upright = min(at.x - 0.10, 0.65 - at.x) < in_ + 0.001;
    float relief = line_cover(in_ - 0.004, 0.006, w) * (upright ? (at.x < 0.375 ? -0.35 : 0.25) : at.y > (lower > upper ? 0.54 : 1.52) ? -0.55 : 0.5);
    vec2 ray = at - vec2(0.10, 1.00);
    float a = atan(ray.x, ray.y);
    float r = length(ray);
    if (upper > 0.012) {
        relief += 0.38 * line_cover((fract(a * 5.73) - 0.5) / 5.73 * r, 0.004, w) * smoothstep(0.17, 0.19, r);
        relief -= 0.45 * line_cover(r - 0.18, 0.005, w) + 0.3 * line_cover(r - 0.13, 0.004, w);
    }
    vec3 c = metal * (0.62 + 0.55 * brushed.b) * (1.0 + relief);
    // hands and trolleys
    c *= 1.0 - 0.45 * smoothstep(0.55, 0.85, worn.g) * smoothstep(1.4, 0.0, at.y);
    c *= 1.0 - 0.75 * line_cover(at.x, 0.007, w);
    // the lamps over it draw it out into upright streaks, brighter towards the top
    float sheen = 0.10 + 0.22 * smoothstep(0.3, 2.2, at.y) + 0.55 * pow(1.0 - straight, 3.0);
    sheen *= 0.55 + 0.9 * smoothstep(0.30, 0.75, brushed.r) * (0.7 + 0.6 * brushed.b);
    return (c + metal * sheen * (1.0 + 0.6 * relief)) * light;
}

// The plate with the buttons. `at` is from its upper left corner.
const vec2 PLATE = vec2(0.30, 0.78);
const int LABELS[35] = int[35](
    72, 79, 84, 69, 76, 32, 32,
    87, 65, 82, 68, 32, 32, 32,
    80, 79, 79, 76, 83, 32, 32,
    79, 70, 70, 73, 67, 69, 83,
    67, 69, 76, 76, 65, 82, 32);

vec3 lift_plate(sampler2D atlas, ivec2 corner, vec2 at, float w, vec3 light, int state, Now now) {
    vec3 worn = stain(atlas, corner, at * vec2(1.1, 0.7));
    vec3 c = BRONZE * (0.75 + 0.5 * worn.b);
    float edge = min(min(at.x, PLATE.x - at.x), min(at.y, PLATE.y - at.y));
    c *= 1.0 - 0.6 * line_cover(edge - 0.012, 0.0018, w);
    c *= light;
    // what floor it's on, or what it says it is
    vec2 q = at - vec2(0.045, 0.040);
    if (q.x > 0.0 && q.y > 0.0 && q.x < 0.21 && q.y < 0.105) {
        float slot = floor(now.time / 0.8);
        int number = floor_here(now);
        bool moves = state == CAR_SHUT;
        if (moves) {
            float odd = hash(vec2(slot, 17.0));
            number = odd < 0.30 ? int(odd * 300.0) : int(hash(vec2(slot, 19.0)) * 5.0);
        }
        bool lost = state >= CAR_ARRIVES;
        vec2 d = (q - vec2(0.105, 0.021)) / 0.0092;
        float on = 0.0;
        if (d.x > -7.0 && d.x < 6.0) {
            int code = lost ? 45 : d.x < 0.0 ? (number > 9 ? 48 + number / 10 : 32) : 48 + number % 10;
            on = dots(atlas, corner, code, vec2(d.x < 0.0 ? d.x + 6.5 : d.x, d.y), w / 0.0092);
        }
        // an arrow for which way it goes
        vec2 v = q - vec2(0.032, 0.052);
        v.y *= hash(vec2(floor(now.time / 9.6), 23.0)) < 0.5 ? 1.0 : -1.0;
        float arrow = moves ? step(abs(v.x), 0.5 * (v.y + 0.026)) * step(v.y, 0.022) * step(0.25, fract(now.time * 1.25)) : 0.0;
        return vec3(0.012, 0.005, 0.004) + vec3(1.0, 0.10, 0.035) * 1.5 * max(on, arrow);
    }
    int row = int(floor((at.y - 0.175) / 0.096));
    if (row >= 0 && row < 6) {
        vec2 b = vec2(at.x - 0.058, at.y - 0.175 - 0.096 * (float(row) + 0.5));
        float r = length(b);
        vec3 face = row == 5 ? vec3(0.42, 0.030, 0.020) : vec3(0.62, 0.58, 0.46);
        c = mix(c, vec3(0.020, 0.014, 0.008), clamp((0.0310 - r) / w + 0.5, 0.0, 1.0));
        c = mix(c, face * light * (1.0 - 0.35 * smoothstep(-0.02, 0.02, b.y)) + (row == 5 ? vec3(0.0) : vec3(0.16, 0.10, 0.03)), clamp((0.0265 - r) / w + 0.5, 0.0, 1.0));
        vec2 d = (vec2(at.x - 0.102, b.y + 0.021)) / 0.0042;
        int n = int(floor(d.x / 6.0));
        if (row < 5 && n >= 0 && n < 7 && d.y > 0.0 && d.y < 10.0) {
            c = mix(c, vec3(0.016, 0.010, 0.005), 0.9 * dots(atlas, corner, LABELS[row * 7 + n], vec2(d.x - 6.0 * float(n), d.y), w / 0.0042));
        }
    }
    return c;
}

// How much of the car's own light gets to a place in it that faces `n`.
vec3 car_light(vec3 q, vec3 n, int state, Now now) {
    vec3 to = vec3(0.0, CAR.y - 0.02, 1.0) - q;
    float far = dot(to, to);
    float much = 0.26 + 1.5 * max(dot(n, to) / sqrt(far), 0.0) / (0.55 + far);
    vec3 off = min(vec3(q.x + CAR.x, q.y, q.z - CAR_DOOR), vec3(CAR.x - q.x, CAR.y - q.y, CAR.z - q.z)) + abs(n) * 9.0;
    vec3 near = 1.0 - 0.38 * exp(-max(off, 0.0) * 7.0);
    // on its way it jolts now and then
    float slot = floor(now.time * 12.0);
    float spell = hash(vec2(floor(now.time * 0.6), 29.0));
    float on = state == CAR_SHUT && spell < 0.30 && hash(vec2(slot, 31.0)) < 0.40 ? 0.25 : 1.0;
    return vec3(1.0, 0.80, 0.52) * much * near.x * near.y * near.z * on;
}

// What's around the doors on the inside: a moulding of brass, and past that the wood the rest of the car has.
vec3 car_frame(sampler2D atlas, ivec2 corner, vec3 q, float w) {
    // how far out from the opening, square at its corners, and whether that's to the side or up
    vec2 off = vec2(abs(q.x) - LIFT_DOOR.x, q.y - LIFT_DOOR.y);
    float out_ = max(off.x, off.y);
    bool jamb = off.x > off.y;
    vec3 brushed = stain(atlas, corner, jamb ? vec2(q.x * 2.3, q.y * 0.045) : vec2(q.y * 2.3, q.x * 0.045));
    if (out_ < 0.062) {
        // a step at the opening, a round part, and a thin one to the wood. Light comes from above, so what turns down is dark
        float lit = jamb ? 0.92 : 1.0;
        float round_ = (out_ - 0.034) / 0.018;
        float up = jamb ? 0.55 : 0.85;
        float shape = out_ < 0.014 ? 0.62 : abs(round_) < 1.0 ? 0.70 + up * exp(-(round_ - 0.35) * (round_ - 0.35) * 7.0) : 0.80;
        shape *= 1.0 - 0.65 * max(line_cover(out_ - 0.014, 0.0035, w), line_cover(out_ - 0.054, 0.003, w));
        // where the two meet at a corner
        shape *= off.x > 0.0 && off.y > 0.0 ? 1.0 - 0.5 * line_cover(off.x - off.y, 0.003, w) : 1.0;
        return BRONZE * shape * lit * (0.80 + 0.40 * brushed.b);
    }
    vec3 c = wood(atlas, corner, jamb ? vec2(q.x, q.y) : vec2(q.y, q.x), jamb ? 1.7 + step(0.0, q.x) : 2.9) * 1.65;
    // the shade of the moulding on it
    c *= 1.0 - 0.55 * exp(-(out_ - 0.062) * 70.0);
    if (jamb) {
        // a plate where feet go, as on the other walls
        c = mix(c, BRONZE * (0.45 + 0.4 * stain(atlas, corner, vec2(q.x * 0.1, q.y * 2.0)).b), clamp((0.15 - q.y) / w + 0.5, 0.0, 1.0));
    }
    return c;
}

// The edge of the wall one sees past the doors from the inside, where they run, and the sill they run in. `at` is where the way out meets
// the front of the wall, and `edge` how far past the opening that is.
vec3 car_reveal(sampler2D atlas, ivec2 corner, vec3 q, vec3 way, vec2 at, float w, vec3 light) {
    if (at.y < 0.0) {
        // steel with two grooves
        float in_ = CAR_DOOR + way.z * (q.y / max(-way.y, 1e-3));
        vec3 c = STEEL * (0.65 + 0.5 * stain(atlas, corner, vec2(q.x * 0.2, in_ * 6.0)).b);
        c *= 1.0 - 0.8 * max(line_cover(in_ - 0.022, 0.010, w), line_cover(in_ - 0.056, 0.010, w));
        return c * light;
    }
    // to the side or above: dark inside of where a door goes, between two edges of metal
    float t = abs(at.x) > LIFT_DOOR.x ? (LIFT_DOOR.x - abs(q.x)) / max(abs(way.x), 1e-3) : (LIFT_DOOR.y - q.y) / max(way.y, 1e-3);
    float in_ = clamp(1.0 + way.z * t / CAR_DOOR, 0.0, 1.0);
    float slot = smoothstep(0.22, 0.30, in_) * smoothstep(0.78, 0.70, in_);
    return BRONZE * mix(0.55, 0.05, slot) * light;
}

// A place on the inside of the car, but for what its mirror and its doorway show.
// `side` is 0 for the back, 1 for the front, 2 and 3 for
// its left and right, 4 for the floor and 5 for the ceiling, as one comes in.
vec3 car_wall(sampler2D atlas, ivec2 corner, vec3 q, int side, float w, int state, Now now) {
    vec3 n = side == 0 ? vec3(0.0, 0.0, -1.0) : side == 1 ? vec3(0.0, 0.0, 1.0) : side == 2 ? vec3(1.0, 0.0, 0.0) : side == 3 ? vec3(-1.0, 0.0, 0.0) : side == 4 ? vec3(0.0, 1.0, 0.0) : vec3(0.0, -1.0, 0.0);
    vec3 light = car_light(q, n, state, now);
    if (side == 5) {
        // a pane of frosted glass with brass bars across it
        vec2 at = vec2(q.x, q.z - 0.99);
        float edge = min(0.60 - abs(at.x), 0.50 - abs(at.y));
        vec3 c = vec3(0.46, 0.40, 0.30) * light * (0.8 + 0.3 * stain(atlas, corner, q.xz * 0.6).g);
        vec3 glass = light * 3.4 * (0.85 + 0.25 * exp(-dot(at, at) * 3.0));
        c = mix(c, glass, clamp(edge / w + 0.5, 0.0, 1.0));
        float bars = max(line_cover(edge, 0.016, w), edge > 0.0 ? max(line_cover((fract(at.x / 0.40 + 0.5) - 0.5) * 0.40, 0.006, w), line_cover((fract(at.y / 0.50) - 0.5) * 0.50, 0.006, w)) : 0.0);
        return mix(c, BRONZE * light * 1.3, bars);
    }
    if (side == 4) {
        // a carpet that a lot of people stood on, most of them by the door
        float rim = min(CAR.x - abs(q.x), min(q.z - CAR_DOOR, CAR.z - q.z));
        vec2 d = abs(fract(q.xz * 4.0) - 0.5);
        float lozenge = abs(d.x + d.y - 0.5);
        vec3 c = mix(vec3(0.135, 0.018, 0.016), vec3(0.24, 0.135, 0.045), line_cover(lozenge * 0.25, 0.010, w) * step(0.13, rim));
        c = mix(c, vec3(0.24, 0.135, 0.045), max(line_cover(rim - 0.13, 0.006, w), line_cover(rim - 0.10, 0.003, w)));
        c *= 0.75 + 0.5 * stain(atlas, corner, q.xz * 1.9).b;
        c = mix(c, vec3(0.075, 0.055, 0.040), 0.55 * smoothstep(0.35, 0.75, stain(atlas, corner, q.xz * 0.35 + 0.2).g + 0.35 * smoothstep(1.2, 0.1, q.z)));
        return c * light * 1.4;
    }
    if (side == 1) {
        return abs(q.x) > LIFT_DOOR.x || q.y > LIFT_DOOR.y ? car_frame(atlas, corner, q, w) * light : lift_door(atlas, corner, vec2(abs(q.x), q.y), w, BRONZE, light, 1.0);
    }
    float along = side == 0 ? q.x : side == 2 ? q.z - 0.99 : 0.99 - q.z;
    if (side == 3) {
        vec2 at = vec2(0.55 - q.z, 1.78 - q.y);
        if (all(greaterThan(at, vec2(0.0))) && all(lessThan(at, PLATE))) {
            return lift_plate(atlas, corner, at, w, light, state, now);
        }
        // its shade on the wood
        vec2 past = max(max(-at, at - PLATE) - vec2(0.0, 0.010), 0.0);
        light *= 1.0 - 0.5 * exp(-length(past) * 60.0);
    }
    // wood in panels
    float each = side == 0 ? 0.6333 : 0.91;
    float number = floor(along / each + 0.5);
    float f = along - number * each;
    bool low = q.y < 0.90;
    float edge = min(each * 0.5 - 0.055 - abs(f), low ? min(q.y - 0.24, 0.80 - q.y) : min(q.y - 1.02, 2.24 - q.y));
    float seed = number * 0.37 + float(side) * 0.61 + (low ? 0.23 : 0.0);
    vec3 c = edge > 0.0 ? wood(atlas, corner, vec2(f, q.y), seed) * 1.5 : wood(atlas, corner, abs(f) > each * 0.5 - 0.055 ? vec2(f, q.y) : vec2(q.y, along), seed + 2.0) * 1.15;
    float relief = line_cover(edge, 0.010, w);
    bool upright = each * 0.5 - 0.055 - abs(f) < edge + 0.001;
    c *= 1.0 - relief * (upright ? (f < 0.0 ? 0.45 : -0.30) : q.y > (low ? 0.52 : 1.6) ? 0.6 : -0.7);
    // where hands and bags have been, the varnish is gone
    c = mix(c, vec3(0.115, 0.070, 0.038), 0.6 * smoothstep(0.58, 0.80, stain(atlas, corner, vec2(along, q.y) * 0.45 + float(side)).g) * smoothstep(1.7, 0.6, q.y));
    // a rail, with its shade under it, and a plate where feet go
    c *= 1.0 - 0.5 * smoothstep(0.060, 0.0, abs(q.y - 0.875)) * step(q.y, 0.935);
    float up = (q.y - 0.930) / 0.024;
    c = mix(c, BRONZE * (0.35 + 1.5 * exp(-(up - 0.35) * (up - 0.35) * 9.0)), clamp((0.024 - abs(q.y - 0.930)) / w + 0.5, 0.0, 1.0));
    c = mix(c, BRONZE * (0.45 + 0.4 * stain(atlas, corner, vec2(along * 0.1, q.y * 2.0)).b), clamp((0.15 - q.y) / w + 0.5, 0.0, 1.0));
    return c * light * 1.5;
}

// Where a ray meets the inside of the car, from a place in it or in its doorway: that place, and which side it's on.
vec4 car_meets(vec3 q, vec3 way) {
    vec3 to = vec3(way.x > 0.0 ? CAR.x : -CAR.x, way.y > 0.0 ? CAR.y : 0.0, way.z > 0.0 ? CAR.z : CAR_DOOR);
    vec3 t = (to - q) / (sign(way) * max(abs(way), 1e-5));
    float least = min(t.x, min(t.y, t.z));
    int side = least == t.x ? (way.x > 0.0 ? 3 : 2) : least == t.y ? (way.y > 0.0 ? 5 : 4) : way.z > 0.0 ? 0 : 1;
    return vec4(q + way * least, float(side));
}

// The mirror at its back: where its middle is and half its size. For whoever is in the car it's a hole, with the car the other way around
// behind it, so the plugin can have someone stand in there who does as they do. What's behind it is one side that far in, which is
// all drawn by what one would see in the glass.
const vec4 GLASS = vec4(0.0, 1.625, 0.84, 0.575);
const float BEHIND = 4.10;
const vec3 GLASS_TINT = vec3(0.86, 0.90, 0.85);

// How far within the mirror's rim a place on the back is.
float in_glass(vec2 at) {
    vec2 rim = GLASS.zw - abs(at - GLASS.xy);
    return min(rim.x, rim.y);
}

// How much of its silver has gone there, which is mostly in the corners.
float worn_off(sampler2D atlas, ivec2 corner, vec2 at) {
    vec2 rim = GLASS.zw - abs(at - GLASS.xy);
    return smoothstep(0.76, 0.90, stain(atlas, corner, at * 0.55 + 0.3).g * 0.8 + 0.42 * exp(-min(rim.x, rim.y) * 26.0) + 0.20 * exp(-length(rim) * 9.0));
}

// The same place, and the mirror's frame.
vec3 car_inside(sampler2D atlas, ivec2 corner, vec3 q, int side, float w, int state, Now now) {
    float edge = side == 0 ? in_glass(q.xy) : -1.0;
    if (edge < -0.035) {
        return car_wall(atlas, corner, q, side, w, state, now);
    }
    vec3 light = car_light(q, vec3(0.0, 0.0, -1.0), state, now);
    return edge < 0.0 ? BRONZE * light * (1.0 + 0.8 * line_cover(edge + 0.012, 0.004, w) - 0.5 * line_cover(edge + 0.001, 0.003, w)) : vec3(0.055, 0.045, 0.030) * light;
}

// The front of a lift, at a place `u` from its middle along the wall and `y` over the floor. `way` is how one looks at it: to the right, up
// and in. `one` tells it from others, `light` is what there is in the room and `shows` how much of it one sees in the dial's glass. In the
// mirror in the car one sees it from `further` behind there.
vec3 lift_front(sampler2D atlas, ivec2 corner, int state, float u, float y, vec3 way, float grain, float more, vec3 light, float one, Now now, out vec3 shows, out float further) {
    shows = vec3(0.0);
    further = 0.0;
    float since = lift_since(now.time);
    if (y > LIFT_DOOR.y) {
        // a dial over the doors, that says where it is
        float home = float(floor_here(now));
        float at = state == LIFT_SHUT ? wanders(one, now.time) : state == LIFT_COMES ? mix(wanders(one, now.time - since * 3.2), home, smoothstep(0.03, 0.85, since)) : state == LIFT_CLOSES ? mix(home, wanders(one, now.time + (1.0 - since) * 3.2), smoothstep(0.50, 0.90, since)) : home;
        vec2 q = vec2(u, y - 2.415);
        float r = length(q);
        vec3 c = BRONZE * (0.7 + 0.5 * stain(atlas, corner, vec2(u, y * 0.2)).b) * light;
        vec3 face = vec3(0.60, 0.53, 0.38) * (0.75 + 0.35 * stain(atlas, corner, q * 0.9 + one).g) * light;
        float on = clamp(min(0.395 - r, q.y) / grain + 0.5, 0.0, 1.0);
        shows = vec3(0.03) * on;
        float a = atan(q.x, max(q.y, 1e-4));
        // five floors, 40 degrees apart
        float n = clamp(floor(a / 0.6632 + 2.5), 0.0, 4.0);
        float off = a - (n - 2.0) * 0.6632;
        vec3 ink = vec3(0.020, 0.014, 0.010);
        face = mix(face, ink, line_cover(off * r, 0.0045, grain) * step(0.325, r) * step(r, 0.375));
        face = mix(face, ink, line_cover(r - 0.380, 0.003, grain));
        vec2 d = (q - 0.265 * vec2(sin((n - 2.0) * 0.6632), cos((n - 2.0) * 0.6632))) * vec2(1.0, -1.0) / 0.0105 + vec2(2.5, 4.0);
        if (d.x > 0.0 && d.y > 0.0 && d.x < 6.0 && d.y < 10.0) {
            face = mix(face, ink, dots(atlas, corner, 48 + int(n), d, grain / 0.0105));
        }
        float needle = hand(q * vec2(1.0, -1.0), (at - 2.0) * 0.6632 / 6.2831853, 0.0, 0.335, 0.0075, grain);
        face = mix(face * (1.0 - 0.35 * hand(q * vec2(1.0, -1.0) - vec2(0.008, 0.012), (at - 2.0) * 0.6632 / 6.2831853, 0.0, 0.335, 0.0075, 0.02)), vec3(0.20, 0.012, 0.010) * light, needle);
        face = mix(face, BRONZE * light * 1.4, clamp((0.034 - r) / grain + 0.5, 0.0, 1.0));
        return mix(c, face, on);
    }
    float open = state == LIFT_OPENS ? opening(now.time) : state == LIFT_OPEN ? 1.0 : state == LIFT_CLOSES ? 1.0 - opening(now.time) : 0.0;
    vec3 metal = mix(STEEL, BRONZE, step(0.5, now.hotel));
    float in_ = max(way.z, 0.02);
    vec2 s = way.xy / in_;
    // the sides of the hole, up to the doors
    vec2 deep = (LIFT_DOOR * vec2(1.0, 0.5) * sign(s) - vec2(u, y - LIFT_DOOR.y * 0.5)) * sign(s) / (abs(s) + 1e-4);
    float until = min(deep.x, deep.y);
    if (until < CAR_DOOR * 0.6) {
        return metal * light * (0.75 - 0.5 * until / CAR_DOOR);
    }
    float from = CAR_DOOR * 0.6;
    vec2 at = vec2(u, y) + s * from;
    float w = grain + more * from;
    float gap = open * LIFT_DOOR.x;
    if (abs(at.x) > gap || open <= 0.0) {
        // in the shade of the frame
        float shade = 1.0 - 0.45 * exp(-(LIFT_DOOR.y - at.y) * 14.0) - 0.25 * exp(-(LIFT_DOOR.x - abs(at.x)) * 20.0);
        // and lit from the side, as they part
        vec3 c = lift_door(atlas, corner, vec2(abs(at.x) - gap, at.y), w, metal, light * shade, way.z);
        float rim = open > 0.0 ? line_cover(abs(at.x) - gap, 0.006, w) : 0.0;
        return mix(c, vec3(1.0, 0.80, 0.52) * 0.8, rim);
    }
    vec3 way_ = vec3(s, 1.0);
    vec3 q = vec3(at + s * (CAR_DOOR - from), CAR_DOOR + 1e-3);
    vec4 there = car_meets(q, way_);
    float deep_ = there.z;
    vec3 tint = vec3(1.25);
    if (int(there.w) == 0 && in_glass(there.xy) > 0.0 && worn_off(atlas, corner, there.xy) < 0.5) {
        there = car_meets(there.xyz - vec3(0.0, 0.0, 0.001), vec3(s, -1.0));
        deep_ = 2.0 * CAR.z - there.z;
        tint *= GLASS_TINT;
        if (int(there.w) == 1 && abs(there.x) < gap && there.y < LIFT_DOOR.y) {
            // back out through the doors, and into the room
            shows = GLASS_TINT;
            further = 2.0 * CAR.z;
            return vec3(0.0);
        }
    }
    return car_inside(atlas, corner, there.xyz, int(there.w), grain + more * deep_, CAR_WAITS, now) * tint;
}

// The inside of the car, for whoever is in it. `q` is a place in it and `way` how one looks at it, as the car has it. `through` is whether
// one looks out into the room there.
vec3 in_the_car(sampler2D atlas, ivec2 corner, int state, int side, vec3 q, vec3 way, float w, float one, Now now, out bool through) {
    through = false;
    float open = state == CAR_WAITS || state == CAR_THERE ? 1.0 : state == CAR_LEAVES ? 1.0 - opening(now.time) : state == CAR_ARRIVES ? opening(now.time) : 0.0;
    if (side != 1 || abs(q.x) > LIFT_DOOR.x || q.y > LIFT_DOOR.y) {
        return car_inside(atlas, corner, q, side, w, state, now) * 1.25;
    }
    float gap = open * LIFT_DOOR.x;
    if (abs(q.x) > gap || open <= 0.0) {
        vec3 light = car_light(q, vec3(0.0, 0.0, 1.0), state, now);
        return lift_door(atlas, corner, vec2(abs(q.x) - gap, q.y), w, BRONZE, light, -way.z) * 1.25;
    }
    vec2 at = q.xy + way.xy * (CAR_DOOR / max(-way.z, 0.02));
    if (abs(at.x) > LIFT_DOOR.x || at.y > LIFT_DOOR.y || at.y < 0.0) {
        return car_reveal(atlas, corner, q, way, at, w, car_light(q, vec3(0.0, 0.0, 1.0), state, now)) * 1.25;
    }
    if (state <= CAR_LEAVES) {
        through = true;
        return vec3(0.0);
    }
    // Nothing, but for the light that falls out on the floor
    vec3 c = vec3(0.0);
    float in_ = max(-way.z, 0.02);
    if (way.y < 0.0) {
        vec3 at = q + way * (q.y / -way.y);
        float far = max(-at.z, 0.0);
        float wide = LIFT_DOOR.x + 0.55 * far;
        c = vec3(0.30, 0.25, 0.17) * (0.5 + 0.8 * stain(atlas, corner, at.xz * 0.35 + one).g) * exp(-far * 1.9) * smoothstep(wide + 0.10 + 0.3 * far, wide - 0.10, abs(at.x)) * 0.55;
    }
    // at times somebody waits for it out there
    if (hash(vec2(floor(now.time / 38.4), one)) < 0.3) {
        vec3 at = q + way * (2.6 / in_);
        c = mix(c, vec3(0.014, 0.011, 0.007) * smoothstep(1.9, 0.0, at.y), person(vec2(at.x - 0.25 + 0.5 * one, at.y) / 1.9, 0.02));
    }
    return c;
}
