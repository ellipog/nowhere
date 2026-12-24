// Things as the game draws them, for outside of the level. fog.glsl has to be included before.

// What a place on something looks like once the light there and the fog are on it.
vec3 outdoors(vec3 color, vec3 light, vec3 glint, vec3 eye) {
    float near = linear_fog_value(length(eye), FogEnvironmentalStart, FogEnvironmentalEnd);
    float edge = linear_fog_value(max(length(eye.xz), abs(eye.y)), FogRenderDistanceStart, FogRenderDistanceEnd);
    return mix(color * light + glint * glint, FogColor.rgb, max(near, edge) * FogColor.a);
}
