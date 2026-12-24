#version 330
#extension GL_ARB_separate_shader_objects : require

// The shade under players and things. The game has a disc of one gray with a hard edge. This is dark where the feet are and fades out from
// there, as it does under the furniture.

#include <minecraft:fog.glsl>
#include <minecraft:globals.glsl>
#include <minecraft:dynamictransforms.glsl>
#include <minecraft:oit.glsl>
#include <backrooms:there.glsl>

uniform sampler2D Sampler0;

layout(location = 0) in float sphericalVertexDistance;
layout(location = 1) in float cylindricalVertexDistance;
layout(location = 2) in vec4 vertexColor;
layout(location = 3) in vec2 texCoord0;

#ifndef OIT_ALPHA_ONLY
layout(location = 0) out vec4 fragColor;
#endif

void main() {
    float has = texture(Sampler0, clamp(texCoord0, 0.0, 1.0)).a;
    if (!in_there(CameraBlockPos)) {
        vec4 c = texture(Sampler0, clamp(texCoord0, 0.0, 1.0)) * vertexColor * ColorModulator;
#ifdef OIT_ALPHA_ONLY
        executeAlphaOnlyPhase(gl_FragCoord.z, c.a);
#else
        float fog = max(linear_fog_value(sphericalVertexDistance, FogEnvironmentalStart, FogEnvironmentalEnd), linear_fog_value(cylindricalVertexDistance, FogRenderDistanceStart, FogRenderDistanceEnd));
        c.rgb = mix(c.rgb, FogColor.rgb, fog * FogColor.a);
#ifdef OIT_ACCUMULATE
        c = sampleColorForAccumulation(c);
#endif
        fragColor = c;
#endif
        return;
    }
    float far = length(texCoord0 - 0.5) * 2.0;
    float much = 0.86 * exp(-far * far * 1.7);
    much *= smoothstep(1.0, 0.45, far);
    // how high up they are is in the game's own, which goes up to a quarter for a player on the floor
    much *= clamp(has * vertexColor.a * ColorModulator.a * 3.6, 0.0, 1.0);
#ifdef OIT_ALPHA_ONLY
    executeAlphaOnlyPhase(gl_FragCoord.z, much);
#else
    fragColor = vec4(0.0, 0.0, 0.0, much);
#ifdef OIT_ACCUMULATE
    fragColor = sampleColorForAccumulation(fragColor);
#endif
#endif
}
