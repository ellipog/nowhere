#version 330
#extension GL_ARB_separate_shader_objects : require

// How bright each level of light is, for what isn't drawn by level.glsl: across for lamps, and up for the sky.
//
// There's no sky in the level, so the pixels where there'd be some are free to tell the other shaders how far the lamps are
// out, and how much of the area the camera is in has dead ones. The game darkens the world for some bosses, and the plugin
// does it with a boss bar nobody sees.

#include <minecraft:globals.glsl>
#include <backrooms:pieces.glsl>

layout(std140) uniform LightmapInfo {
    float SkyFactor;
    float BlockFactor;
    float NightVisionFactor;
    float DarknessScale;
    float BossOverlayWorldDarkeningFactor;
    float BrightnessFactor;
    vec3 BlockLightTint;
    vec3 SkyLightColor;
    vec3 AmbientColor;
    vec3 NightVisionColor;
};

layout(location = 0) in vec2 texCoord;

layout(location = 0) out vec4 fragColor;

void main() {
    ivec2 level = ivec2(texCoord * 16.0);
    if (level == ivec2(0, 8)) {
        vec2 area = area_at(CameraBlockPos.xz, -CameraOffset.xz);
        fragColor = vec4(BossOverlayWorldDarkeningFactor, area.x == 1.0 ? area.y : 0.0, 0.0, 1.0);
        return;
    }
    if (level.y > 0) {
        // what's on the screen and not in the world is as bright as can be
        float much = float(max(level.x, level.y)) / 15.0;
        fragColor = vec4(vec3(much * much), 1.0);
        return;
    }
    // the levels stand for the light that was worked out for the level, see tools/sheet.calx and alive.glsl
    float much = float(level.x) / 15.0;
    vec3 light = 1.6 * much * much * vec3(1.0, 0.93, 0.66);
    fragColor = vec4(pow(1.0 - exp(-light * 1.45), vec3(1.0 / 2.2)), 1.0);
}
