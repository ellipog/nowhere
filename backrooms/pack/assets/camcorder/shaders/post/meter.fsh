#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:globals.glsl>
#include <backrooms:there.glsl>
#include <camcorder:camera.glsl>

// The light meter. The first pixel is how far the light is turned up, the second when that was, the third how long the
// picture before lasted. The fourth is for crossed().
uniform sampler2D VideoSampler;
uniform sampler2D LastSampler;

layout(location = 0) out vec4 fragColor;

void main() {
    bool inside = in_there(CameraBlockPos);
    if (gl_FragCoord.x > 3.0) {
        // when they got in or out, and long ago as it begins
        vec4 last = texelFetch(LastSampler, ivec2(3, 0), 0);
        bool begins = last.a < 0.25;
        fragColor = begins || (last.a > 0.75) != inside ? vec4(pack_number(begins ? fract(GameTime + 0.5) : GameTime), inside ? 1.0 : 0.5) : last;
        return;
    }
    if (!rolls(LastSampler)) {
        fragColor = vec4(0.0);
        return;
    }
    if (gl_FragCoord.x > 2.0) {
        float since = GameTime - unpack_number(texelFetch(LastSampler, ivec2(1, 0), 0).rgb);
        fragColor = vec4(pack_number(since > 0.0 && since * 1200.0 < 0.5 ? since * 1200.0 : 0.0167), 1.0);
        return;
    }
    if (gl_FragCoord.x > 1.0) {
        fragColor = vec4(pack_number(GameTime), 1.0);
        return;
    }
    float sum = 0.0;
    float all = 0.0;
    for (int y = 0; y < 12; y++) {
        for (int x = 0; x < 20; x++) {
            vec2 at = (vec2(float(x), float(y)) + 0.5) / vec2(20.0, 12.0);
            vec3 c = light_at(VideoSampler, ivec2(at * VIDEO));
            float l = min(dot(c, vec3(0.299, 0.587, 0.114)), 3.0);
            vec2 d = (at - 0.5) * 2.0;
            float w = 0.35 + exp(-dot(d, d) * 2.0);
            sum += w * log2(l + 0.004);
            all += w;
        }
    }
    float seen = exp2(sum / all);
    // dark places stay darker than bright ones
    float want = clamp(0.80 * pow(max(seen, 0.004) / 0.5, -0.64), 0.45, 3.2);

    vec4 before = texelFetch(LastSampler, ivec2(0, 0), 0);
    if (before.a < 0.5) {
        fragColor = vec4(pack_number(want / 8.0), 1.0);
        return;
    }
    float last = unpack_number(before.rgb) * 8.0;
    float gone = (GameTime - unpack_number(texelFetch(LastSampler, ivec2(1, 0), 0).rgb)) * 1200.0;
    if (gone < 0.0 || gone > 0.5) {
        gone = 0.02;
    }
    float speed = want > last ? 1.1 : 2.8;
    fragColor = vec4(pack_number(mix(last, want, 1.0 - exp(-gone * speed)) / 8.0), 1.0);
}
