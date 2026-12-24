#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:dynamictransforms.glsl>
#include <backrooms:hud.glsl>

uniform sampler2D Sampler0;

layout(location = 0) in vec2 uv;
layout(location = 1) in vec4 color;
layout(location = 2) in vec4 spot;
layout(location = 3) flat in vec2 screen;

layout(location = 0) out vec4 fragColor;

void main() {
    vec2 size = vec2(dFdx(spot.x) / dFdx(spot.z), dFdy(spot.y) / dFdy(spot.w));
    vec4 c = texture(Sampler0, uv);
    if (screen.x > 0.0 && of_the_hud(spot.xy - spot.zw * size, size, screen, textureSize(Sampler0, 0), c.rgb)) {
        discard;
    }
    c *= color;
    if (c.a == 0.0) {
        discard;
    }
    fragColor = c * ColorModulator;
}
