// Where our texture is in the game's.
#ifndef SHEET_GLSL
#define SHEET_GLSL

const vec2 WHOLE = vec2(3072.0, 3840.0);
// Where in it what's in each block of the level is. See light.glsl.
const ivec2 PLAN = ivec2(2480, 1776);

// The corner of our texture in the atlas, in pixels. The biggest sprite comes first, after an edge whose width depends on
// the player's mipmap and anisotropy settings.
bool find_level(sampler2D atlas, vec2 uv, out ivec2 corner) {
    for (int i = 0; i < 9; i++) {
        int p = 1 << (i + 4) % 9;
        ivec3 a = ivec3(texelFetch(atlas, ivec2(p, p), 0).rgb * 255.0 + 0.5);
        ivec3 b = ivec3(texelFetch(atlas, ivec2(p + 1, p), 0).rgb * 255.0 + 0.5);
        if (a == ivec3(11, 87, 199) && b == ivec3(203, 5, 61)) {
            corner = ivec2(p);
#if (defined(ROOMS_ONLY) || defined(THINGS)) && !defined(CORNERS_ONLY)
            count_copies(atlas, corner);
#endif
            vec2 at = uv * vec2(textureSize(atlas, 0)) - vec2(corner);
            return all(greaterThan(at, vec2(-0.5))) && all(lessThan(at, WHOLE + 0.5));
        }
    }
    corner = ivec2(0);
    return false;
}
#endif
