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

// The whole number below a part.
ivec2 part_of(ivec2 at, int by) {
    return (at + by * 200000) / by - 200000;
}

// At the camera, or as far from it as `eye`.
Start from_here(vec3 eye, vec3 offset, ivec3 block) {
    ivec2 base = part_of(block.xz, 240) * 240;
    return Start(eye + vec3(block.x - base.x, block.y - 64, block.z - base.y) - offset, base, 0.0);
}

// From a lift's car, which is that far over the one it goes to, to where that is, as plugin/cover.calx has it: 7 bits each for how many
// pieces that is, with 64 for none, and then 5 for the rest of the blocks.
ivec3 shift_of(vec3 color) {
    ivec3 c = ivec3(color * 255.0 + 0.5);
    int bits = c.r << 16 | c.g << 8 | c.b;
    ivec2 by = (ivec2(bits >> 17 & 127, bits >> 10 & 127) - 64) * SIDE + ivec2(bits >> 5 & 31, bits & 31);
    return ivec3(by.x, -int(CAR_UP), by.y);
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

// What's there, and how far off as `far`, which is under 0 if nothing is. `ray` goes there from `origin`, where it's seen from, `rx` and
// `ry` are how it changes a pixel over and a pixel up, and `things` is whether to draw what stands in the rooms as well, as plain boxes.
vec3 along(sampler2D atlas, ivec2 corner, Start s, vec3 origin, vec3 ray, vec3 rx, vec3 ry, bool things, vec2 dark, vec3 ahead, float time, out float far) {
    far = -1.0;
    ivec2 cell = ivec2(floor(s.at.xz));
    if (s.at.y < 0.02 || s.at.y > TOP - 0.02 || is_wall(atlas, corner, cell + to_sheet(s.base + cell) + s.base)) {
        return vec3(0.0);
    }
    vec3 way = normalize(ray);
    vec3 n;
    Now now = now_at(area_at(s.base + cell, fract(s.at.xz)), dark, ahead, time);
    vec4 seen = found(atlas, corner, s.at, s.base, origin + way * s.far, way, 0.0, now, things, 90, n);
    far = s.far + seen.a;
    if (n == vec3(0.0)) {
        return min(expose(through_air(seen.rgb, far, 0.3 * now.on.x, now)), vec3(0.98));
    }
    vec3 p = s.at + way * seen.a;
    if (abs(n.y) > 0.5 && p.y > 0.05 && p.y < HEAD - 0.05) {
        // it's further than that, in the air between
        vec3 haze = through_air(vec3(0.0), 200.0, 0.6 * now.on.x, now);
        if (!things) {
            far = -1.0;
        }
        return min(expose(haze), vec3(0.98));
    }
    // how it changes from pixel to pixel, on the flat it's on
    float much = far / length(ray);
    float slant = dot(ray, n);
    vec3 px = (rx - ray * dot(rx, n) / slant) * much;
    vec3 py = (ry - ray * dot(ry, n) / slant) * much;
    vec2 on = p.xz + n.xz * 0.012;
    cell = ivec2(floor(on));
    int b = plan(atlas, corner, cell + to_sheet(s.base + cell) + s.base, 0).b;
    // which of the materials it is, or the picture of the lamp that's there
    vec2 texel = n.y > 0.5 ? vec2(1280.0, 256.0) : n.y > -0.5 ? vec2(256.0, 256.0) : vec2(256.0, 768.0);
    vec2 in_ = on - vec2(cell);
    vec2 tx = vec2(0.0);
    vec2 ty = vec2(0.0);
    vec2 size = vec2(textureSize(atlas, 0));
    if (n.y < -0.5 && p.y > TOP - 0.1) {
        if (!things && (b & 128) != 0 && hole_at(s.base + cell)) {
            far = -1.0;
            return vec3(0.0);
        }
        if ((b & 15) != 0 && in_.x < 0.5) {
            texel = vec2(1024.0, 512.0) + in_ * 480.0;
            tx = px.xz * 480.0 / size;
            ty = py.xz * 480.0 / size;
        }
    }
    now = now_at(area_at(s.base + cell, in_), dark, ahead, time);
    return draw_level(atlas, corner, (vec2(corner) + texel) / size, p, s.base, origin + way * far, 0.0, sets_around(s.base + cell), px, py, tx, ty, now);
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
