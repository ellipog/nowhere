// What shines by itself: machines, signs and screens. The texture says which four are nearest to each block, out of those in
// its own piece.

ivec2 glows_at(int set) {
    return ivec2(2960, (set - 1) * 216);
}

ivec2 more_glows_at(int set) {
    return set < 7 ? ivec2(576 + set * 96, 3584) : ivec2(2848 + (set - 7) * 96, 3112);
}

const int VENDING = 1;
const int SIGN = 2;
const int MONITOR = 3;
const int FILMS = 4;
const int SCONCE = 5;
const int CHANDELIER = 6;
const int TABLE_LAMP = 7;
const int CAGE_LAMP = 8;
const int OVEN = 9;
// How far each kind goes, how far its front is from the middle of its block, how high up, half its width and its height, and how strong it is.
const float GLOW_REACH[10] = float[10](0.0, 6.5, 5.5, 3.6, 5.5, 4.5, 6.0, 4.5, 5.0, 5.0);
const vec4 GLOW_SHAPE[10] = vec4[10](vec4(0.0), vec4(0.56, 1.05, 0.33, 0.50), vec4(0.66, 2.35, 0.37, 0.17), vec4(0.15, 1.27, 0.17, 0.12), vec4(0.60, 1.50, 0.40, 0.22),
                                     vec4(0.69, 1.69, 0.28, 0.09), vec4(0.0, 2.69, 0.42, 0.06), vec4(0.0, 1.24, 0.20, 0.15), vec4(0.66, 2.37, 0.12, 0.12), vec4(0.47, 0.50, 0.17, 0.12));
const float GLOW_POWER[10] = float[10](0.0, 1.62, 0.80, 1.0, 1.15, 0.52, 0.85, 0.65, 0.60, 1.10);
const vec2 AHEAD[4] = vec2[4](vec2(0.0, -1.0), vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(-1.0, 0.0));

// Which kind twelve bits stand for. The last has the number that's left, which can't be nothing at all, as nothing is that far off.
// A hotel and a cellar have kinds of their own.
int glow_kind(int bits, int set) {
    if (bits == 0) {
        return 0;
    }
    int kind = bits >> 10;
    if (set >= 7 && kind != SIGN) {
        return set == 7 ? (kind == 0 ? SCONCE : kind == 1 ? CHANDELIER : TABLE_LAMP) : kind == 0 ? CAGE_LAMP : OVEN;
    }
    return kind == 0 ? FILMS : kind;
}

// The light of those, in the block `cell`. They're on the wires of the ceiling's lamps, but for the fire.
vec3 lamp_light(int kind, ivec2 cell, Now now) {
    if (kind == OVEN) {
        float one = hash(vec2(lamp_of(cell)) + 101.0) * 40.0;
        float beat = now.time * 5.0 + one;
        return vec3(1.0, 0.40, 0.10) * (0.72 + 0.28 * mix(hash(vec2(floor(beat), one)), hash(vec2(floor(beat) + 1.0, one)), fract(beat)) + 0.10 * sin(now.time * 1.7 + one));
    }
    return (kind == CAGE_LAMP ? vec3(1.0, 0.86, 0.62) : vec3(1.0, 0.66, 0.34)) * still_on(lamp_of(cell), now.dark, now.time);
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
vec3 shines_at(sampler2D atlas, ivec2 corner, ivec3 texel, ivec2 near, ivec2 there, vec3 at, vec3 n, int set, Now now) {
    ivec2 two = ivec2(texel.r << 4 | texel.g >> 4, (texel.g & 15) << 8 | texel.b);
    int bits = near + ivec2(two.x >> 4 & 15, two.x & 15) - 8 == there ? two.x : near + ivec2(two.y >> 4 & 15, two.y & 15) - 8 == there ? two.y : 0;
    int kind = glow_kind(bits, set);
    vec2 ahead = AHEAD[bits >> 8 & 3];
    bool around = kind == CHANDELIER || kind == TABLE_LAMP;
    if (kind == 0 || !around && dot(n.xz, ahead) < 0.5) {
        return vec3(0.0);
    }
    vec2 on = vec2(dot(at.xz - vec2(there) - 0.5, around ? vec2(n.z, -n.x) : vec2(ahead.y, -ahead.x)), at.y);
    if (kind >= SCONCE) {
        vec2 off = abs(on - vec2(0.0, GLOW_SHAPE[kind].y)) - GLOW_SHAPE[kind].zw;
        return max(off.x, off.y) < 0.0 ? 1.4 * lamp_light(kind, there, now) : vec3(0.0);
    }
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