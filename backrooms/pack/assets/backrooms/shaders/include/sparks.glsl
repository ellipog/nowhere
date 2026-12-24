// The torn cables that spark now and then. The plugin plays the sound of it, and works out when by the same rule.

const float SPARKS_REACH = 5.0;

// The light one throws on a place, as the way it comes from and how much there is of it. `cell` is the block that's in, `at` is
// from that block at the carpet's height, and `time` is in seconds.
vec3 sparks_at(ivec2 cell, vec3 at, float time) {
    ivec2 piece = (cell + SIDE * 2000000) / SIDE - 2000000;
    ivec2 on_sheet = (to_sheet(cell) + piece * SIDE) / SIDE;
    ivec2 cable = SPARKS[on_sheet.y * SHEET.x / SIDE + on_sheet.x];
    int tick = int(time * 20.0);
    int slot = tick / 40;
    int since = tick - slot * 40;
    if (cable.x < 0 || since > 13) {
        return vec3(0.0);
    }
    cable += piece * SIDE;
    if (!hole_at(cable) || pick(ivec2(cable.x * 601 + slot, cable.y), 97u) % 8u != 0u || pick(ivec2(cable.x + tick, cable.y), 101u) % 3u != 0u) {
        return vec3(0.0);
    }
    vec3 to = vec3(vec2(cable - cell) + vec2(0.35, 0.5), 2.15).xzy - at;
    float far = length(to);
    return to / max(far, 0.01) * (1.0 - float(since) / 16.0) * exp(-2.5 * fract(time * 20.0)) * smoothstep(SPARKS_REACH, 1.5, far) * 7.0 / (far * far + 0.5);
}
