// The big picture of the Backrooms in the atlas, and the light in it.
//
// It's one texture of 3072 by 3840. The first eight squares of 512 are:
//
//   wallpaper      its bumps      carpet        its bumps
//   ceiling tiles  their bumps    small parts   noise
//
// Under them is the walls' light, and to the right the floor's, the ceiling's and the plan, for all the pieces the level is
// made of. The photographs on the furniture are under those. How lit each corner of the furniture is comes with its model.

const vec2 WHOLE = vec2(3072.0, 3840.0);
const vec2 FLOOR_LIGHT = vec2(2064.0, 16.0);
const vec2 CEILING_LIGHT = vec2(2064.0, 1776.0);
const ivec2 PLAN = ivec2(2480, 1776);
// How high the ceiling is, and the top of a doorway.
const float TOP = 3.0;
const float HEAD = 2.0;

#if defined(ROOMS_ONLY) || defined(THINGS)
// The game has the texture smooth for blocks, but for items it takes the nearest pixel, and never from the smaller copies of it for what's
// far off. So here that's done by hand. This is how many of those there are, which is one of the player's settings.
int copies = 0;

// It shows in a patch of the texture that's all one colour, and at least three times as wide as a pixel of the smallest copy.
void count_copies(sampler2D atlas, ivec2 corner) {
    ivec2 at = corner + ivec2(DOORWAY.xy + DOORWAY.zw * 0.5);
    vec3 whole = texelFetch(atlas, at, 0).rgb;
    copies = 4;
    while (copies > 0 && any(greaterThan(abs(texelFetch(atlas, at >> copies, copies).rgb - whole), vec3(2.5 / 255.0)))) {
        copies--;
    }
}

vec4 between(sampler2D atlas, vec2 uv, int level) {
    vec2 at = uv * vec2(textureSize(atlas, level)) - 0.5;
    ivec2 i = ivec2(floor(at));
    vec2 f = at - vec2(i);
    return mix(mix(texelFetch(atlas, i, level), texelFetch(atlas, i + ivec2(1, 0), level), f.x), mix(texelFetch(atlas, i + ivec2(0, 1), level), texelFetch(atlas, i + ivec2(1, 1), level), f.x), f.y);
}

vec4 leveled(sampler2D atlas, vec2 uv) {
    return between(atlas, uv, 0);
}

vec4 graded(sampler2D atlas, vec2 uv, vec2 dx, vec2 dy) {
    vec2 size = vec2(textureSize(atlas, 0));
    dx *= size;
    dy *= size;
    float small = clamp(0.5 * log2(max(max(dot(dx, dx), dot(dy, dy)), 1e-9)), 0.0, float(copies));
    int level = int(small);
    vec4 c = between(atlas, uv, level);
    return small > float(level) ? mix(c, between(atlas, uv, level + 1), small - float(level)) : c;
}
#else
vec4 leveled(sampler2D atlas, vec2 uv) {
    return textureLod(atlas, uv, 0.0);
}

vec4 graded(sampler2D atlas, vec2 uv, vec2 dx, vec2 dy) {
    return textureGrad(atlas, uv, dx, dy);
}
#endif

// The corner of our texture in the atlas, in pixels. The biggest sprite comes first, after an edge whose width depends on
// the player's mipmap and anisotropy settings.
bool find_level(sampler2D atlas, vec2 uv, out ivec2 corner) {
    for (int i = 0; i < 9; i++) {
        int p = 1 << (i + 4) % 9;
        ivec3 a = ivec3(texelFetch(atlas, ivec2(p, p), 0).rgb * 255.0 + 0.5);
        ivec3 b = ivec3(texelFetch(atlas, ivec2(p + 1, p), 0).rgb * 255.0 + 0.5);
        if (a == ivec3(11, 87, 199) && b == ivec3(203, 5, 61)) {
            corner = ivec2(p);
#if defined(ROOMS_ONLY) || defined(THINGS)
            count_copies(atlas, corner);
#endif
            vec2 at = uv * vec2(textureSize(atlas, 0)) - vec2(corner);
            return all(greaterThan(at, vec2(-0.5))) && all(lessThan(at, WHOLE + 0.5));
        }
    }
    corner = ivec2(0);
    return false;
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
        sum += graded(atlas, uv, dx, dy);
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
    return leveled(atlas, (vec2(corner) + vec2(1536.0, 512.0) + q) / vec2(textureSize(atlas, 0))).rgb;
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
    return leveled(atlas, vec2(p.x, p.y)).rgb * a.x * a.y
         + leveled(atlas, vec2(q.x, p.y)).rgb * b.x * a.y
         + leveled(atlas, vec2(p.x, q.y)).rgb * a.x * b.y
         + leveled(atlas, vec2(q.x, q.y)).rgb * b.x * b.y;
}

vec3 unpack_light(vec3 t, Now now) {
    float much = 14.0 * dot(vec2(t.r * t.r * t.r, t.b * t.b * t.b), now.on);
    // a little more between light and shade than there'd be
    much *= pow(clamp(much / 0.60, 0.48, 1.8), 0.42);
    // eyes, and cameras, get used to yellow light in part. Among white tiles there's less of it
    float blue = mix(0.92 - 0.56 * t.g, 0.96, (now.area.w > 0.0 ? 0.55 : 0.75) * now.other);
    return much * vec3(1.0, 0.965 - (0.92 - blue) * 0.26, blue) * now.tint;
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
