// The sizes of the lifts, how their doors move, and whoever looks into a lift's mirror from the room in front of it.
//
// The car one sees from there is only drawn on the wall. For someone to be in its mirror, the plugin has something stand in the wall that
// only their own game has: a mannequin with their skin, a fifth of its size, on fire. That's how the shaders know it, as nothing else in
// the level is as bright. entity.vsh puts it where a mirror would show them, by where the camera is, so it's never a moment late.

// Half as wide as the car is, how high and how deep, from the wall's surface. Its doors are this thick, half as wide and as high.
const vec3 CAR = vec3(0.95, 2.4, 1.9);
const float CAR_DOOR = 0.08;
const vec2 LIFT_DOOR = vec2(0.75, 2.25);
// The mirror at the back of the car: where its middle is and half its size.
const vec4 GLASS = vec4(0.0, 1.625, 0.84, 0.575);
const vec3 GLASS_TINT = vec3(0.86, 0.90, 0.85);

// How much of a lift's mirror has lost its silver there, which is mostly in the corners.
float worn_off(vec2 at, float spots) {
    vec2 rim = GLASS.zw - abs(at - GLASS.xy);
    return smoothstep(0.76, 0.90, spots * 0.8 + 0.42 * exp(-min(rim.x, rim.y) * 26.0) + 0.20 * exp(-length(rim) * 9.0));
}

// The same for a mirror on a wall, `q` from 0 to 1 across it and down.
float silver_gone(vec2 q, float spots) {
    vec2 rim = min(q, 1.0 - q) * vec2(0.72, 1.0);
    return smoothstep(0.62, 0.80, spots * 0.8 + 0.55 * exp(-min(rim.x, rim.y) * 18.0));
}

// How far a change is, from 0 to 1. The block comes a little before its round begins.
float lift_since(float time) {
    float s = fract(time / 3.2);
    return s > 0.93 ? 0.0 : s;
}

float opening(float time) {
    return smoothstep(0.02, 0.44, lift_since(time));
}

// How much smaller it is, and how high up it stands. plugin/mirror.calx has the same.
const float IMAGE_SIZE = 0.2;
const float IMAGE_UP = 65.35;

// Whether a corner of something that's `lit` is part of such an image. `at` is where it is and `eye` where the camera is, both from the
// same whole block, and `up` how high that block is. It gives the place the mirror shows it at, from the camera, and `flat_` where to
// draw that: right before the wall. `from` is where it's really seen from, from the camera, which sways as one walks. `glass` is what
// in_mirror needs.
bool is_image(vec3 at, vec3 eye, float up, float lit, vec3 from, out vec3 seen, out vec3 flat_, out vec4 glass) {
    seen = vec3(0.0);
    flat_ = vec3(0.0);
    glass = vec4(0.0);
    float high = at.y + up - IMAGE_UP;
    if (lit < 0.99 || high < -0.02 || high > 0.45) {
        return false;
    }
    vec2 f = fract(at.xz);
    // it stands between the two blocks of the wall, a quarter, a half or three into it, which says what the doors do
    bool along_x = abs(f.x - 0.5) > 0.36;
    if (!along_x && abs(f.y - 0.5) <= 0.36) {
        return false;
    }
    float l = along_x ? at.x : at.z;
    float n = along_x ? at.z : at.x;
    float eye_l = along_x ? eye.x : eye.z;
    float eye_n = along_x ? eye.z : eye.x;
    float middle = floor(l + 0.5);
    float block = floor(n);
    float into = floor((n - block) * 4.0 + 0.5) * 0.25;
    float way = eye_n > block + 0.5 ? 1.0 : -1.0;
    float front = block + (way > 0.0 ? 1.0 : 0.0);
    // what it's like in its own size, from its feet
    vec3 own = vec3(l - middle, high, n - block - into) / IMAGE_SIZE;
    float to_front = abs(eye_n - front);
    float far = 2.0 * (to_front + CAR.z);
    float feet = max(64.0 - up - eye.y, -1.62);
    vec3 there = vec3(own.x, feet + own.y, -way * far + own.z);
    float d = max(abs(there.z), 0.1);
    vec3 start = along_x ? from : from.zyx;
    vec3 close = start + (there - start) * ((-way * (to_front - 0.03 + 0.02 * clamp(d - far, -0.8, 0.8)) - start.z) / (-way * d - start.z));
    seen = along_x ? there : there.zyx;
    flat_ = along_x ? close : close.zyx;
    glass = vec4(along_x ? 1.0 : 2.0, to_front, middle - eye_l, abs(block + into - front));
    return true;
}

// The same for a mirror on a wall, whose image is lower, in the middle of its block and a little towards the side the glass is on.
// plugin/glasses.calx has the same. The glass is that far before the block, and this is its middle, over the carpet, and half its size.
const float HANGS_UP = 64.85;
const float HANGS_TOWARDS = 0.3;
const float HANGS_OUT = 0.0125;
const vec3 HANGS = vec3(1.5625, 0.2406, 0.3281);

bool hangs(vec3 at, vec3 eye, ivec3 block, float lit, vec3 from, out vec3 seen, out vec3 flat_, out vec4 glass) {
    float up = float(block.y);
    seen = vec3(0.0);
    flat_ = vec3(0.0);
    glass = vec4(0.0);
    float high = at.y + up - HANGS_UP;
    vec2 off = fract(at.xz) - 0.5;
    if (lit < 0.99 || high < -0.02 || high > 0.45 || max(abs(off.x), abs(off.y)) < 0.13) {
        return false;
    }
    bool along_x = abs(off.y) > abs(off.x);
    float l = along_x ? at.x : at.z;
    float n = along_x ? at.z : at.x;
    float way = sign(along_x ? off.y : off.x);
    float front = floor(n) + 0.5 + way * (0.5 + HANGS_OUT);
    vec3 own = vec3(l - floor(l) - 0.5, high, n - floor(n) - 0.5 - way * HANGS_TOWARDS) / IMAGE_SIZE;
    float to_front = way * ((along_x ? eye.z : eye.x) - front);
    if (to_front < 0.05) {
        return false;
    }
    float feet = max(64.0 - up - eye.y, -1.62);
    float far = 2.0 * to_front;
    vec3 there = vec3(own.x, feet + own.y, -way * far + own.z);
    float d = max(abs(there.z), 0.1);
    vec3 start = along_x ? from : from.zyx;
    vec3 close = start + (there - start) * ((-way * (to_front - 0.012 + 0.008 * clamp(d - far, -0.8, 0.8)) - start.z) / (-way * d - start.z));
    seen = along_x ? there : there.zyx;
    flat_ = along_x ? close : close.zyx;
    // the block the glass is in tells it from others, as in draw_level
    ivec2 cell = ivec2(floor(l), floor(n) + way);
    float one = hash(vec2((block.xz + (along_x ? cell : cell.yx)) % 240) + 101.0);
    glass = vec4(along_x ? 6.0 : 7.0, to_front, floor(l) + 0.5 - (along_x ? eye.x : eye.z), one);
    return true;
}

// What really is before a mirror, in that mirror. `at` is a corner of it from the camera, which is `eye` from the whole block it's in, and
// `code` says which mirror: its block, by the last 8 bits, and 208 with the way it faces, and 4, 8 or 12 more for a lift's while its doors
// open, are open or close. plugin/stitcher.calx sends that. The rest is as in is_image and hangs, for in_mirror and on_hanging.
bool reflected(vec3 at, vec3 eye, ivec3 block, ivec3 code, vec3 from, out vec3 seen, out vec3 flat_, out vec4 glass) {
    seen = vec3(0.0);
    flat_ = vec3(0.0);
    glass = vec4(0.0);
    int kind = code.r - 208;
    if (kind < 0 || kind > 15) {
        return false;
    }
    int faces = kind & 3;
    int doors = kind >> 2;
    ivec2 cell = ((code.gb - block.xz + 128) & 255) - 128;
    bool along_x = (faces & 1) == 0;
    float way = faces == 1 || faces == 2 ? 1.0 : -1.0;
    cell = along_x ? cell : cell.yx;
    float eye_l = along_x ? eye.x : eye.z;
    float front = float(cell.y) + 0.5 + way * (0.5 + (doors > 0 ? 0.0 : HANGS_OUT));
    float to_front = way * ((along_x ? eye.z : eye.x) - front);
    if (to_front < 0.05) {
        return false;
    }
    // how far the glass itself is
    float to_glass = to_front + (doors > 0 ? CAR.z : 0.0);
    vec3 there = along_x ? at : at.zyx;
    float d = 2.0 * to_glass + max(way * there.z, 0.001 - to_glass);
    there.z = -way * d;
    // Whoever looks is in there too, and what's nearer to the glass than they are goes before them
    float after = d - 2.0 * to_glass;
    after = sign(after) * (min(abs(after), 0.4) + 0.4 * (1.0 - exp(-max(abs(after) - 0.4, 0.0) / 3.0)));
    float before = doors > 0 ? 0.03 - 0.02 * after : 0.012 - 0.008 * after;
    vec3 start = along_x ? from : from.zyx;
    vec3 close = start + (there - start) * ((-way * (to_front - before) - start.z) / (-way * d - start.z));
    seen = along_x ? there : there.zyx;
    flat_ = along_x ? close : close.zyx;
    if (doors > 0) {
        // the middle of its doors is between two blocks
        float middle = float(cell.x) + 0.5 + (along_x ? 0.5 : -0.5) * way;
        glass = vec4(along_x ? 1.0 : 2.0, to_front, middle - eye_l, float(doors) * 0.25);
    } else {
        ivec2 on = cell + ivec2(0, int(way));
        float one = hash(vec2((block.xz + (along_x ? on : on.yx)) % 240) + 101.0);
        glass = vec4(along_x ? 6.0 : 7.0, to_front, float(cell.x) + 0.5 - eye_l, one);
    }
    return true;
}

// Where on that glass one sees something, from 0 to 1 across it and down.
vec2 on_hanging(vec3 seen, vec3 from, vec4 glass, float up) {
    vec3 start = glass.x < 6.5 ? from : from.zyx;
    vec3 way = (glass.x < 6.5 ? seen : seen.zyx) - start;
    vec2 on = start.xy + vec2(-glass.z, up) + way.xy * ((glass.y - sign(way.z) * start.z) / max(abs(way.z), 0.01));
    on.x *= glass.x < 6.5 ? -sign(way.z) : sign(way.z);
    return 0.5 + 0.5 * vec2(on.x, HANGS.x - on.y) / HANGS.yz;
}

// Whether one sees that in the mirror, past the doors. `up` is how high the camera is over the carpet.
bool in_mirror(vec3 seen, vec3 from, vec4 glass, float up, float time) {
    vec3 start = glass.x < 1.5 ? from : from.zyx;
    vec3 way = (glass.x < 1.5 ? seen : seen.zyx) - start;
    float side = sign(way.z);
    vec2 to = start.xy + vec2(-glass.z, up);
    vec2 door = to + way.xy * ((glass.y - side * start.z) / max(abs(way.z), 0.01));
    vec2 on = to + way.xy * ((glass.y + CAR.z - side * start.z) / max(abs(way.z), 0.01));
    float gap = LIFT_DOOR.x * (glass.w < 0.35 ? opening(time) : glass.w > 0.65 ? 1.0 - opening(time) : 1.0);
    if (abs(door.x) > gap || door.y > LIFT_DOOR.y || any(greaterThan(abs(on - GLASS.xy), GLASS.zw - 0.012))) {
        return false;
    }
    on.x *= glass.x < 1.5 ? -side : side;
    return worn_off(on, stain_g(on * 0.55 + 0.3)) < 0.5;
}
