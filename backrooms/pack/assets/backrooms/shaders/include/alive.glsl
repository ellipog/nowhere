// Players, and things that are in the level but not of it, in the same light. What's on the screen instead, such as an item
// in the inventory, is as bright as can be, and drawn as the game would.

#include <minecraft:globals.glsl>
#include <backrooms:lamps.glsl>

// `color` is what it's made of, `eye` where it is from the camera, and `n` where it faces. `level` is the game's level of light
// there, from 0 to 1, which stands for the light that was worked out for the level, see tools/sheet.calx.
vec3 in_the_level(vec3 color, vec3 eye, vec3 n, float level, Now now) {
    float much = 1.6 * level * level * now.on.x;
    // most of it from above, and some off the walls and the floor
    much *= mix(0.40, 1.15, 0.5 + 0.5 * n.y) * (1.0 + 0.10 * n.x - 0.06 * n.z);
    vec3 light = much * mix(vec3(1.0, 0.93, 0.66), vec3(0.98, 1.0, 0.95), 0.75 * max(now.area.z, now.area.w));
    light += camera_lamp(eye, n, now);
    return min(expose(through_air(to_linear(color) * light, length(eye), much, now)), vec3(0.98));
}
