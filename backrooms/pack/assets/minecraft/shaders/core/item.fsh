#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:dynamictransforms.glsl>
#include <minecraft:fog.glsl>
#include <minecraft:oit.glsl>
#include <backrooms:outdoors.glsl>
#if !defined(OIT_ALPHA_ONLY) && !defined(GLINT)
// only what's drawn as it is needs all of that
#define LEVEL
#define ROOMS_ONLY
#endif
#if defined(GLINT) && !defined(GLINT_SPECIAL) && !defined(OIT_ALPHA_ONLY)
#define THINGS
#endif
#include <backrooms:lamps.glsl>
#include <backrooms:alive.glsl>
#if !defined(LEVEL) && !defined(THINGS)
// level.glsl has it too
#include <backrooms:glass.glsl>
#endif
#if defined(OIT_ALPHA_ONLY) && !defined(GLINT)
// and the shade of the Stitcher
#define SHADE
#include <backrooms:pieces.glsl>
#include <backrooms:light.glsl>
#include <backrooms:solids.glsl>
#include <backrooms:casts.glsl>
#endif
#include <backrooms:water.glsl>
#ifdef LEVEL
#include <backrooms:pieces.glsl>
#include <backrooms:level.glsl>
#include <backrooms:room.glsl>
#endif
#ifdef THINGS
#include <backrooms:pieces.glsl>
#include <backrooms:level.glsl>
#include <backrooms:things.glsl>
#endif

uniform sampler2D Sampler0;
#ifdef GLINT
uniform sampler2D GlintSampler;
#endif

layout(location = 0) in vec4 color;
layout(location = 1) in vec4 over;
layout(location = 2) in vec2 uv;
layout(location = 3) in vec2 glint_uv;
layout(location = 4) in vec3 eye;
layout(location = 5) in vec3 normal;
layout(location = 6) in vec2 area;
layout(location = 7) flat in vec4 lit;
layout(location = 8) in float plain;
layout(location = 9) flat in vec4 deep;
layout(location = 10) flat in vec4 wide;
layout(location = 11) flat in vec3 origin;
#ifdef THINGS
layout(location = 12) in vec3 there;
layout(location = 13) flat in ivec3 base;
layout(location = 14) flat in vec3 door;
layout(location = 15) flat in ivec2 door_is;
#endif

#ifndef OIT_ALPHA_ONLY
layout(location = 0) out vec4 fragColor;
#endif

#ifdef LEVEL
#define SHADE
#endif

#ifdef SHADE
// How dark the shade of one of the Stitcher's bones is.
float shade_there() {
    ivec2 sheet;
    if (!find_level(Sampler0, uv, sheet)) {
        return 0.0;
    }
    ivec2 base = part_of(CameraBlockPos.xz, 240) * 240;
    vec3 from = vec3(CameraBlockPos - ivec3(base.x, 64, base.y)) - CameraOffset;
    Now now = now_at(area, lit.xy, vec3(0.0, 0.0, 1.0), GameTime * 1200.0);
    float dark = shade_of_bone(Sampler0, sheet, eye + from, normal, base, deep.xyz + from, wide.xyz, deep.w, now) * smoothstep(26.0, 18.0, length(eye));
    if (normal.y > 0.5) {
        // a floor that shows what's over it has that and no shade, or this would hide it
        vec2 on = on_floor(eye, origin, float(CameraBlockPos.y - 64) - CameraOffset.y, vec2(CameraBlockPos.xz % 240) - CameraOffset.xz);
        dark *= 1.0 - smoothstep(0.02, 0.08, shown_of(area, normalize(eye - origin), on, 0.002));
    }
    return dark;
}
#endif

#ifdef LEVEL
// What's of the level itself, if it's any of that.
bool of_level(out vec4 c) {
    vec3 px = dFdx(eye);
    vec3 py = dFdy(eye);
    vec2 tx = dFdx(uv);
    vec2 ty = dFdy(uv);
    ivec2 corner;
    c = vec4(0.0);
    if (lit.w == 1.0 || lit.w == 2.0 || color.rgb == vec3(1.0) || !find_level(Sampler0, uv, corner)) {
        return false;
    }
    vec3 ahead = -vec3(ModelViewMat[0][2], ModelViewMat[1][2], ModelViewMat[2][2]);
    float time = GameTime * 1200.0;
    if (lit.w == 3.0) {
        vec3 facing = normalize(cross(px, py) + 1e-12);
        facing *= dot(facing, eye) > 0.0 ? -1.0 : 1.0;
        c = vec4(as_a_block(Sampler0, corner, to_linear(graded(Sampler0, uv, tx, ty).rgb), eye, facing, plain, CameraOffset, CameraBlockPos, now_at(area, lit.xy, ahead, time)), 1.0);
        return true;
    }
    bool rooms = lit.w == 4.0;
    vec2 part = (uv * vec2(textureSize(Sampler0, 0)) - vec2(corner) - DOORWAY.xy) / DOORWAY.zw;
    // its corners are a little outside of it
    if (!rooms && (any(lessThan(part, vec2(-0.06))) || any(greaterThan(part, vec2(1.06))))) {
        return false;
    }
    Start start;
    if (rooms) {
        // someone who walks out of a lift's car sees where they get, until they're there. In the car that's in a wall, so there's nothing
        bool aboard = by_a_car(float(CameraBlockPos.y));
        start = from_here(origin, CameraOffset, CameraBlockPos - ivec3(0, aboard ? int(CAR_UP) : 0, 0));
        int faces = int(plain + 0.5);
        if (aboard && faces > 0) {
            // before a lift there's nothing for a few steps, and behind the front half of its car there's its own wall
            ivec2 ahead_ = faces == 1 ? ivec2(0, -1) : faces == 2 ? ivec2(1, 0) : faces == 3 ? ivec2(0, 1) : ivec2(-1, 0);
            ivec2 cell = ivec2(floor(start.at.xz)) + ahead_;
            if (is_wall(Sampler0, corner, cell + to_sheet(start.base + cell) + start.base)) {
                discard;
            }
        }
    } else if (lit.w == 5.0) {
        // out of the car, and out of the wall that's in. Its frame is as deep
        vec3 n = normalize(normal);
        vec3 side = cross(vec3(0.0, 1.0, 0.0), n);
        side *= sign(dot(px * dFdx(part.x) + py * dFdy(part.x), side));
        vec3 way = normalize(eye - origin);
        vec3 on = way * (CAR_DOOR + 0.012) / max(abs(dot(way, n)), 1e-3);
        float over_ = (part.x - 0.5) * 2.0 * LIFT_DOOR.x;
        int does = int(plain + 0.5);
        float open = does == CAR_LEAVES ? 1.0 - opening(time) : does == CAR_ARRIVES ? opening(time) : 1.0;
        float high = (1.0 - part.y) * LIFT_DOOR.y + on.y;
        if (abs(over_) > LIFT_DOOR.x * open || abs(over_ + dot(on, side)) > LIFT_DOOR.x || high < 0.0 || high > LIFT_DOOR.y) {
            discard;
        }
        start = from_here(eye + on, CameraOffset, CameraBlockPos - ivec3(0, int(CAR_UP), 0));
        start.far = length(eye + on - origin);
    } else {
        start = from_there(color.rgb, origin, eye, CameraOffset, CameraBlockPos);
    }
    float far;
    c = vec4(along(Sampler0, corner, start, origin, eye - origin, px, py, !rooms, lit.xy, ahead, time, far), 1.0);
    if (rooms) {
        // from right before a car, its own wall isn't there
        if (far < 0.0 || far < 1.3 && by_a_car(float(CameraBlockPos.y))) {
            discard;
        }
        // a little before what's there, but not before what hangs on it: a lift's front is only 0.002 off its wall
        vec4 at = vec4(origin + normalize(eye - origin) * (far * 0.99998 - 0.0006), 1.0);
        float depth = dot(deep, at) / dot(wide, at);
        gl_FragDepth = abs(gl_FragCoord.z - 0.25) < 0.05 ? depth : depth * 0.5 + 0.5;
    }
    return true;
}
#endif

#ifdef THINGS
// Some of the level's furniture.
vec3 furniture_there() {
    vec3 px = dFdx(eye);
    vec3 py = dFdy(eye);
    vec2 tx = dFdx(uv);
    vec2 ty = dFdy(uv);
    ivec2 corner;
    // the walls and the floor that some of it brings along are drawn with the rooms
    if (!gl_FrontFacing || !find_level(Sampler0, uv, corner) || !is_thing(uv * vec2(textureSize(Sampler0, 0)) - vec2(corner), there.y)) {
        discard;
    }
    vec3 ahead = -vec3(ModelViewMat[0][2], ModelViewMat[1][2], ModelViewMat[2][2]);
    float time = GameTime * 1200.0;
    Now now = now_at(area, lit.xy, ahead, time);
    if (lit.w == 8.0) {
        float dist = length(eye - origin);
        vec3 way = (eye - origin) / dist;
        vec2 t = through_opening(origin, way, door, door_is, time);
        if (t.x < 0.0 || dist < t.y || behind_a_wall(Sampler0, corner, there, base.xy, way, dist - t.y, now)) {
            discard;
        }
        vec4 at = vec4(origin + way * in_opening(t.x, dist), 1.0);
        gl_FragDepth = dot(deep, at) / dot(wide, at);
    }
    // counted from where the blocks there count it from, which can be further on
    ivec2 from = part_of(base.xy + ivec2(floor(there.xz)), 240) * 240;
    seen_from = origin;
    matter = over;
    bool lights_up = lit.w == 9.0 && door_is.x > 0;
    float much = lights_up ? lights_up_by(door_is.x, time) : 0.0;
    if (lights_up && door_is.y > 1) {
        lit_button = door_is.y - 2;
        lit_much = much;
    }
    vec3 c = draw_level(Sampler0, corner, uv, there + vec3(base.xy - from, 0.0).xzy, from, eye, plain, base.z, px, py, tx, ty, now);
    if (lights_up) {
        if (door_is.y > 1 ? !on_button : door_is.y == 1 && !calls_a_lift(there - door)) {
            discard;
        }
        if (door_is.y < 2) {
            // less where it's bright already, or white things burn out
            vec3 left = max(0.92 - c, 0.0);
            c += much * left * (0.75 * c + vec3(0.150, 0.120, 0.065) * (door_is.y == 1 ? 2.0 : 1.0));
        }
        return c;
    }
    if (further_in > 0.0) {
        vec4 at = vec4(eye + normalize(eye - origin) * further_in, 1.0);
        gl_FragDepth = dot(deep, at) / dot(wide, at);
    }
    return c;
}
#endif

// All that's outside of the level.
void as_ever() {
    vec4 c = texture(Sampler0, uv);
#ifdef ALPHA_CUTOUT
    if (c.a < ALPHA_CUTOUT) {
        discard;
    }
#endif
    c *= color * ColorModulator;
    vec3 glint = vec3(0.0);
#ifdef GLINT
    c.a = max(c.a, GlintAlpha);
    glint = GlintAlpha * texture(GlintSampler, glint_uv).rgb;
#endif
#ifdef OIT_ALPHA_ONLY
    executeAlphaOnlyPhase(gl_FragCoord.z, c.a);
#else
    c.rgb = outdoors(mix(over.rgb, c.rgb * plain, over.a), wide.rgb, glint, eye);
#ifdef OIT_ACCUMULATE
    c = sampleColorForAccumulation(c);
#endif
    fragColor = c;
#endif
}

void main() {
    gl_FragDepth = gl_FragCoord.z;
    if (lit.w > 10.5) {
#ifdef OIT_ALPHA_ONLY
        discard;
#else
        fragColor = vec4(color.rgb, 1.0);
        return;
#endif
    }
    if (lit.w > 9.5) {
        as_ever();
        return;
    }
#ifdef THINGS
    if (lit.w > 7.5) {
        fragColor = vec4(furniture_there(), 1.0);
#ifdef OIT_ACCUMULATE
        fragColor = sampleColorForAccumulation(fragColor);
#endif
        return;
    }
#endif
#ifdef SHADE
    if (lit.w == 6.25) {
        float dark = shade_there();
        // the first of the game's passes for improved transparency leaves out less than 0.01, and then the others have to
        if (dark < 0.0101) {
            discard;
        }
#ifdef OIT_ALPHA_ONLY
        executeAlphaOnlyPhase(gl_FragCoord.z, dark);
#else
        fragColor = vec4(0.0, 0.0, 0.0, dark);
#ifdef OIT_ACCUMULATE
        fragColor = sampleColorForAccumulation(fragColor);
#endif
#endif
        return;
    }
#endif
#ifdef LEVEL
    vec4 level;
    if (of_level(level)) {
#ifdef OIT_ACCUMULATE
        level = sampleColorForAccumulation(level);
#endif
        fragColor = level;
        return;
    }
#endif
    if (lit.w > 3.5 && lit.w < 5.5) {
        discard;
    }
    if (lit.w == 6.125) {
#ifdef OIT_ALPHA_ONLY
        executeAlphaOnlyPhase(gl_FragCoord.z, color.a);
#else
        fragColor = color;
#ifdef OIT_ACCUMULATE
        fragColor = sampleColorForAccumulation(fragColor);
#endif
#endif
        return;
    }
    vec3 silver = vec3(1.0);
    if (lit.w == 7.0) {
        // in a mirror, as entity.fsh has people there
        float over_floor = float(CameraBlockPos.y - 64) - CameraOffset.y;
        silver = GLASS_TINT;
        if (wide.x > 5.5) {
            vec2 on = on_hanging(eye, origin, wide, over_floor);
            if (any(greaterThan(abs(on - 0.5), vec2(0.5))) || hash(gl_FragCoord.xy + fract(GameTime * 1200.0) * 61.0) < silver_gone(on, stain_g(on * 0.55 + wide.w * 7.0))) {
                discard;
            }
            silver *= 0.74 + 0.24 * stain_r(on * 0.21 + wide.w * 3.0);
        } else if (!in_mirror(eye, origin, wide, over_floor, GameTime * 1200.0)) {
            discard;
        }
    }
    float shown = 1.0;
    if (lit.w == 6.0 || lit.w == 6.5) {
        // In the floor. What somebody there has in their hands shows only some of its pixels, as it can't be see-through
        vec2 on = on_floor(eye, origin, float(CameraBlockPos.y - 64) - CameraOffset.y, vec2(CameraBlockPos.xz % 240) - CameraOffset.xz);
        float wide_ = max(max(length(dFdx(on)), length(dFdy(on))), 0.0005);
        shown = shown_of(area, normalize(eye - origin), on, wide_);
        if (lit.w == 6.0 ? hash(gl_FragCoord.xy + fract(GameTime * 1200.0) * 61.0) > shown : shown < 0.004) {
            discard;
        }
    }
    if (lit.w > 1.5 && lit.w < 2.5) {
        // what tells the camcorder that someone reads. record.fsh knows this color
#ifdef OIT_ALPHA_ONLY
        discard;
#else
        fragColor = vec4(17.0, 91.0, 203.0, 255.0) / 255.0;
#endif
        return;
    }
    if (all(lessThan(abs(color.rgb * 255.0 - vec3(4.0, 5.0, 6.0)), vec3(0.4)))) {
        // the lamp in a copier. All the way up in its red, so the camcorder has it glow
#ifdef OIT_ALPHA_ONLY
        executeAlphaOnlyPhase(gl_FragCoord.z, 1.0);
#else
        fragColor = vec4(1.0, 1.0, 0.93, 1.0);
#ifdef OIT_ACCUMULATE
        fragColor = sampleColorForAccumulation(fragColor);
#endif
#endif
        return;
    }
    vec4 c = texture(Sampler0, uv);
#ifdef LEVEL
    ivec2 sheet;
    if (c.a < 1.0 && find_level(Sampler0, uv, sheet)) {
        // the see-through pixels there only tell the game how to draw furniture
        c.a = 1.0;
    }
#endif
#ifdef ALPHA_CUTOUT
    if (c.a < ALPHA_CUTOUT) {
        discard;
    }
#endif
    c *= color * ColorModulator;
    c.a = lit.w == 6.5 ? shown : c.a;
#ifdef GLINT
    c.a = max(c.a, GlintAlpha);
#endif

#ifdef OIT_ALPHA_ONLY
    executeAlphaOnlyPhase(gl_FragCoord.z, c.a);
#else
    c.rgb = mix(over.rgb, c.rgb, over.a);
    if (lit.w > 0.5 && lit.w < 5.5) {
        c.rgb *= plain;
    } else {
        vec3 ahead = -vec3(ModelViewMat[0][2], ModelViewMat[1][2], ModelViewMat[2][2]);
        c.rgb = in_the_level(c.rgb, eye, normalize(normal + 1e-9), lit.z, now_at(area, lit.xy, ahead, GameTime * 1200.0)) * silver;
    }
#ifdef GLINT
    vec3 glint = GlintAlpha * texture(GlintSampler, glint_uv).rgb;
    c.rgb += glint * glint;
#endif
#ifdef OIT_ACCUMULATE
    c = sampleColorForAccumulation(c);
#endif
    fragColor = c;
#endif
}
