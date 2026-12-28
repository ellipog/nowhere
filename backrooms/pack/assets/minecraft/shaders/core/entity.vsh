#version 330
#extension GL_ARB_separate_shader_objects : require

// Places the corners of players and such. With entity.fsh it takes over from the game's own shader of that name, and gives them
// the light of the level.

#include <minecraft:globals.glsl>
#include <minecraft:dynamictransforms.glsl>
#include <minecraft:projection.glsl>
#ifndef NO_CARDINAL_LIGHTING
#include <minecraft:light.glsl>
#endif
#include <minecraft:sample_lightmap.glsl>
#include <backrooms:there.glsl>
#include <backrooms:pieces.glsl>
#include <backrooms:lamps.glsl>
#include <backrooms:glass.glsl>
#include <backrooms:water.glsl>

layout(location = 0) in vec3 Position;
layout(location = 1) in vec4 Color;
layout(location = 2) in vec2 UV0;
layout(location = 3) in ivec2 UV1;
layout(location = 4) in ivec2 UV2;
layout(location = 5) in vec3 Normal;

#ifndef OIT_ALPHA_ONLY
#ifndef NO_OVERLAY
uniform sampler2D Sampler1;
#endif
#ifndef EMISSIVE
uniform sampler2D Sampler2;
#endif
#endif

layout(location = 0) out vec4 color;
layout(location = 1) out vec4 over;
layout(location = 2) out vec2 uv;
layout(location = 3) out vec2 glint_uv;
layout(location = 4) out vec3 eye;
layout(location = 5) out vec3 normal;
layout(location = 6) out vec2 area;
// How far the lamps are out, how many are dead by the camera, how lit it is, and 1 for what's on the screen and not in there, or 2 for all
// that's outside of the level. Below 0 it's a part of somebody's doll, see entity.fsh
layout(location = 7) flat out vec4 lit;
// What the game's own lights add up to, on the front and on the back
layout(location = 8) out vec2 plain;
// Of whoever looks into a lift's mirror from outside: which way that is, how far off, and what its doors do. See glass.glsl
layout(location = 9) flat out vec4 glass;
// And where they really see it from, which sways as one walks
layout(location = 10) flat out vec3 from;
// The game's own light, for outside of the level
layout(location = 11) out vec3 daylight;

void main() {
    gl_Position = ProjMat * ModelViewMat * vec4(Position, 1.0);
    bool inside = in_there(CameraBlockPos);
    if (inside && at_a_screen(float(CameraBlockPos.y) - CameraOffset.y) && dot(Position, Position) < 2.0) {
        // out of sight
        gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
    }
    color = Color;
    eye = Position;
    normal = Normal;

    uv = UV0;
#ifdef APPLY_TEXTURE_MATRIX
    uv = (TextureMat * vec4(UV0, 0.0, 1.0)).xy;
#endif
    glint_uv = (TextureMat * vec4(UV0, 0.0, 1.0)).xy;

    over = vec4(0.0, 0.0, 0.0, 1.0);
#if !defined(NO_OVERLAY) && !defined(OIT_ALPHA_ONLY)
    over = texelFetch(Sampler1, UV1, 0);
#endif

    plain = vec2(1.0);
#ifndef NO_CARDINAL_LIGHTING
    vec2 toward = minecraft_compute_light(Light0_Direction, Light1_Direction, Normal);
    plain = vec2(minecraft_mix_light_separate(toward, vec4(1.0)).r, minecraft_mix_light_separate(-toward, vec4(1.0)).r);
#endif
    daylight = vec3(1.0);
    if (!inside) {
#if !defined(EMISSIVE) && !defined(OIT_ALPHA_ONLY)
        daylight = sample_lightmap(Sampler2, UV2).rgb;
#endif
        lit = vec4(0.0, 0.0, 0.0, 2.0);
        area = vec2(0.0);
        glass = vec4(0.0);
        from = vec3(0.0);
        return;
    }

    // There's no light from a sky in the level, so what has any is on the screen
    lit = vec4(0.0, 0.0, clamp(float(UV2.x) / 240.0, 0.0, 1.0), UV2.y > 8 ? 1.0 : 0.0);
#if !defined(EMISSIVE) && !defined(OIT_ALPHA_ONLY)
    lit.xy = texelFetch(Sampler2, ivec2(0, 8), 0).rg;
#endif
    vec3 seen;
    vec3 close;
    from = vec3(0.0);
    int dollLight = UV2.y >> 4;
    if (dollLight >= 2 && dollLight <= 14 && Position.y > 256.0) {
        // A head that's to be some other part of its player, as much further up as that part's number says. plugin/doll.calx sends those
        float part_ = floor(Position.y / 512.0 + 0.5);
        eye.y -= part_ * 512.0;
        gl_Position = ProjMat * ModelViewMat * vec4(eye, 1.0);
        lit.zw = vec2(min(lit.z, 0.95), -part_ - float(14 - dollLight) / 16.0);
        glass = vec4(0.0);
        vec2 there_ = eye.xz - CameraOffset.xz;
        area = area_at(CameraBlockPos.xz + ivec2(floor(there_)), fract(there_));
        return;
    }
    if (lit.z > 0.99) {
        vec4 center = inverse(ProjMat * ModelViewMat) * vec4(0.0, 0.0, 1.0, 0.0);
        from = abs(center.w) > 1e-9 ? center.xyz / center.w : vec3(0.0);
    }
    if (is_image(Position - CameraOffset, -CameraOffset, float(CameraBlockPos.y), lit.z, from, seen, close, glass)
        || hangs(Position - CameraOffset, -CameraOffset, CameraBlockPos, lit.z, from, seen, close, glass)) {
        gl_Position = ProjMat * ModelViewMat * vec4(close, 1.0);
        eye = seen;
        // it isn't on fire in there
        lit.z = 0.72;
    } else if (lit.z > 0.99 && by_a_car(Position.y - CameraOffset.y + float(CameraBlockPos.y))) {
        // Behind the mirror, for someone in the car. The room one sees in there through the car's front is on that front, so whoever is
        // still before it is drawn a little closer than they are
        eye.y += RAISED;
        gl_Position = ProjMat * ModelViewMat * vec4(eye, 1.0);
        vec4 nearer = ProjMat * ModelViewMat * vec4(eye * (1.0 - min(1.2 / max(length(eye), 0.01), 0.3)), 1.0);
        gl_Position.z = nearer.z / nearer.w * gl_Position.w;
        glass.x = 4.0;
        lit.z = 0.72;
    } else if (lit.z > 0.99 && in_the_floor(Position.y - CameraOffset.y + float(CameraBlockPos.y))) {
        // in the floor
        vec2 at = vec2(CameraBlockPos.xz - part_of(CameraBlockPos.xz, 240) * 240) - CameraOffset.xz;
        eye = turned_over(eye, from, float(CameraBlockPos.y - 64) - CameraOffset.y, at, GameTime * 1200.0, looks_along(ModelViewMat));
        gl_Position = ProjMat * ModelViewMat * vec4(eye, 1.0);
        normal.y = -normal.y;
        glass.x = 3.0;
        lit.z = 0.72;
    } else if (lit.z > 0.99 && flames_in_the_floor(Position.y - CameraOffset.y + float(CameraBlockPos.y))) {
        glass.x = 5.0;
    }
    vec2 place = Position.xz - CameraOffset.xz;
    if (glass.x == 3.0) {
        // where on the floor one sees it
        vec3 way = eye - from;
        place = (from + way * min((64.0 - float(CameraBlockPos.y) + CameraOffset.y - from.y) / min(way.y, -0.01), 1.0)).xz - CameraOffset.xz;
    }
    area = area_at(CameraBlockPos.xz + ivec2(floor(place)), fract(place));
}
