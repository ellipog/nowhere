// The big picture of the Backrooms in the atlas, and the light in it.
//
// It's one texture of 3072 by 3584. The first eight squares of 512 are:
//
//   wallpaper      its bumps      carpet        its bumps
//   ceiling tiles  their bumps    small parts   noise
//
// Under them is the walls' light, and to the right the floor's, the ceiling's and the plan, for all the pieces the level is
// made of. The photographs on the furniture are under those. How lit each corner of the furniture is comes with its model.

const vec2 WHOLE = vec2(3072.0, 3584.0);
const vec2 FLOOR_LIGHT = vec2(2064.0, 16.0);
const vec2 CEILING_LIGHT = vec2(2064.0, 1776.0);
const ivec2 PLAN = ivec2(2480, 1776);
// How high the ceiling is, and the top of a doorway.
const float TOP = 3.0;
const float HEAD = 2.0;

// The corner of our texture in the atlas, in pixels. The biggest sprite comes first, after an edge whose width depends on
// the player's mipmap and anisotropy settings.
bool find_level(sampler2D atlas, vec2 uv, out ivec2 corner) {
    for (int i = 0; i < 9; i++) {
        int p = 1 << (i + 4) % 9;
        ivec3 a = ivec3(texelFetch(atlas, ivec2(p, p), 0).rgb * 255.0 + 0.5);
        ivec3 b = ivec3(texelFetch(atlas, ivec2(p + 1, p), 0).rgb * 255.0 + 0.5);
        if (a == ivec3(11, 87, 199) && b == ivec3(203, 5, 61)) {
            corner = ivec2(p);
            vec2 at = uv * vec2(textureSize(atlas, 0)) - vec2(corner);
            return all(greaterThan(at, vec2(-0.5))) && all(lessThan(at, WHOLE + 0.5));
        }
    }
    corner = ivec2(0);
    return false;
}

vec3 to_linear(vec3 c) {
    return c * c * (c * 0.305306011 + 0.682171111) + c * 0.012522878;
}

vec3 to_srgb(vec3 c) {
    return max(1.055 * pow(max(c, 0.0), vec3(1.0 / 2.4)) - 0.055, 0.0);
}

// The picture's curve, which the camcorder undoes to get the light back.
const float EXPOSURE = 1.45;

vec3 expose(vec3 c) {
    return to_srgb(1.0 - exp(-c * EXPOSURE));
}

// A surface that repeats each block. Seen at a slant it takes several samples along the way it's squeezed.
// Too far off for that, it's all its middle colour, which is `mean`.
vec3 surface(sampler2D atlas, ivec2 corner, vec2 part, vec2 at, vec2 gx, vec2 gy, vec3 mean, float fine) {
    vec2 size = vec2(textureSize(atlas, 0));
    float lx = dot(gx, gx);
    float ly = dot(gy, gy);
    vec2 far = lx > ly ? gx : gy;
    vec2 near = lx > ly ? gy : gx;
    float long_ = max(sqrt(max(lx, ly)), 1e-6);
    float short_ = max(sqrt(min(lx, ly)), long_ / 14.0);
    int n = int(clamp(ceil(long_ / short_), 1.0, 14.0));
    vec2 step_ = far / float(n);
    float each = max(long_ / float(n), short_);
    vec2 dx = normalize(far + 1e-9) * each * 480.0 / size;
    vec2 dy = vec2(-dx.y, dx.x);
    vec4 sum = vec4(0.0);
    for (int i = 0; i < n; i++) {
        vec2 q = at + step_ * (float(i) - 0.5 * float(n - 1));
        vec2 uv = (vec2(corner) + part * 512.0 + 16.0 + fract(q) * 480.0) / size;
        sum += textureGrad(atlas, uv, dx, dy);
    }
    return mix(sum.rgb / float(n), mean / 255.0, smoothstep(fine, fine * 4.5, each));
}

// How much of a pixel `wide` across a line covers, `off` away from its middle.
float line_cover(float off, float half_, float wide) {
    return clamp((min(off + 0.5 * wide, half_) - max(off - 0.5 * wide, -half_)) / wide, 0.0, 1.0);
}

// Noise that repeats when `at` goes up by 1.
vec3 stain(sampler2D atlas, ivec2 corner, vec2 at) {
    vec2 q = clamp(fract(at) * 512.0, 1.0, 511.0);
    return textureLod(atlas, (vec2(corner) + vec2(1536.0, 512.0) + q) / vec2(textureSize(atlas, 0)), 0.0).rgb;
}

// Four blended samples that together weigh the 16 nearest pixels, so the light has no visible steps.
vec3 smooth_light(sampler2D atlas, vec2 at) {
    vec2 size = vec2(textureSize(atlas, 0));
    vec2 i = floor(at - 0.5);
    vec2 f = at - 0.5 - i;
    vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
    vec2 w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
    vec2 w3 = f * f * f / 6.0;
    vec2 w2 = 1.0 - w0 - w1 - w3;
    vec2 a = w0 + w1;
    vec2 b = w2 + w3;
    vec2 p = (i + w1 / a - 0.5) / size;
    vec2 q = (i + 1.5 + w3 / b) / size;
    return textureLod(atlas, vec2(p.x, p.y), 0.0).rgb * a.x * a.y
         + textureLod(atlas, vec2(q.x, p.y), 0.0).rgb * b.x * a.y
         + textureLod(atlas, vec2(p.x, q.y), 0.0).rgb * a.x * b.y
         + textureLod(atlas, vec2(q.x, q.y), 0.0).rgb * b.x * b.y;
}

vec3 unpack_light(vec3 t, Now now) {
    float much = 14.0 * dot(vec2(t.r * t.r * t.r, t.b * t.b * t.b), now.on);
    // a little more between light and shade than there'd be
    much *= pow(clamp(much / 0.60, 0.48, 1.8), 0.42);
    // eyes, and cameras, get used to yellow light in part. Among white tiles there's less of it
    float blue = mix(0.92 - 0.56 * t.g, 0.96, 0.75 * now.area.z + 0.55 * now.area.w);
    return much * vec3(1.0, 0.965 - (0.92 - blue) * 0.26, blue);
}

// What's in a block of the sheet: the light tile of the wall to one side of it in red and green, and in blue its lamp, whether
// it's a wall, and what can be there.
ivec3 plan(sampler2D atlas, ivec2 corner, ivec2 cell, int side) {
    ivec2 c = (cell + SHEET * 4) % SHEET;
    return ivec3(texelFetch(atlas, corner + PLAN + ivec2(c.x * 4 + side, c.y), 0).rgb * 255.0 + 0.5);
}

bool is_wall(sampler2D atlas, ivec2 corner, ivec2 cell) {
    return (plan(atlas, corner, cell, 0).b & 16) != 0;
}

// The floor's light or the ceiling's, at a place on the sheet.
vec3 flat_light(sampler2D atlas, ivec2 corner, vec2 xz, bool ceiling, Now now) {
    vec2 on = mod(xz, vec2(SHEET));
    vec2 at = vec2(corner) + (ceiling ? CEILING_LIGHT + on * 4.0 : FLOOR_LIGHT + on * 8.0);
    return unpack_light(smooth_light(atlas, at), now);
}

// Where a wall's light is, by the number of its tile.
vec2 wall_tile(ivec2 corner, int number, float along, float down) {
    return vec2(corner) + vec2(float(number % 170) * 12.0, 1024.0 + float(number / 170) * 28.0) + 2.0 + vec2(along, down) * 8.0;
}

// The furniture's light. `much` is how much its corners get, from 0 to 1 where nothing is in the way, and `n` is where it faces.
vec3 furniture_light(sampler2D atlas, ivec2 corner, vec2 on, vec3 p, vec3 n, float much, Now now) {
    vec2 at = on + n.xz * 0.15;
    vec3 low = flat_light(atlas, corner, at, false, now);
    // more of it comes from where there are lamps
    float e = 0.5;
    vec2 lean = vec2(flat_light(atlas, corner, at + vec2(e, 0.0), false, now).r - flat_light(atlas, corner, at - vec2(e, 0.0), false, now).r,
                     flat_light(atlas, corner, at + vec2(0.0, e), false, now).r - flat_light(atlas, corner, at - vec2(0.0, e), false, now).r);
    float toward = clamp(dot(n.xz, lean) / max(low.r, 0.05) * 0.8, -0.35, 0.5);
    // and what's high up is nearer to them
    float high = clamp(p.y / TOP, 0.0, 1.0);
    return low * much * (1.0 + toward) * (1.0 + 0.30 * high * max(n.y + 0.4, 0.0));
}

// The same number for a lamp wherever it's seen from. Places are counted from every 240th block.
ivec2 lamp_of(ivec2 cell) {
    return (cell + 2400) % 240;
}

// How far a place is outside a rectangle, or 0 in it.
float beyond(vec2 at, vec2 low, vec2 high) {
    return length(max(max(low - at, at - high), 0.0));
}

// The part of its block that something with its back to a wall takes. A cooler is only half as wide.
void against_wall(int thing, out vec2 low, out vec2 high) {
    int kind = thing & 7;
    int more = thing >> 3 & 3;
    float deep = kind == 1 ? 0.69 : kind == 2 ? 0.80 : 0.50;
    float side = thing >= 64 ? 0.28 : 0.03;
    low = more == 0 ? vec2(side, 1.0 - deep) : more == 3 ? vec2(1.0 - deep, side) : more == 1 ? vec2(0.02, side) : vec2(side, 0.02);
    high = more == 1 ? vec2(deep, 1.0 - side) : more == 2 ? vec2(1.0 - side, deep) : more == 0 ? vec2(1.0 - side, 0.98) : vec2(0.98, 1.0 - side);
}

// How much shade is under and around what stands in a block, by its number in the plan. `at` is from the block's corner.
float shade_of(int thing, vec2 at) {
    int kind = thing & 7;
    int more = thing >> 3 & 3;
    float far;
    if ((thing & 32) != 0) {
        // a partition, which goes from the middle to some of the sides
        far = beyond(at, vec2(0.5), vec2(0.5));
        if ((thing & 1) != 0) far = min(far, beyond(at, vec2(0.5, 0.0), vec2(0.5)));
        if ((thing & 2) != 0) far = min(far, beyond(at, vec2(0.5), vec2(1.0, 0.5)));
        if ((thing & 4) != 0) far = min(far, beyond(at, vec2(0.5), vec2(0.5, 1.0)));
        if ((thing & 8) != 0) far = min(far, beyond(at, vec2(0.0, 0.5), vec2(0.5)));
        far = max(far - 0.05, 0.0);
    } else if (kind == 1 || kind == 2 || kind == 6 || thing >= 64) {
        vec2 low;
        vec2 high;
        against_wall(thing, low, high);
        far = beyond(at, low, high);
    } else if (kind == 3) {
        // a pot, a bin or a bucket
        far = max(length(at - 0.5) - 0.16, 0.0);
    } else if (kind == 4) {
        return 0.52 * exp(-beyond(at, vec2(0.02), vec2(0.98)) * 6.0);
    } else if (kind == 5) {
        // one box, or a stack of them
        far = more == 0 ? beyond(at, vec2(0.15, 0.21), vec2(0.85, 0.79)) : beyond(at, vec2(0.07), vec2(0.89));
    } else if (kind == 7) {
        // a chair, that has legs
        return 0.50 * smoothstep(0.55, 0.10, length(at - 0.5));
    } else {
        return 0.0;
    }
    return 0.50 * exp(-far * 6.0) + 0.30 * exp(-far * 28.0);
}
