// The furniture as boxes, and the shade it makes. tools/solids.calx works out the boxes, up to 15 for what stands in a block.

// The boxes, and the lamps that light each block.
const ivec2 BOXES_AT = ivec2(0, 3800);
const ivec2 LAMPS_AT = ivec2(2864, 1776);

// What stands in each block with a set of furniture, and which of the blocks around each have anything near enough. The last sets
// are somewhere else, where there was room.
ivec2 things_at(int set) {
    return set < 7 ? ivec2(set * 96, 3584) : ivec2(2560 + (set - 7) * 96, 3112);
}

ivec2 around_at(int set) {
    return set < 8 ? ivec2(2856, set * 216) : ivec2(2752, 3112);
}

// How far shade goes, in blocks, from what's tall.
const float REACH = 1.6;
// How bright a lamp is, next to the light in the texture, and how big: half its width and half its length.
const float LAMP_POWER = 4.79;
const vec2 LAMP_SIZE = vec2(0.21, 0.46);

ivec3 whole_texel(sampler2D atlas, ivec2 at) {
    return ivec3(texelFetch(atlas, at, 0).rgb * 255.0 + 0.5);
}

// What stands in a block of the sheet that is at `world` in the level: its first box, how many it has, and how high they go,
// in steps of 0.6 blocks after the first. That has 4 more if it draws its own shade, as furniture that can turn does, see casts.glsl. How many of its boxes
// are there whether it has turned or not is 8 times in it. Those are the first of them.
ivec3 thing_at(sampler2D atlas, ivec2 corner, ivec2 cell, int set, ivec2 world) {
    ivec2 c = (cell + SHEET * 4) % SHEET;
    ivec3 t = whole_texel(atlas, corner + things_at(set) + c);
    int count = t.b & 15;
    int when = t.b >> 4 & 3;
    if (when == 1 && !chair_at(world) || when == 2 && !hole_at(world)) {
        count = 0;
    }
    return ivec3(t.r + (t.g & 15) * 256, count, t.b >> 6 | (when & 1) << 2 | (t.g >> 4) << 3);
}

// The same with only what's there for sure.
ivec3 surely_at(sampler2D atlas, ivec2 corner, ivec2 cell, int set, ivec2 world) {
    ivec3 thing = thing_at(atlas, corner, cell, set, world);
#if !defined(ROOMS_ONLY) && !defined(THINGS)
    // rooms that are drawn without their blocks have to go by how they were made
    if ((thing.z & 4) != 0) {
        thing.y = min(thing.y, thing.z >> 3);
    }
#endif
    return thing;
}

// Where a number of the boxes is. There are 1024 in a row, and each box has three.
ivec2 number_at(int n) {
    return BOXES_AT + ivec2(n & 1023, n >> 10);
}

// A box, from the corner of its block.
void box_of(sampler2D atlas, ivec2 corner, int n, out vec3 low, out vec3 high) {
    const vec3 PART = vec3(255.0 / 127.5, 255.0 / 85.0, 255.0 / 127.5);
    const vec3 LESS = vec3(0.5, 0.0, 0.5);
    low = texelFetch(atlas, corner + number_at(n * 3), 0).rgb * PART - LESS;
    high = texelFetch(atlas, corner + number_at(n * 3 + 1), 0).rgb * PART - LESS;
}

// The four lamps that give a block the most: how far east, south and up of a place each is, and how bright it is, with 0 for none.
struct Lamps {
    vec4 east;
    vec4 south;
    float up;
    vec4 power;
};

Lamps lamps_by(sampler2D atlas, ivec2 corner, vec3 p, ivec2 base, ivec2 cell, Now now) {
    ivec2 on_sheet = (cell + to_sheet(base + cell) + base + SHEET * 4) % SHEET;
    ivec3 more = whole_texel(atlas, corner + LAMPS_AT + ivec2(on_sheet.x * 2 + 1, on_sheet.y));
    ivec4 four = ivec4(whole_texel(atlas, corner + LAMPS_AT + ivec2(on_sheet.x * 2, on_sheet.y)), more.r);
    Lamps all;
    all.east = vec4((four >> 4) - 8 + cell.x) + 0.25 - p.x;
    all.south = vec4((four & 15) - 8 + cell.y) + 0.5 - p.z;
    all.east += mix(vec4(0.0), vec4(0.002), lessThan(abs(all.east), vec4(0.001)));
    all.south += mix(vec4(0.0), vec4(0.002), lessThan(abs(all.south), vec4(0.001)));
    all.up = TOP + 0.02 - p.y;
    all.power = LAMP_POWER * mix(vec4(now.on.x), vec4(now.on.y), notEqual(more.g & ivec4(1, 2, 4, 8), ivec4(0))) * vec4(greaterThan(four, ivec4(0)));
    return all;
}

vec3 color_of(sampler2D atlas, ivec2 corner, int n) {
    return to_linear(texelFetch(atlas, corner + number_at(n * 3 + 2), 0).rgb);
}

// How much of four lamps a box hides, from 0 to 1. The box is as seen from the place that's lit, and so are the lamps: how far
// east and south each is, and how far up they all are.
vec4 hides(vec3 low, vec3 high, vec4 east, vec4 south, float up) {
    // where on the way to each lamp the box is the most in it
    vec4 ax = low.x / east;
    vec4 bx = high.x / east;
    vec4 az = low.z / south;
    vec4 bz = high.z / south;
    vec4 t = clamp(0.5 * (max(min(ax, bx), min(az, bz)) + min(max(ax, bx), max(az, bz))), max(low.y, 0.0) / up, min(high.y / up, 1.0));
    vec4 x = east * t;
    vec4 z = south * t;
    vec4 wide = LAMP_SIZE.x * t + 0.012;
    vec4 deep = LAMP_SIZE.y * t + 0.012;
    return clamp((min(x + wide, high.x) - max(x - wide, low.x)) / (2.0 * wide), 0.0, 1.0) * clamp((min(z + deep, high.z) - max(z - deep, low.z)) / (2.0 * deep), 0.0, 1.0);
}

// How much of all that's in front of a place a box hides. Everything is turned so `y` goes away from the surface.
float covers(vec3 low, vec3 high) {
    vec2 wide = max(vec2(low.y, high.y), 0.03) * 1.15;
    vec2 x = clamp((min(wide, high.x) - max(-wide, low.x)) / (2.0 * wide), 0.0, 1.0);
    vec2 z = clamp((min(wide, high.z) - max(-wide, low.z)) / (2.0 * wide), 0.0, 1.0);
    return max(x.x * z.x, x.y * z.y);
}

// How much of a light a box hides, from 0 to 1. `g` is the light and `wide` half its width and height, and all of it is as seen
// from the place that's lit.
float in_front(vec3 low, vec3 high, vec3 g, vec2 wide) {
    float far = length(g.xz);
    vec2 way = g.xz / far;
    vec2 middle = 0.5 * (low.xz + high.xz);
    vec2 half_ = 0.5 * (high.xz - low.xz);
    float along = dot(middle, way);
    float deep = dot(half_, abs(way));
    float first = max((along - deep) / far, 0.0);
    float last = min((along + deep) / far, 1.0);
    if (first >= last) {
        return 0.0;
    }
    // where on the way there it's the most in it
    float t = abs(g.y) > 0.01 ? clamp(0.5 * (low.y + high.y) / g.y, first, last) : 0.5 * (first + last);
    float aside = dot(middle, vec2(-way.y, way.x));
    float side = dot(half_, abs(way.yx));
    vec2 soft = wide * t + 0.012;
    float x = clamp((min(soft.x, aside + side) - max(-soft.x, aside - side)) / (2.0 * soft.x), 0.0, 1.0);
    float y = clamp((min(g.y * t + soft.y, high.y) - max(g.y * t - soft.y, low.y)) / (2.0 * soft.y), 0.0, 1.0);
    return x * y;
}

// A light that's near, as glow.glsl finds it: what it gives, where it is from the place that's lit, half its width and height, the
// block it's in, and how high up what's in there can be in its way.
struct Beam {
    vec3 light;
    vec3 g;
    vec2 wide;
    ivec2 cell;
    float under;
};

// How much is left of the light at a place, `lit`, with this much of each lamp and of all the rest still there.
float light_left(vec4 gives, vec4 stays, float open, float lit) {
    float sum = dot(gives, vec4(1.0));
    // the light has been through a curve that makes more of its shade
    float before = pow(max(lit, 0.001) * 0.807, 0.704);
    float straight = min(sum, 0.80 * before);
    float after = (sum > 0.0 ? straight * dot(gives, stays) / sum : 0.0) + (before - straight) * mix(1.0, open, 0.9);
    return mix(0.08, 1.0, pow(clamp(after / before, 0.0, 1.0), 2.3));
}

// How much of its light a place keeps, with the furniture around it. `p` is from `base`, `n` is the way its surface faces, and
// `lit` is how bright it is with nothing there. What it's part of itself doesn't count for furniture: that's what `own` is for.
// The second number is for the light of `beam`.
vec2 shaded(sampler2D atlas, ivec2 corner, vec3 p, vec3 n, ivec2 base, ivec2 cell, int sets, float lit, bool own, Beam beam, Lamps all, Now now) {
    ivec2 to = to_sheet(base + cell) + base;
    int set = set_of(sets, base + cell);
    ivec2 on_sheet = (cell + to + SHEET * 4) % SHEET;
    ivec3 bits = whole_texel(atlas, corner + around_at(set) + on_sheet);
    int around = bits.r | bits.g << 8 | bits.b << 16;
    ivec3 here = surely_at(atlas, corner, cell + to, set, base + cell);
    if (around == 0 && here.y == 0) {
        return vec2(1.0);
    }
    vec4 east = all.east;
    vec4 south = all.south;
    float up = all.up;
    vec4 far = east * east + south * south + up * up;
    vec4 gives = max(east * n.x + south * n.z + up * n.y, 0.0) * up / (far * far + 0.05) * all.power;
    vec4 stays = vec4(1.0);
    float open = 1.0;
    float past = 1.0;
    bool shines = beam.light != vec3(0.0);
    ivec2 piece = (base + cell + SIDE * 2000000) / SIDE;
    // a column or a row of blocks two away is too far for most of this one
    vec2 inside = p.xz - vec2(cell);
    around &= (inside.x > REACH - 1.0 ? ~0x84421 : ~0) & (inside.x < 2.0 - REACH ? ~0x842210 : ~0) & (inside.y > REACH - 1.0 ? ~0x1F : ~0) & (inside.y < 2.0 - REACH ? ~0xF80000 : ~0);
    // One box at a time, with the next thing found when the last one's boxes are done: a graphics card works on many places
    // together, and loops in loops leave most of them waiting
    ivec3 thing = here;
    ivec2 there = cell;
    for (;;) {
        if (thing.y == 0) {
            if (around == 0) {
                break;
            }
            // the number of the lowest bit, from how a float has it
            int k = (floatBitsToInt(float(around & -around)) >> 23) - 127;
            around &= around - 1;
            k += k < 12 ? 0 : 1;
            there = cell + ivec2(k % 5, k / 5) - 2;
            if ((base + there + SIDE * 2000000) / SIDE == piece) {
                thing = surely_at(atlas, corner, there + to, set, base + there);
            } else {
                thing = surely_at(atlas, corner, base + there + to_sheet(base + there), set_of(sets, base + there), base + there);
            }
            if (n.y > 0.5 && p.y > 0.62 + 0.6 * float(thing.z & 3) && (thing.z & 3) < 3) {
                thing.y = 0;
            }
        }
#if defined(ROOMS_ONLY) || defined(THINGS)
        const bool apart = false;
#else
        // it draws its shade of the lamps on what's flat itself
        bool apart = !own && (thing.z & 4) != 0;
#endif
        if (thing.y > 0) {
            vec3 low;
            vec3 high;
            box_of(atlas, corner, thing.x, low, high);
            thing.x++;
            thing.y--;
            vec3 from = vec3(float(there.x) - p.x, -p.y, float(there.y) - p.z);
            low += from;
            high += from;
            vec3 out_ = max(max(low, -high), 0.0);
            float near = max(out_.x, out_.z);
            float reach = min(REACH, 0.35 + (high.y + p.y) * 0.6);
            if (near > reach || own && dot(out_, out_) < 0.0004) {
                continue;
            }
            // turned so that up is away from the surface
            vec3 l = abs(n.y) > 0.5 ? low : abs(n.x) > 0.5 ? low.yxz : low.xzy;
            vec3 h = abs(n.y) > 0.5 ? high : abs(n.x) > 0.5 ? high.yxz : high.xzy;
            if (n.x + n.y + n.z < 0.0) {
                l.y = -h.y;
                h.y = -(abs(n.y) > 0.5 ? low.y : abs(n.x) > 0.5 ? low.x : low.z);
            }
            // what lies flat isn't as whole as its box
            float counts = smoothstep(reach, reach * 0.6, near) * mix(0.35, 1.0, smoothstep(0.08, 0.22, h.y));
            if (high.y > 0.0 && !apart) {
                stays *= 1.0 - counts * hides(low, high, east, south, up);
            }
            if (shines && (there != beam.cell || high.y + p.y < beam.under)) {
                past *= 1.0 - counts * in_front(low, high, beam.g, beam.wide);
            }
            if (h.y > 0.0 && !apart) {
                open *= 1.0 - 0.92 * counts * covers(l, h);
            }
        }
    }
    return vec2(light_left(gives, stays, open, lit), past);
}
