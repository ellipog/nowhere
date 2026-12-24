// How far before the wall there one looks from. Whoever walks through is taken there from this side of the door, so with this little changes
// for them as they are.
const float DOOR_STEP = 0.74;

// What's to see through a door that's open: another place in the level, wherever that is.
//
// The doorway is shown as an item, and its color says where it leads, as plugin/doors.calx has it: how many pieces that is to the east and to
// the south of the door's own, 6 bits each with 32 for none, and then the block of wall in that piece one comes out of, 5 bits each, and 2
// for the way that faces.

// All it takes to know what's there, without what only the level itself needs. The lamps come with alive.glsl.
#include <backrooms:pieces.glsl>
#include <backrooms:light.glsl>
#include <backrooms:solids.glsl>
#include <backrooms:places.glsl>
#include <backrooms:programs.glsl>
#include <backrooms:moves.glsl>
#include <backrooms:signs.glsl>
#include <backrooms:rays.glsl>
#include <backrooms:stuff.glsl>
#include <backrooms:hotel.glsl>
#include <backrooms:cellar.glsl>
#include <backrooms:fine.glsl>

// The whole number below a part.
ivec2 part_of(ivec2 at, int by) {
    return (at + by * 200000) / by - 200000;
}

// `eye` is a place on the doorway from the camera, `n` the way it faces, and `offset` and `block` where the camera is. `grain` is how big a
// pixel is there.
vec3 through_door(sampler2D atlas, ivec2 corner, vec3 color, vec3 eye, vec3 n, vec3 offset, ivec3 block, float grain, vec2 dark, vec3 ahead, float time) {
    ivec3 c = ivec3(color * 255.0 + 0.5);
    int bits = c.r << 16 | c.g << 8 | c.b;
    ivec2 pieces = ivec2(bits >> 18 & 63, bits >> 12 & 63) - 32;
    ivec2 in_piece = ivec2(bits >> 7 & 31, bits >> 2 & 31);
    vec2 out_ = AHEAD[bits & 3];

    // the block of wall it's in, and the way one looks into it, with what's to the right of that
    vec2 facing = abs(n.x) > abs(n.z) ? vec2(sign(n.x), 0.0) : vec2(0.0, sign(n.z));
    vec2 at = eye.xz - offset.xz;
    ivec2 wall = ivec2(floor(at - facing * 0.5));
    vec2 in_ = -facing;
    vec2 right = vec2(-in_.y, in_.x);
    vec2 right_ = vec2(-out_.y, out_.x);

    // the same there
    ivec2 there = (part_of(wall + block.xz, SIDE) + pieces) * SIDE + in_piece;
    ivec2 base = part_of(there, 240) * 240;
    float along = dot(at - vec2(wall) - 0.5, right);
    vec3 p = vec3(vec2(there - base) + 0.5 + out_ * (0.5 + DOOR_STEP) + right_ * along, eye.y - offset.y + float(block.y - 64)).xzy;
    vec3 eye_ = vec3(right_ * dot(eye.xz, right) + out_ * dot(eye.xz, in_), eye.y).xzy;
    vec3 ahead_ = vec3(right_ * dot(ahead.xz, right) + out_ * dot(ahead.xz, in_), ahead.y).xzy;
    Now now = now_at(area_at(there + ivec2(out_), vec2(0.5)), dark, ahead_, time);
    vec3 way = normalize(eye_);
    vec3 faces;
    vec4 seen = found(atlas, corner, p, base, eye_, way, 0.0, now, faces);
    float far = length(eye_);
    vec3 light = seen.rgb;
    if (faces != vec3(0.0)) {
        vec3 hit = p + way * seen.a;
        float wide = grain * (1.0 + seen.a / max(far, 0.05));
        Look look = fine_look(atlas, corner, hit, faces, way, eye_.xz + way.xz * seen.a, wide, now);
        light *= next_to_plain(look, hit, faces, now);
        if (look.gloss > 0.02) {
            // what's in the water there, or in whatever else is wet or polished
            float straight = clamp(-dot(way, look.n), 0.0, 1.0);
            float much = look.gloss * (0.035 + 0.80 * pow(1.0 - straight, 5.0) / (1.0 + 6.0 * look.rough));
            vec3 r = reflect(way, look.n);
            r += faces * max(0.004 - dot(r, faces), 0.0) * 2.0;
            vec3 from = hit + faces * 0.012;
            vec3 its;
            vec4 back = traced(atlas, corner, from, base, eye_ + way * seen.a, r, look.rough, now, its);
            if (its != vec3(0.0)) {
                back.rgb *= fine_print(atlas, corner, from + r * back.a, its, r, wide + 0.004 * back.a, now);
            }
            light = mix(light, back.rgb, much);
        }
    }
    return min(expose(through_air(light, far + seen.a, 0.3 * now.on.x, now)), vec3(0.98));
}
