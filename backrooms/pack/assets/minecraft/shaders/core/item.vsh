#version 330
#extension GL_ARB_separate_shader_objects : require

// Places the corners of items, in the hand, on the floor and on the screen. Like entity.vsh.

#include <minecraft:globals.glsl>
#include <minecraft:dynamictransforms.glsl>
#include <minecraft:projection.glsl>
#include <minecraft:light.glsl>
#include <minecraft:sample_lightmap.glsl>
#include <backrooms:there.glsl>
#include <backrooms:pieces.glsl>
#include <backrooms:lamps.glsl>
#include <backrooms:glass.glsl>
#include <backrooms:water.glsl>
#if defined(GLINT) && !defined(GLINT_SPECIAL) && !defined(OIT_ALPHA_ONLY)
// Furniture that's shown as items goes with what shines, so there's a program for just that
#define THINGS
#include <backrooms:moves.glsl>
#endif
#define CORNERS_ONLY
#include <backrooms:sheet.glsl>
#ifdef THINGS
#include <backrooms:matter.glsl>
#endif

layout(location = 0) in vec3 Position;
layout(location = 1) in vec4 Color;
layout(location = 2) in vec2 UV0;
layout(location = 3) in ivec2 UV1;
layout(location = 4) in ivec2 UV2;
#ifdef GLINT_SPECIAL
layout(location = 5) in vec2 UV3;
#endif
layout(location = 6) in vec3 Normal;

uniform sampler2D Sampler0;
#ifndef OIT_ALPHA_ONLY
uniform sampler2D Sampler1;
uniform sampler2D Sampler2;
#endif

layout(location = 0) out vec4 color;
layout(location = 1) out vec4 over;
layout(location = 2) out vec2 uv;
layout(location = 3) out vec2 glint_uv;
layout(location = 4) out vec3 eye;
layout(location = 5) out vec3 normal;
layout(location = 6) out vec2 area;
// How bright the lamps are, the light there, and what it is: something in the level, 1 for what's on the screen, 2 for a sheet that someone
// reads, 3 for a thing that's of the level itself, 4 for the rooms, and 5 for those one sees out of a lift's car, with what that does in its
// light. 6 is for what's in the floor, and 6.5 if it's see-through. 6.25 is for the shade
// of one of the Stitcher's bones, with its middle and how thick it is in `deep` and half of it in `wide`.
// 7 is for what's in a mirror, which has what in_mirror needs in `wide`. 10
// is for all that's outside of the level, with the game's own light in `wide`
layout(location = 7) flat out vec4 lit;
layout(location = 8) out float plain;
// What makes a depth of a place, for the rooms
layout(location = 9) flat out vec4 deep;
layout(location = 10) flat out vec4 wide;
// Where what one sees is seen from, which sways as one walks. Places are counted from where it would be without that.
layout(location = 11) flat out vec3 origin;
#ifdef THINGS
// For furniture: where it is in the level, from the block in the last on the carpet, with which furniture stands around it, and what it's
// seen through. That's the door's corner from the camera and the way one goes through, and 4 more for a lift, with what its car does.
layout(location = 12) out vec3 there;
layout(location = 13) flat out ivec3 base;
layout(location = 14) flat out vec3 door;
layout(location = 15) flat out ivec2 door_is;
#endif

bool is_color(float r) {
    return all(lessThan(abs(Color.rgb * 255.0 - vec3(r, r + 1.0, r + 2.0)), vec3(0.4)));
}

#ifdef THINGS
// A corner of some of the level's furniture, `at` that from the camera. plugin/things.calx puts it there, 1024 blocks higher if it's seen
// through a door, and 2048 if it's just there. The rest is in its color and its light, which has the highest 8 bits: the block of the door
// or of itself, 6 bits each for the last of its two numbers. If it's seen through a door 3 more say what that is and which way it goes, and
// then how far it is from where it's seen to where it is. For a lift that's always the same, and there's what the car does instead.
void thing_at_last(vec3 at, bool through) {
    ivec3 c = ivec3(Color.rgb * 255.0 + 0.5);
    uint bits = uint(c.r << 16 | c.g << 8 | c.b) | uint(UV2.x >> 4) << 24 | uint(UV2.y >> 4) << 28;
    ivec2 last = ivec2(bits & 63u, bits >> 6 & 63u);
    ivec2 block = ((last - CameraBlockPos.xz + 32) & 63) - 32;
    ivec3 by = ivec3(0);
    if (through) {
        door_is = ivec2(bits >> 12 & 7u, bits >> 15);
        by = door_is.x > 3 ? ivec3(0, -int(CAR_UP), 0) : ivec3(door_is.y / 293 - 146, 0, door_is.y % 293 - 146);
        door = vec3(block.x, 64 - by.y - CameraBlockPos.y, block.y) + CameraOffset;
    }
    ivec3 from = CameraBlockPos + by;
    base.xy = part_of(from.xz, 240) * 240;
    vec3 out_ = vec3(from.x - base.x, from.y - 64, from.z - base.y) - CameraOffset;
    there = at + out_;
    ivec2 cell = through ? base.xy + ivec2(floor(there.xz)) : CameraBlockPos.xz + block;

    vec2 off = fract(UV0 * vec2(textureSize(Sampler0, 0)));
    plain = hidden_light(off);
    if (is_mirrored(off)) {
        // only the level's own blocks have that in the floor
        there.y = -900.0;
        at = there - out_;
    } else if (is_moving(off)) {
        // the same as in terrain.vsh, but for what only can be known from all of a side
        plain = pow((off.y - 0.25) * 2.0, 2.0);
        float time = GameTime * 1200.0;
        vec3 middle = vec3(vec2(cell - base.xy) + 0.5, floor(there.y) + 0.5).xzy;
        if (abs(off.x - SWAYS) < 0.02) {
            float hangs = max(3.0 - there.y, 0.0);
            float one = float(pick(cell, 83u) & 255u) * 0.0245;
            there.xz += hangs * (0.6 + 0.4 * hangs) * (0.026 * sin(time * 1.31 + one) * vec2(sin(one * 3.0), cos(one * 3.0)) + 0.012 * sin(time * vec2(2.17, 1.93) + one * 5.0));
        } else if (abs(off.x - SPINS) < 0.02 || abs(off.x - TURNS) < 0.02 && !through) {
            vec3 n = abs(Normal);
            vec3 axis = n.x > n.y && n.x > n.z ? vec3(1.0, 0.0, 0.0) : n.y > n.z ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0);
            there = middle + around(there - middle, axis, fan_at(cell, time, off.x < 0.12));
        } else if (abs(off.x - BACKS) < 0.02) {
            // what's behind a lift's mirror, which level.glsl does without here
            there.y = -900.0;
        }
        at = there - out_;
    }
    eye = at;
    if (!through) {
        // how much it lights up, which part of it does, and its middle
        door_is = ivec2(bits >> 12 & 7u, bits >> 15 & 7u);
        door = vec3(vec2(cell - base.xy) + 0.5, 0.0).xzy;
    }
    base.z = sets_around(cell);
    area = area_at(cell, there.xz - vec2(cell - base.xy));
    lit.w = through ? 8.0 : 9.0;
}
#endif

// Whether there's wall in a block, by the plan.
bool walled(ivec2 sheet, ivec2 cell) {
    ivec2 at = (cell + to_sheet(cell) + SHEET * 4) % SHEET;
    return (int(texelFetch(Sampler0, sheet + PLAN + ivec2(at.x * 4, at.y), 0).b * 255.0 + 0.5) & 16) != 0;
}

void main() {
    gl_Position = ProjMat * ModelViewMat * vec4(Position, 1.0);
    bool inside = in_there(CameraBlockPos);
    if (inside && at_a_screen(float(CameraBlockPos.y) - CameraOffset.y) && dot(Position, Position) < 2.0) {
        // out of sight
        gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
    }
    bool sign_ = inside && is_color(1.0);
    // somebody is on their way in or out. See cue.fsh
    bool cue = all(lessThan(abs(Color.rg * 255.0 - vec2(151.0, 67.0)), vec2(0.4)));
    // for whoever is in a lift it says which way that faces: from north around by the east, 1 to 4
    int faces = is_color(20.0) ? 1 : is_color(23.0) ? 2 : is_color(26.0) ? 3 : is_color(29.0) ? 4 : 0;
    bool rooms = is_color(7.0) || faces > 0;
    bool thing = is_color(253.0);
    // nothing else in there has this much of the sky's light, except for furniture, which is far up
    bool stitcher = inside && UV2.y >> 4 == 14 && Position.y < 512.0;
    if (sign_ || cue) {
        // someone holds a sheet of paper, which the camcorder has to know: a few pixels in a corner, right before the camera
        vec4 close = ProjMat * vec4(0.0, 0.0, -0.06, 1.0);
        int c = gl_VertexIndex & 3;
        gl_Position = vec4((c == 1 || c == 2) ? -0.99 : -1.0, c > 1 ? -0.99 : -1.0, close.z / close.w, 1.0);
    }
    color = Color;
    eye = Position;
    normal = Normal;
    uv = UV0;
#ifdef GLINT_SPECIAL
    glint_uv = (TextureMat * vec4(UV3, 0.0, 1.0)).xy;
#else
    glint_uv = (TextureMat * vec4(UV0, 0.0, 1.0)).xy;
#endif

    over = vec4(0.0, 0.0, 0.0, 1.0);
    lit = vec4(0.0, 0.0, clamp(float(UV2.x) / 240.0, 0.0, 1.0), UV2.y > 8 ? 1.0 : 0.0);
#ifndef OIT_ALPHA_ONLY
    over = texelFetch(Sampler1, UV1, 0);
    lit.xy = texelFetch(Sampler2, ivec2(0, 8), 0).rg;
#endif
    plain = minecraft_mix_light(Light0_Direction, Light1_Direction, Normal, vec4(1.0)).r;
    deep = vec4(0.0);
    wide = vec4(0.0);
#ifdef THINGS
    there = vec3(0.0);
    base = ivec3(0);
    door = vec3(0.0);
    door_is = ivec2(0);
#endif
    if (!inside) {
#ifndef OIT_ALPHA_ONLY
        wide = sample_lightmap(Sampler2, UV2);
#endif
        lit = vec4(0.0, 0.0, 0.0, cue ? 11.0 : 10.0);
        area = vec2(0.0);
        origin = vec3(0.0);
        return;
    }
    lit.w = sign_ ? 2.0 : lit.w;
    if (cue) {
        lit.w = 11.0;
        area = vec2(0.0);
        origin = vec3(0.0);
        return;
    }
    vec2 place = Position.xz - CameraOffset.xz;
    area = area_at(CameraBlockPos.xz + ivec2(floor(place)), fract(place));
    mat4 all_ = ProjMat * ModelViewMat;
    if (lit.w == 0.0 && lit.z > 0.99 && by_a_car(Position.y - CameraOffset.y + float(CameraBlockPos.y))) {
        // what someone in a lift's mirror holds, as entity.vsh has them
        eye.y += RAISED;
        gl_Position = all_ * vec4(eye, 1.0);
        vec4 nearer = all_ * vec4(eye * (1.0 - min(1.2 / max(length(eye), 0.01), 0.3)), 1.0);
        gl_Position.z = nearer.z / nearer.w * gl_Position.w;
        lit.z = 0.72;
    }
    mat4 back = inverse(all_);
    vec4 center = back * vec4(0.0, 0.0, 1.0, 0.0);
    origin = abs(center.w) > 1e-9 ? center.xyz / center.w : vec3(0.0);
    if (stitcher) {
        // The Stitcher. Each of its models is there three times: as it is, for the floor and for a mirror
        ivec3 c = ivec3(Color.rgb * 255.0 + 0.5);
        color = vec4(1.0);
        lit.w = 0.0;
        if (c == ivec3(40, 41, 42)) {
            float up = float(CameraBlockPos.y - 64) - CameraOffset.y;
            eye = in_water(eye, origin, up, vec2(CameraBlockPos.xz - part_of(CameraBlockPos.xz, 240) * 240) - CameraOffset.xz, GameTime * 1200.0);
            gl_Position = all_ * vec4(eye, 1.0);
            vec3 way = eye - origin;
            vec2 on = (origin + way * min((-up - origin.y) / min(way.y, -0.01), 1.0)).xz - CameraOffset.xz;
            area = area_at(CameraBlockPos.xz + ivec2(floor(on)), fract(on));
            lit.w = 6.5;
        } else if (c.r == 44) {
            // whoever is being eaten sees less and less: this is before all else
            int n = gl_VertexIndex & 3;
            gl_Position = vec4(n > 1 ? 1.0 : -1.0, n == 0 || n == 3 ? 1.0 : -1.0, 0.9999, 1.0);
            color = vec4(0.0, 0.0, 0.0, float(c.g) / 255.0);
            lit.w = 6.125;
        } else if (c.r == 43) {
            // Its shade, on the floor or on the nearest wall one of the four ways. All of the face is in the middle of the bone, and faces along it.
            // It's laid on squares that are the same for all bones, so those on one of them are just as deep and none hides another
            const float FAR = 2.3;
            // the furniture's is 0.002 off, and the game blends that first, so this has to be before it
            const float OFF = 0.003;
            const int SQUARE = 5;
            const int CASTS_STITCHER = 256;
            ivec2 sheet;
            bool there_ = find_level(Sampler0, UV0, sheet);
            int number = int(floor(UV0.x * float(textureSize(Sampler0, 0).x))) - sheet.x - CASTS_STITCHER;
            deep = vec4(Position, float(c.g) / 500.0);
            wide = vec4(normalize(Normal) * float(c.b) / 400.0, 0.0);
            float up = float(CameraBlockPos.y - 64) - CameraOffset.y;
            int n = gl_VertexIndex & 3;
            ivec2 first = part_of(CameraBlockPos.xz + ivec2(floor(place - FAR)), SQUARE) * SQUARE;
            if (number < 4) {
                first += ivec2(number & 1, number >> 1) * SQUARE;
                vec2 at = vec2(first + ivec2(n > 1, n == 1 || n == 2) * SQUARE - CameraBlockPos.xz) + CameraOffset.xz;
                there_ = there_ && all(lessThan(vec2(first - CameraBlockPos.xz), place + FAR));
                normal = vec3(0.0, 1.0, 0.0);
                eye = vec3(at.x, OFF - up, at.y);
            } else {
                int way = (number - 4) >> 1;
                ivec2 go = way == 0 ? ivec2(-1, 0) : way == 1 ? ivec2(1, 0) : way == 2 ? ivec2(0, -1) : ivec2(0, 1);
                ivec2 cell = CameraBlockPos.xz + ivec2(floor(place));
                int far = 0;
                while (far < 3 && !walled(sheet, cell + go * (far + 1))) {
                    far++;
                }
                first += (number & 1) * SQUARE;
                bool x = go.x != 0;
                there_ = there_ && far < 3 && float(x ? first.y - CameraBlockPos.z : first.x - CameraBlockPos.x) < (x ? place.y : place.x) + FAR;
                normal = vec3(-go.x, 0.0, -go.y);
                // where the wall begins
                vec2 on = vec2(cell + go * far + max(go, 0) - CameraBlockPos.xz) + CameraOffset.xz - vec2(go) * OFF;
                vec2 along = vec2(first + ((n > 1) == (way == 0 || way == 3) ? 0 : SQUARE) - CameraBlockPos.xz) + CameraOffset.xz;
                eye = vec3(x ? on.x : along.x, (n == 0 || n == 3 ? 3.0 : 0.0) - up, x ? along.y : on.y);
            }
            gl_Position = there_ ? all_ * vec4(eye, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
            lit.w = 6.25;
        } else if (c != ivec3(37, 38, 39)) {
            vec3 seen;
            vec3 close;
            if (reflected(Position, -CameraOffset, CameraBlockPos, c, origin, seen, close, wide)) {
                eye = seen;
                gl_Position = all_ * vec4(close, 1.0);
                lit.w = 7.0;
            } else {
                gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
            }
        }
        return;
    }
    if (lit.w == 0.0 && lit.z > 0.99 && in_the_floor(Position.y - CameraOffset.y + float(CameraBlockPos.y))) {
        // what someone's image in the floor holds, as entity.vsh has those
        float up = float(CameraBlockPos.y - 64) - CameraOffset.y;
        eye = turned_over(eye, origin, up, vec2(CameraBlockPos.xz - part_of(CameraBlockPos.xz, 240) * 240) - CameraOffset.xz, GameTime * 1200.0, looks_along(ModelViewMat));
        gl_Position = all_ * vec4(eye, 1.0);
        normal.y = -normal.y;
        vec3 way = eye - origin;
        vec2 on = (origin + way * min((-up - origin.y) / min(way.y, -0.01), 1.0)).xz - CameraOffset.xz;
        area = area_at(CameraBlockPos.xz + ivec2(floor(on)), fract(on));
        lit.zw = vec2(0.72, 6.0);
    }
#ifndef OIT_ALPHA_ONLY
    if (thing) {
        lit.w = 3.0;
        // the floor is dark right by the wall
        plain = 0.8;
    }
#endif
    if (rooms) {
        // all of the screen, wherever the item is
        int c = gl_VertexIndex & 3;
        gl_Position = vec4(c > 1 ? 1.0 : -1.0, c == 0 || c == 3 ? 1.0 : -1.0, 0.25, 1.0);
        vec4 there = back * gl_Position;
        eye = there.xyz / there.w;
        deep = vec4(all_[0][2], all_[1][2], all_[2][2], all_[3][2]);
        wide = vec4(all_[0][3], all_[1][3], all_[2][3], all_[3][3]);
        lit.w = 4.0;
        plain = float(faces);
    } else if (is_color(10.0)) {
        lit.w = 5.0;
        plain = float(UV2.x >> 4);
    }
#ifdef THINGS
    if (Position.y > 512.0) {
        // what it's of, in place of what only others have
        ivec2 sheet;
        over = find_level(Sampler0, UV0, sheet) ? matter_of(UV0 * vec2(textureSize(Sampler0, 0)) - vec2(sheet)) : vec4(0.0);
        thing_at_last(Position - vec3(0.0, Position.y < 1536.0 ? 1024.0 : 2048.0, 0.0), Position.y < 1536.0);
        gl_Position = all_ * vec4(eye, 1.0);
        if (lit.w == 9.0 && door_is.x > 0) {
            // right before the one that's always there
            vec4 nearer = all_ * vec4(eye - normalize(eye) * 0.004, 1.0);
            gl_Position.z = nearer.z / nearer.w * gl_Position.w;
        }
        deep = vec4(all_[0][2], all_[1][2], all_[2][2], all_[3][2]);
        wide = vec4(all_[0][3], all_[1][3], all_[2][3], all_[3][3]);
    }
#endif
}
