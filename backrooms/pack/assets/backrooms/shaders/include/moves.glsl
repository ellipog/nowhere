// What moves by itself: cables that hang from the ceiling, fans, and cameras.

// A part that moves says how by how far off a whole pixel its picture is across, where there's no light hidden in it. Its light
// is only in how far off it is down. tools/parts.calx has the same.
const float SWAYS = 0.125;
const float TURNS = 0.1875;
const float SPINS = 0.0625;
const float LOOKS = 0.8125;
const float BACKS = 0.875;
// Not moving, but the second look of a piece of furniture, for what a wet floor shows of it.
const float MIRRORED = 0.9375;

// How much further in than its place the back of what a lift's mirror shows is, and how much bigger. It has to be behind whoever
// stands in there, from wherever one looks.
const float MIRROR_IN = 2.1;
const float MIRROR_WIDER = 12.0;

bool is_moving(vec2 off) {
    return off.x > 0.04 && off.x < 0.23 || off.x > 0.77 && off.x < 0.91;
}

bool is_mirrored(vec2 off) {
    return off.x > 0.91 && off.x < 0.97;
}

// How far round a fan is, in turns, in the block `at`. The game's time starts over after 1200 seconds, so it goes round a whole
// number of times in that. Some have stopped.
float fan_at(ivec2 at, float time, bool fast) {
    uint one = pick(at, 107u);
    if (!fast && one % 5u == 0u) {
        return float(one & 255u) / 256.0;
    }
    float each = fast ? 540.0 + 60.0 * float(one % 4u) : 420.0 + 60.0 * float(one % 5u);
    return fract(time * each / 1200.0) + float(one & 255u) / 256.0;
}

// How much of what's behind a fan in a wall one sees past its blades and what holds it, at a place from its middle, along the wall and
// up. `side` is which way in the world the first of those goes.
float past_fan(ivec2 at_block, vec2 side, vec2 at, float soft, float time) {
    float r = length(at);
    float gets = smoothstep(0.37 + soft, 0.37 - soft, r) * smoothstep(0.09 - soft, 0.09 + soft, r);
    // around from the top of it, the way terrain.vsh turns them
    vec2 there = side * at.x;
    float a = (abs(side.y) > 0.5 ? atan(there.y, at.y) : atan(-there.x, at.y)) / 6.2831853 - fan_at(at_block, time, true);
    float off = r * sin(abs(fract(a * 5.0 + 0.5) - 0.5) / 5.0 * 6.2831853);
    float blade = 0.065 + 0.05 * smoothstep(0.10, 0.22, r);
    gets *= smoothstep(blade - soft, blade + soft, off);
    return gets * (1.0 - 0.9 * smoothstep(0.028 + soft, 0.028 - soft, min(abs(at.x), abs(at.y))) * min(0.028 / soft, 1.0));
}

vec3 around(vec3 v, vec3 axis, float turn) {
    float a = turn * 6.2831853;
    return v * cos(a) + cross(axis, v) * sin(a) + axis * dot(axis, v) * (1.0 - cos(a));
}

// How far a camera that hangs on a wall is out from the middle of its block, and how far it can turn.
const float CAMERA_OUT = 0.875;
const float CAMERA_TURN = 1.2;

// How far one looks to the side. It goes over the room, until someone comes close. `to` is the way to them from it, and `front` the way it faces.
float camera_turn(ivec2 at, vec3 to, vec3 front, float time) {
    float one = float(pick(at, 109u) & 255u) / 256.0;
    // it waits at both ends
    float a = 0.95 * clamp(1.5 * sin(6.2831853 * (time * 96.0 / 1200.0 + one)), -1.0, 1.0);
    float side = atan(dot(to, cross(vec3(0.0, 1.0, 0.0), front)), dot(to, front));
    float near = smoothstep(9.0, 6.5, length(to.xz)) * smoothstep(2.4, 1.6, abs(side));
    return mix(a, clamp(side, -CAMERA_TURN, CAMERA_TURN), near);
}

// How much light a corner of the furniture gets, which is hidden in its place in the texture. Between a quarter and three of
// a pixel there's one bit for which end of the picture it is, and six for the two corners at that end: those across have the
// first three bits of each one's light, and those down the last three. See backrooms/tools/parts.calx.
float hidden_light(vec2 pixel) {
    ivec2 bits = ivec2((fract(pixel) - 0.25) * 256.0 + 0.5);
    ivec2 end = bits >> 6;
    float much = float(((bits.x >> (3 * end.y)) & 7) * 8 + ((bits.y >> (3 * end.x)) & 7)) / 63.0;
    return much * much;
}
