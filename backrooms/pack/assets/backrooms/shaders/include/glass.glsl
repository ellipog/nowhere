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

// Whether one sees that in the mirror, past the doors. `up` is how high the camera is over the carpet.
bool in_mirror(vec3 seen, vec3 from, vec4 glass, float up, float time) {
    vec3 start = glass.x < 1.5 ? from : from.zyx;
    vec3 way = (glass.x < 1.5 ? seen : seen.zyx) - start;
    float side = sign(way.z);
    vec2 to = start.xy + vec2(-glass.z, up);
    vec2 door = to + way.xy * ((glass.y - side * start.z) / max(abs(way.z), 0.01));
    vec2 on = to + way.xy * ((glass.y + CAR.z - side * start.z) / max(abs(way.z), 0.01));
    float gap = LIFT_DOOR.x * (glass.w < 0.35 ? opening(time) : glass.w > 0.65 ? 1.0 - opening(time) : 1.0);
    return abs(door.x) < gap && door.y < LIFT_DOOR.y && all(lessThan(abs(on - GLASS.xy), GLASS.zw - 0.012));
}
