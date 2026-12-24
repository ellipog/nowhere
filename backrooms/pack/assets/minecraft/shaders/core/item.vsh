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
layout(location = 7) flat out vec4 lit;
layout(location = 8) out float plain;

void main() {
    gl_Position = ProjMat * ModelViewMat * vec4(Position, 1.0);
    if (at_a_screen(float(CameraBlockPos.y) - CameraOffset.y) && dot(Position, Position) < 2.0) {
        // out of sight
        gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
    }
    bool sign_ = all(lessThan(abs(Color.rgb * 255.0 - vec3(1.0, 2.0, 3.0)), vec3(0.4)));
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
}
