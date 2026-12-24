// What shines by itself: machines, signs and screens. The texture says which four are nearest to each block, out of those in
// its own piece.

const ivec2 GLOWS_AT = ivec2(2960, 0);
const ivec2 MORE_GLOWS_AT = ivec2(672, 3584);
const int VENDING = 1;
const int SIGN = 2;
const int MONITOR = 3;
const int FILMS = 4;
// How far each kind goes, how far its front is from the middle of its block, how high up, half its width and its height, and how strong it is.
const float GLOW_REACH[5] = float[5](0.0, 6.5, 5.5, 3.6, 5.5);
const vec4 GLOW_SHAPE[5] = vec4[5](vec4(0.0), vec4(0.56, 1.05, 0.33, 0.50), vec4(0.66, 2.35, 0.37, 0.17), vec4(0.15, 1.27, 0.17, 0.12), vec4(0.60, 1.50, 0.40, 0.22));
const float GLOW_POWER[5] = float[5](0.0, 1.62, 0.80, 1.0, 1.15);
const vec2 AHEAD[4] = vec2[4](vec2(0.0, -1.0), vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(-1.0, 0.0));

// Which kind twelve bits stand for. The last has the number that's left, which can't be nothing at all, as nothing is that far off.
int glow_kind(int bits) {
    return bits == 0 ? 0 : (bits >> 10) == 0 ? FILMS : bits >> 10;
}

// What a screen throws on what's in front of it, by what's on it.
vec3 screen_light(ivec2 cell, Now now) {
    float one = hash(vec2(lamp_of(cell)) + 101.0);
    ivec4 program = PROGRAMS[now.area.w > 0.5 ? WARD[int(fract(one * 37.0) * 64.0)] : OFFICE[int(fract(one * 37.0) * 64.0)]];
    int behind = program.w >> 4;
    if (now.dark > 0.5 && behind != SHOWS_CAMERA && behind != SHOWS_MAP) {
        float slot = now.time * 14.0;
        return vec3(0.80, 0.88, 1.0) * (0.55 + 0.40 * mix(hash(vec2(floor(slot), one)), hash(vec2(floor(slot) + 1.0, one)), fract(slot)));
    }
    int look = program.w & 15;
    return look == LOOK_GREEN ? vec3(0.05, 0.52, 0.17) : look == LOOK_AMBER ? vec3(0.55, 0.27, 0.03) : look == LOOK_PAPER ? vec3(0.95, 0.98, 0.98) : look == LOOK_COLOR ? vec3(0.28, 0.36, 0.70) : vec3(0.38, 0.43, 0.50);
}

// A picture that shines, on the front of a block: from where along it and how high up, and to where.
const vec4 SIGN_FRONT = vec4(-0.366, 2.178, 0.366, 2.509);
const vec4 WINDOW_FRONT = vec4(-0.390, 0.534, 0.228, 1.505);
const vec4 BRAND_FRONT = vec4(-0.434, 1.603, 0.434, 1.810);
const vec4 SCREEN_FRONT = vec4(-0.17, 1.15, 0.17, 1.39);
const vec4 FILMS_FRONT = vec4(-0.42, 1.26, 0.42, 1.75);

vec3 picture_at(sampler2D atlas, ivec2 corner, vec4 picture, vec4 front, vec2 at) {
    vec2 q = (at - front.xw) / (front.zy - front.xw);
    if (any(lessThan(q, vec2(0.0))) || any(greaterThan(q, vec2(1.0)))) {
        return vec3(0.0);
    }
    return to_linear(textureLod(atlas, (vec2(corner) + picture.xy + q * picture.zw) / vec2(textureSize(atlas, 0)), 0.0).rgb) * 1.25;
}

// What shines at a place on the front of something, as one sees it elsewhere. `texel` is what shines near the block `near`, `there`
// is the block it's on, and `n` is the way it faces.
vec3 shines_at(sampler2D atlas, ivec2 corner, ivec3 texel, ivec2 near, ivec2 there, vec3 at, vec3 n, Now now) {
    ivec2 two = ivec2(texel.r << 4 | texel.g >> 4, (texel.g & 15) << 8 | texel.b);
    int bits = near + ivec2(two.x >> 4 & 15, two.x & 15) - 8 == there ? two.x : near + ivec2(two.y >> 4 & 15, two.y & 15) - 8 == there ? two.y : 0;
    int kind = glow_kind(bits);
    vec2 ahead = AHEAD[bits >> 8 & 3];
    if (kind == 0 || dot(n.xz, ahead) < 0.5) {
        return vec3(0.0);
    }
    vec2 on = vec2(dot(at.xz - vec2(there) - 0.5, vec2(ahead.y, -ahead.x)), at.y);
    if (kind == SIGN) {
        return picture_at(atlas, corner, EXIT, SIGN_FRONT, on);
    }
    if (kind == FILMS) {
        return picture_at(atlas, corner, XRAY, FILMS_FRONT, on) * still_on(lamp_of(there), now.dark, now.time);
    }
    if (kind == VENDING) {
        return (picture_at(atlas, corner, WINDOW, WINDOW_FRONT, on) + picture_at(atlas, corner, BRAND, BRAND_FRONT, on)) * still_on(lamp_of(there), now.dark, now.time);
    }
    return all(greaterThan(on, SCREEN_FRONT.xy)) && all(lessThan(on, SCREEN_FRONT.zw)) ? screen_light(there, now) : vec3(0.0);
}