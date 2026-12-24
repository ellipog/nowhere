#version 330
#extension GL_ARB_separate_shader_objects : require

// Places the corners of items, in the hand, on the floor and on the screen. Like entity.vsh.

#include <minecraft:globals.glsl>
#include <minecraft:dynamictransforms.glsl>
#include <minecraft:projection.glsl>
#include <minecraft:light.glsl>
#include <backrooms:pieces.glsl>

layout(location = 0) in vec3 Position;
layout(location = 1) in vec4 Color;
layout(location = 2) in vec2 UV0;
layout(location = 3) in ivec2 UV1;
layout(location = 4) in ivec2 UV2;
#ifdef GLINT_SPECIAL
layout(location = 5) in vec2 UV3;
#endif
layout(location = 6) in vec3 Normal;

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
// reads, 3 for a thing that's of the level itself, 4 for the rooms, 5 for rooms somewhere else, and 6 for those behind the open doors of a
// lift's car, or 7 while they open
layout(location = 7) flat out vec4 lit;
layout(location = 8) out float plain;
// What makes a depth of a place, for the rooms
layout(location = 9) flat out vec4 deep;
layout(location = 10) flat out vec4 wide;
// Where what one sees is seen from, which sways as one walks. Places are counted from where it would be without that.
layout(location = 11) flat out vec3 origin;

bool is_color(float r) {
    return all(lessThan(abs(Color.rgb * 255.0 - vec3(r, r + 1.0, r + 2.0)), vec3(0.4)));
}

void main() {
    gl_Position = ProjMat * ModelViewMat * vec4(Position, 1.0);
    if (at_a_screen(float(CameraBlockPos.y) - CameraOffset.y) && dot(Position, Position) < 2.0) {
        // out of sight
        gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
    }
    bool sign_ = is_color(1.0);
    // one that's for rooms somewhere else has its way there for a color, and light of its own
    bool shifted = UV2 == ivec2(16, 32) && Color.rgb != vec3(1.0);
    bool rooms = is_color(7.0) || shifted;
    bool thing = is_color(253.0);
    if (sign_) {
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
    lit.w = sign_ ? 2.0 : lit.w;
    vec2 place = Position.xz - CameraOffset.xz;
    area = area_at(CameraBlockPos.xz + ivec2(floor(place)), fract(place));
    plain = minecraft_mix_light(Light0_Direction, Light1_Direction, Normal, vec4(1.0)).r;
    if (UV2.y == 32 && Color.rgb != vec3(1.0) && (UV2.x == 32 || UV2.x == 48)) {
        lit.w = UV2.x == 32 ? 6.0 : 7.0;
    }
    deep = vec4(0.0);
    wide = vec4(0.0);
    mat4 all_ = ProjMat * ModelViewMat;
    mat4 back = inverse(all_);
    vec4 center = back * vec4(0.0, 0.0, 1.0, 0.0);
    origin = abs(center.w) > 1e-9 ? center.xyz / center.w : vec3(0.0);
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
        lit.w = shifted ? 5.0 : 4.0;
    }
}
