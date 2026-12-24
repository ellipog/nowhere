// The rooms as they are along a ray, worked out from the plan of the level alone, for what item.fsh draws. It comes after level.glsl.
//
// Two items need that. One fills the screen, right in front of where the walls are, for whoever's game doesn't have those yet, as they've
// just got there, or draws them with shaders of its own, as Sodium does. What stands in the rooms is before that, and stays.
//
// The other is the doorway of a door that's open, which shows another place in the level. It has a face on the wall's own and a box behind
// that, for whoever walks in. Its color says where it leads, as plugin/doors.calx has it: how many pieces that is to the east and to the
// south of the door's own, 6 bits each with 32 for none, then the block of wall in that piece one would come out of, 5 bits each, and 2 for
// the way one goes, which is the same on both sides. One comes out two blocks further on than that wall would be, so there's room for
// whoever is taken there from this side.

// Where a ray begins. `at` is that from the block `base` on the carpet, and `far` how far it is from the camera.
struct Start {
    vec3 at;
    ivec2 base;
    float far;
};

// At the camera, or as far from it as `eye`.
Start from_here(vec3 eye, vec3 offset, ivec3 block) {
    ivec2 base = part_of(block.xz, 240) * 240;
    return Start(eye + vec3(block.x - base.x, block.y - 64, block.z - base.y) - offset, base, 0.0);
}

// On the other side of a doorway, for a place on it.
Start from_there(vec3 color, vec3 origin, vec3 eye, vec3 offset, ivec3 block) {
    ivec3 c = ivec3(color * 255.0 + 0.5);
    int bits = c.r << 16 | c.g << 8 | c.b;
    ivec2 pieces = ivec2(bits >> 18 & 63, bits >> 12 & 63) - 32;
    ivec2 in_piece = ivec2(bits >> 7 & 31, bits >> 2 & 31);
    ivec2 in_ = ivec2(AHEAD[bits & 3]);
    // the block of wall it's in, and the one there
    ivec2 wall = ivec2(floor(eye.xz - offset.xz + vec2(in_) * 0.1));
    ivec2 there = (part_of(wall + block.xz, SIDE) + pieces) * SIDE + in_piece;
    ivec2 base = part_of(there, 240) * 240;
    // everything there is this much further on
    ivec2 step_ = there - wall + in_ * 2 - base;
    // the ray begins on the wall's face, or at the camera once that's further in
    float before = dot(vec2(wall) + 0.5 - vec2(in_) * 0.5 + offset.xz - origin.xz, vec2(in_));
    vec3 to = (eye - origin) * clamp(before / max(dot(eye.xz - origin.xz, vec2(in_)), 1e-4), 0.0, 1.0);
    vec3 from = origin + to;
    return Start(vec3(from.xz - offset.xz + vec2(step_), from.y - offset.y + float(block.y - 64)).xzy, base, length(to));
}

// The boards along the foot of the walls stand out a little, and up to this far.
const float BOARD_OUT = 0.0225;
const float BOARD_UP = 0.090625;

// Whether a ray that ends low meets one of those first. `t` is how far it goes, `n` which way what's there faces, and `q` where on the board's
// picture it is.
bool meets_board(sampler2D atlas, ivec2 corner, Start s, vec3 way, inout float t, inout vec3 n, out vec2 q) {
    q = vec2(0.0);
    if (way.y > -1e-4 || s.at.y < BOARD_UP || s.at.y + way.y * t > BOARD_UP) {
        return false;
    }
    float from = (BOARD_UP - s.at.y) / way.y;
    vec3 inv = 1.0 / mix(way, vec3(1e-5), lessThan(abs(way), vec3(1e-5)));
    ivec2 last = ivec2(1 << 20);
    bool met = false;
    t += 0.03;
    for (int k = 0; k < 4; k++) {
        ivec2 cell = ivec2(floor((s.at + way * mix(from, t - 0.032, float(k) / 3.0)).xz));
        if (cell == last) {
            continue;
        }
        last = cell;
        ivec2 to = to_sheet(s.base + cell) + s.base;
        if (is_wall(atlas, corner, cell + to)) {
            continue;
        }
        vec3 at = s.at - vec3(cell, 0.0).xzy;
        for (int d = 0; d < 4; d++) {
            vec2 dir = AHEAD[d];
            if (!is_wall(atlas, corner, cell + ivec2(dir) + to)) {
                continue;
            }
            vec2 low = vec2(-BOARD_OUT) + max(dir, 0.0);
            vec2 high = vec2(1.0 + BOARD_OUT) + min(dir, 0.0);
            vec3 a = vec3(low.x, 0.0, low.y);
            vec3 b = vec3(high.x, BOARD_UP, high.y);
            float there = to_box(at, inv, a, b);
            if (there < t) {
                t = there;
                n = side_of(at, inv, a, b);
                met = true;
                vec3 p = (at + way * there - a) / (b - a);
                // as a model's sides have their pictures
                q = n.y > 0.5 ? vec2(p.x, mix(0.025, 0.15, p.z)) : vec2(n.z < -0.5 ? 1.0 - p.x : n.z > 0.5 ? p.x : n.x < -0.5 ? p.z : 1.0 - p.z, 1.0 - p.y);
            }
        }
    }
    if (!met) {
        t -= 0.03;
    }
    return met;
}

// What's there, and how far off as `far`, which is under 0 if nothing is. `ray` goes there from `origin`, where it's seen from, `rx` and
// `ry` are how it changes a pixel over and a pixel up, and `door` is whether it's seen through one. What stands in the rooms comes from
// things.glsl.
vec3 along(sampler2D atlas, ivec2 corner, Start s, vec3 origin, vec3 ray, vec3 rx, vec3 ry, bool door, vec2 dark, vec3 ahead, float time, out float far) {
    far = -1.0;
    ivec2 cell = ivec2(floor(s.at.xz));
    if (s.at.y < 0.02 || s.at.y > TOP - 0.02 || is_wall(atlas, corner, cell + to_sheet(s.base + cell) + s.base)) {
        return vec3(0.0);
    }
    vec3 way = normalize(ray);
    vec3 n;
    Now now = now_at(area_at(s.base + cell, fract(s.at.xz)), dark, ahead, time);
    float t = found(atlas, corner, s.at, s.base, origin + way * s.far, way, 0.0, now, false, 90, n).a;
    vec3 p = s.at + way * t;
    if (abs(n.y) > 0.5 && p.y > 0.05 && p.y < HEAD - 0.05) {
        // it's further than that, in the air between
        vec3 haze = through_air(vec3(0.0), 200.0, 0.6 * now.on.x, now);
        if (!door) {
            far = -1.0;
        }
        return min(expose(haze), vec3(0.98));
    }
    vec2 size = vec2(textureSize(atlas, 0));
    // which of the materials it is, in the texture
    vec2 texel = n.y > 0.5 ? vec2(1280.0, 256.0) : n.y > -0.5 ? vec2(256.0, 256.0) : vec2(256.0, 768.0);
    // how many pixels there are to a block, across and down, for what has a picture of its own
    vec2 fine = vec2(0.0);
    vec2 board;
    if (meets_board(atlas, corner, s, way, t, n, board)) {
        texel = vec2(1280.0, 512.0) + board * vec2(256.0, 40.0);
        fine = vec2(245.0, 441.0);
        p = s.at + way * t;
    }
    cell = ivec2(floor(p.xz + n.xz * 0.012));
    int b = plan(atlas, corner, cell + to_sheet(s.base + cell) + s.base, 0).b;
    vec2 in_ = p.xz - vec2(cell);
    bool hole = (b & 128) != 0 && hole_at(s.base + cell);
    if (n.y < -0.5 && p.y > TOP - 0.1 && in_.x < 0.5 && ((b & 15) != 0 || hole)) {
        // A lamp sits in the ceiling, with a rim around it, and so does what one sees where a tile is gone
        const float RIM = 0.02125;
        vec2 high = vec2(0.5, 1.0) - RIM;
        texel = vec2(1335.0, 955.0);
        if (all(greaterThan(in_, vec2(RIM))) && all(lessThan(in_, high))) {
            float up = (hole ? 0.875 : 0.02625) / way.y;
            vec2 sides = (mix(vec2(RIM), high, step(0.0, way.xz)) - in_) / mix(way.xz, vec2(1e-5), lessThan(abs(way.xz), vec2(1e-5)));
            float more = min(up, min(sides.x, sides.y));
            t += more;
            p += way * more;
            in_ = p.xz - vec2(cell);
            if (more < up) {
                n = sides.x < sides.y ? vec3(-sign(way.x), 0.0, 0.0) : vec3(0.0, 0.0, -sign(way.z));
            }
            if (hole && p.y > TOP + 0.03) {
                texel = vec2(1446.0, 956.0);
            } else if (more >= up) {
                texel = vec2(1024.0, 512.0) + vec2(in_.x, 1.0 - in_.y) * 480.0;
                fine = vec2(480.0);
            }
        }
    }
    far = s.far + t;
    // how it changes from pixel to pixel, on the flat it's on
    float much = far / length(ray);
    float slant = dot(ray, n);
    vec3 px = (rx - ray * dot(rx, n) / slant) * much;
    vec3 py = (ry - ray * dot(ry, n) / slant) * much;
    vec2 tx = (abs(n.y) > 0.5 ? px.xz : vec2(px.x + px.z, px.y)) * fine / size;
    vec2 ty = (abs(n.y) > 0.5 ? py.xz : vec2(py.x + py.z, py.y)) * fine / size;
    now = now_at(area_at(s.base + cell, in_), dark, ahead, time);
    // the furniture around is known by the block a side is of, and so is where it's counted from
    ivec2 block = s.base + ivec2(floor(p.xz - n.xz * 0.5));
    ivec2 base = part_of(block, 240) * 240;
    p.xz += vec2(s.base - base);
    seen_from = origin;
    return draw_level(atlas, corner, (vec2(corner) + texel) / size, p, base, origin + way * far, 0.0, sets_around(block), px, py, tx, ty, now);
}

// A plain thing of the level's own that isn't a block, in the light a block would have there. `lit` is how much each corner of it gets.
vec3 as_a_block(sampler2D atlas, ivec2 corner, vec3 color, vec3 eye, vec3 facing, float lit, vec3 offset, ivec3 block, Now now) {
    Start s = from_here(eye, offset, block);
    vec3 p = s.at;
    // the light a little nearer to whoever looks, as there's none in a wall, and that's where a door's frame is
    vec2 on = p.xz - normalize(eye.xz + 1e-5) * 0.3;
    vec3 light = furniture_light(atlas, corner, on + vec2(to_sheet(s.base + ivec2(floor(on))) + s.base), p, facing, lit, now);
    light /= 1.0 + 0.42 * max(max(light.r, light.g) - 0.75, 0.0);
    return min(expose(through_air(color * (light + camera_lamp(eye, facing, now)), length(eye), light.r, now)), vec3(0.98));
}
