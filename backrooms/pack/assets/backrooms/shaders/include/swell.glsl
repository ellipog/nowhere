// The slow waves of the water on the floor, by themselves for terrain.vsh. water.glsl has the rest of it.

vec2 swell(vec2 xz, float time) {
    const float ROUND = 6.2831853 / 240.0;
    vec2 a = vec2(37.0, 61.0) * ROUND;
    vec2 b = vec2(-73.0, 41.0) * ROUND;
    vec2 c = vec2(118.0, -87.0) * ROUND;
    return a * 0.0030 * cos(dot(xz, a) + time * 0.9) + b * 0.0022 * cos(dot(xz, b) - time * 1.1) + c * 0.0016 * cos(dot(xz, c) + time * 1.7);
}
