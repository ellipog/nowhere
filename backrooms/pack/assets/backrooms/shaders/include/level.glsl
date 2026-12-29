// Draws the Backrooms: textures laid out in the world rather than by block, light worked out in advance, and stains.

#include <backrooms:places.glsl>
#include <backrooms:light.glsl>
#include <backrooms:solids.glsl>
#include <backrooms:casts.glsl>
#include <backrooms:programs.glsl>
#include <backrooms:moves.glsl>
#include <backrooms:signs.glsl>
#include <backrooms:rays.glsl>
#include <backrooms:stuff.glsl>
#include <backrooms:hotel.glsl>
#include <backrooms:cellar.glsl>
#include <backrooms:wear.glsl>
#include <backrooms:material.glsl>
#include <backrooms:fine.glsl>
#include <backrooms:overhead.glsl>
#include <backrooms:clocks.glsl>
#include <backrooms:terminal.glsl>
#include <backrooms:glow.glsl>
#include <backrooms:drawn.glsl>
#include <backrooms:outside.glsl>
#include <backrooms:glass.glsl>
#include <backrooms:lift.glsl>

// Where the furniture's pictures are, the same as in tools/patches.calx: all below the last, what's below the third in the
// left two thirds, and to the right first what's glossy and then what gives light. Some more that's glossy is at the bottom.
const vec2 SHINY = vec2(2464.0, 2000.0);
const float LIT = 2264.0;
const float MORE_THINGS = 2688.0;
const vec2 SHINY_TOO = vec2(1648.0, 3584.0);

// A lit lamp is the only thing whose red is all the way up, which is how the camcorder knows it.

// Where what one sees is seen from, which sways as one walks. Places are counted from where it would be without that. It matters for what's
// seen in something or through it from close by.
vec3 seen_from = vec3(0.0);

// What a side of furniture is of, as matter.glsl has it.
vec4 matter = vec4(0.0);

// How far it is from a floor to what it shows, or 0 if it shows nothing.
float in_floor = 0.0;

#if defined(ALPHA_CUTOUT) && !defined(ROOMS_ONLY) && !defined(THINGS)
// What a wet floor shows of a piece of furniture is drawn in two goes: first the piece, and then the floor before it, with that in place of
// what it would show. So the second is the same as the floor around it.
#define IN_FLOORS
const int AS_IT_IS = 0;
const int SHOWN = 1;
const int SHOWS = 2;
int go = AS_IT_IS;
// What came of the first
vec3 shown_there = vec3(0.0);
#endif

#ifdef THINGS
// How much further off a place is than what shows it, for the mirror in a car.
float further_in = 0.0;
#endif

// `p` is the place, from the block `base` on the carpet; `eye` the same place from the camera. `lit` is how much light a corner
// of furniture gets, and `sets` which furniture stands around here. `px` and `py` are how `eye` changes a pixel over and a pixel
// up, `tx` and `ty` how `texcoord` does. They have to be taken before anything branches, or they're nonsense along the edges
// of blocks.
vec3 draw_level(sampler2D atlas, ivec2 corner, vec2 texcoord, vec3 p, ivec2 base, vec3 eye, float lit, int sets, vec3 px, vec3 py, vec2 tx, vec2 ty, Now now) {
    vec3 lamp_color = vec3(0.0);
    float glows = 0.0;

    vec3 n = cross(px, py);
    vec3 facing = normalize(n + 1e-12) * (dot(n, eye) > 0.0 ? -1.0 : 1.0);
    vec3 an = abs(n);
    n = an.x > an.y && an.x > an.z ? vec3(1.0, 0.0, 0.0) : an.y > an.z ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0);
    n *= dot(n, eye) > 0.0 ? -1.0 : 1.0;

    vec2 texel = texcoord * vec2(textureSize(atlas, 0)) - vec2(corner);
    ivec2 part = ivec2(floor(texel / 512.0));
    vec3 out_ = p + n * 0.012;
    ivec2 cell = ivec2(floor(out_.xz));
    vec2 inside = out_.xz - vec2(cell);
    float dist = length(eye - seen_from);
    vec3 way = (eye - seen_from) / max(dist, 1e-4);
    // to where this piece is on the sheet; what's just outside a piece is the same there as in the world
    ivec2 to = to_sheet(base + cell) + base;
    ivec2 spot = cell + to;
    vec2 on = p.xz + vec2(to);

    // ---- light

#if defined(THINGS)
    // it's that, or something small of the rooms. Those themselves aren't among it
    bool furniture = texel.y >= SHINY.y;
    const bool rooms = false;
#elif defined(IN_FLOORS)
    // its pictures are see-through, so the game draws it by itself, with a program that's this one without the rest
    bool furniture = go != SHOWS;
    const bool rooms = true;
#else
    const bool furniture = false;
    const bool rooms = true;
#endif
    // what's a thing itself has some shade of its own already
    bool own = furniture || part == ivec2(0, 1);
    vec3 shone;
    Beam beam = glow(atlas, corner, own ? p + facing * 0.03 : out_, own ? facing : n, base, cell, dist < 40.0 ? sets : 0, now.on.x, dist, shone, now);
    vec3 light;
    bool under = n.y < -0.5;
    bool over = n.y > 0.5;
    vec2 lean = vec2(0.0);
    float corner_dark = 1.0;
    // how far the nearest wall is from the floor or the ceiling, up to a block
    float away = 1.0;
    // the furniture takes its shade with it where it gets too small to see
    float shade = smoothstep(26.0, 18.0, dist);
    if (furniture) {
        light = furniture_light(atlas, corner, on, p, facing, lit, now);
    } else if (under || over) {
        light = flat_light(atlas, corner, on, under, now);
        float e = 0.12;
        float lx = flat_light(atlas, corner, on + vec2(e, 0.0), under, now).r;
        float lz = flat_light(atlas, corner, on + vec2(0.0, e), under, now).r;
        lean = vec2(lx - light.r, lz - light.r) / max(light.r, 0.02) / e;
        // where the walls stand
        float near = 1.0;
        if (is_wall(atlas, corner, spot + ivec2(1, 0))) near = min(near, 1.0 - inside.x);
        if (is_wall(atlas, corner, spot - ivec2(1, 0))) near = min(near, inside.x);
        float nearz = 1.0;
        if (is_wall(atlas, corner, spot + ivec2(0, 1))) nearz = min(nearz, 1.0 - inside.y);
        if (is_wall(atlas, corner, spot - ivec2(0, 1))) nearz = min(nearz, inside.y);
        corner_dark = (1.0 - 0.34 * exp(-near * 15.0)) * (1.0 - 0.34 * exp(-nearz * 15.0));
        // and the softer shade further out, around their corners too
        for (int k = -1; k <= 1; k++) {
            for (int i = -1; i <= 1; i++) {
                if ((i != 0 || k != 0) && is_wall(atlas, corner, spot + ivec2(i, k))) {
                    vec2 d = max(max(vec2(float(i), float(k)) - inside, inside - vec2(float(i + 1), float(k + 1))), 0.0);
                    away = min(away, length(d));
                }
            }
        }
        corner_dark *= 1.0 - 0.26 * exp(-away * 4.6);
    } else {
        int side = n.x < -0.5 ? 0 : n.x > 0.5 ? 1 : n.z < -0.5 ? 2 : 3;
        ivec3 slot = plan(atlas, corner, spot, side);
        int number = slot.r + slot.g * 256 - 1;
        float along = side < 2 ? inside.y : inside.x;
        float down = clamp(TOP - p.y, 0.0, TOP);
        if (number >= 0) {
            light = unpack_light(smooth_light(atlas, wall_tile(corner, number, along, down)), now);
        } else {
            light = mix(flat_light(atlas, corner, out_.xz + vec2(to), true, now), flat_light(atlas, corner, out_.xz + vec2(to), false, now), clamp(down / TOP, 0.0, 1.0));
        }
        ivec2 go = side < 2 ? ivec2(0, 1) : ivec2(1, 0);
        float near = 1.0;
        if (is_wall(atlas, corner, spot + go)) near = min(near, 1.0 - along);
        if (is_wall(atlas, corner, spot - go)) near = min(near, along);
        corner_dark = (1.0 - 0.30 * exp(-near * 13.0)) * (1.0 - 0.30 * exp(-down * 16.0));
        corner_dark *= (1.0 - 0.18 * exp(-near * 4.0)) * (1.0 - 0.18 * exp(-down * 3.6)) * (1.0 - 0.24 * exp(-max(p.y, 0.0) * 3.4));
    }

    Lamps lamps = lamps_by(atlas, corner, own ? p + facing * 0.03 : p + n * 0.002, base, cell, now);
    // what it'd be with nothing in the way, and how much of that is left
    vec3 whole = light;
    float kept = 1.0;
    if (shade > 0.0 && p.y < TOP - 0.01) {
        vec2 keeps = shaded(atlas, corner, own ? p + facing * 0.03 : p + n * 0.002, own ? facing : n, base, cell, sets, light.r, own, beam, lamps, now);
        kept = mix(1.0, keeps.x, shade * (own ? 0.7 : 1.0));
        light *= kept;
        beam.light *= mix(1.0, keeps.y, shade);
    }

    // some rooms have been left longer than others
    float left = left_long(stain(atlas, corner, p.xz / 60.0 + vec2(0.37, 0.11)).r);

    // Along a wall, to the right as one looks at it, and which wall it is
    vec3 right = n.x > 0.5 ? vec3(0.0, 0.0, -1.0) : n.x < -0.5 ? vec3(0.0, 0.0, 1.0) : n.z > 0.5 ? vec3(1.0, 0.0, 0.0) : vec3(-1.0, 0.0, 0.0);
    float u = dot(p, right);
    // how far one sees along it for each block one'd see into it: to the right and down, or east and south
    vec2 slant = (over ? way.xz : vec2(dot(way, right), -way.y)) / max(-dot(way, n), 0.05);
    vec2 gx = vec2(dot(px, right), -px.y);
    vec2 gy = vec2(dot(py, right), -py.y);
    float strip = floor(u);
    float plane = floor((abs(n.x) > 0.5 ? p.x + n.x * 3.0 : p.z + 31.0 + n.z * 3.0) + 0.5);
    // Where an area begins, what it's made of comes out from under the paper and the carpet, which are torn there. `past` is how
    // far beyond that edge it is, and under 0 on this side of it
    float other = now.other;
    float when = under ? 0.45 + 0.1 * hash(vec2(lamp_of(cell)) + 77.0) : 0.30 + 0.4 * hash(vec2(strip, plane) + 77.0);
    if (over || part == ivec2(0, 0)) {
        when = torn(atlas, corner, p, over, u, plane, when, other);
    }
    float past = other - when;
    bool tiled = now.area.z > when;
    bool ward = now.area.w > when;
    bool hotel = now.hotel > when;
    bool cellar = now.cellar > when;

    // ---- what it's made of

    Look look;
    look.color = vec3(0.5);
    look.bump = 1.0;
    look.n = facing;
    look.gloss = 0.0;
    look.rough = 0.1;
    vec3 gleam = vec3(0.0);
    float shine = 0.0;
    Matter of = Matter(1.0, 0.0, 0.0);
    if (rooms && part == ivec2(0, 0)) {
        float wide = max(length(gx), length(gy));
        if (tiled) {
            // white, with a dark row as high as one's hip, and others under the ceiling
            float row = floor(p.y * 8.0);
            vec3 tone = row == 8.0 || row == 22.0 ? vec3(0.055, 0.190, 0.185) : vec3(0.68, 0.72, 0.66);
            look = glazed(atlas, corner, vec2(u, -p.y), wide, tone, left, n, right, vec3(0.0, -1.0, 0.0), slant);
        } else if (ward) {
            look = painted(atlas, corner, u, p.y, gx, gy, plane, left, n, right);
            of = Matter(0.55, 0.04, 0.0);
        } else if (hotel) {
            look = papered_red(atlas, corner, u, p.y, gx, gy, plane, left, n, right);
            // the gold on it shines, and the red is dull
            of = p.y > 1.03 && p.y < 2.88 ? Matter(mix(0.66, 0.40, look.gloss / 0.16), mix(0.022, 0.12, look.gloss / 0.16), look.gloss / 0.16) : Matter(0.40, 0.04, 0.0);
        } else if (cellar) {
            of = Matter(0.60, 0.035, 0.0);
            look = formed(atlas, corner, u, p.y, gx, gy, plane, int(hash(floor(p.xz / 40.0) + 3.0) * 4.0), left, n, right);
        } else {
            look = papered(atlas, corner, u, p.y, gx, gy, plane, strip, left, now.area.y, n, right);
            worn(atlas, corner, look, u, p.y, max(max(length(gx), length(gy)), 0.0005), plane, left, now.area.y, spot, inside, n, right);
            shine = 0.02;
            of = Matter(0.50, 0.04, 0.0);
        }
        if (other > 0.0) {
            look.color *= past > 0.0 ? 1.0 - 0.6 * exp(-past * 28.0) : 1.0;
            // glue that stayed on it, and the back of the paper where it tore
            look.color = past > 0.0 ? mostly(look.color, vec3(0.80, 0.70, 0.46), exp(-past * 7.0) * 0.8) : mix(look.color, vec3(0.62, 0.57, 0.42), smoothstep(-0.030 - wide, -0.012, past));
            look.gloss *= past > 0.0 ? 1.0 - exp(-past * 14.0) : 1.0;
        }
        corner_dark *= 1.0 - 0.35 * exp(-max(p.y - 0.09, 0.0) * 26.0);
    } else if (rooms && part == ivec2(2, 0)) {
        // The floor
        vec2 fx = px.xz;
        vec2 fy = py.xz;
        vec3 mid = stain(atlas, corner, p.zx / 6.0);
        if (tiled) {
            look = flooded(atlas, corner, p.xz, eye.xz, max(length(fx), length(fy)), left, n, slant, now);
        } else if (ward) {
            look = vinyl(atlas, corner, p.xz, fx, fy, left);
        } else if (hotel) {
            look = patterned(atlas, corner, p.xz, fx, fy, away, lean, left);
        } else if (cellar) {
            look = poured(atlas, corner, p.xz, eye.xz, fx, fy, away, now.cellar, now.time, left);
        } else {
            look = carpeted(atlas, corner, p.xz, eye.xz, fx, fy, lean, left, now, shine);
        }
        if (other > 0.0) {
            // the carpet's cut edge, and the shade of it
            look.color = past > 0.0 ? look.color * (1.0 - 0.65 * exp(-past * 22.0)) : mostly(look.color, vec3(0.50, 0.42, 0.30), smoothstep(-0.045, -0.008, past) * 0.8);
        }
        // what came down is still in the carpet
        float middle = length(inside - 0.5);
        if ((plan(atlas, corner, spot, 0).b & 128) != 0 && hole_at(base + cell)) {
            look.color = mix(look.color, vec3(0.50, 0.46, 0.35), 0.35 * smoothstep(0.50, 0.95, mid.b * 0.4 + (0.70 - middle) * 0.9));
        }
    } else if (furniture) {
        vec3 as_is = graded(atlas, texcoord, tx, ty).rgb;
        look.color = to_linear(as_is);
        float edge = pow(1.0 - abs(dot(way, facing)), 5.0);
        float wide = max(length(tx), length(ty)) * float(textureSize(atlas, 0).x);
        if (matter.y > 0.0) {
            of = Matter(matter.x, matter.y, matter.z);
            look.n = embossed(atlas, texcoord, tx, ty, px, py, facing, as_is, matter.w, wide);
        }
        // which of all those there are
        float one = hash(vec2(lamp_of(cell)) + 101.0);
        if (within(texel, CLOCK)) {
            look.color = clock_hands(look.color, (texel - CLOCK.xy) / CLOCK.zw * 2.0 - 1.0, 2.0 * wide / CLOCK.z, one, now.time);
        }
        // Where a ray goes that has to find what's there, how blurred that is, and how much of it one sees. All of those there can be are
        // followed in one place, as each more of them would take the graphics card's time from everything else too
        vec3 ray_at = p + facing * 0.004;
        vec3 ray_way = reflect(way, facing);
        float ray_rough = 0.0;
        vec3 ray_seen = vec3(0.0);
        if (texel.x > SHINY.x && texel.y > LIT && texel.y < MORE_THINGS) {
            // a window or a sign with a lamp in it, or a screen that's on
            vec3 around = light;
            light = vec3(1.25, 1.2, 1.08);
            if (within(texel, SCREEN_ON)) {
                look.color = vec3(0.0);
                Glass glass = Glass((texel - SCREEN_ON.xy) / SCREEN_ON.zw, wide / SCREEN_ON.z, p, base, p - eye, facing, one);
                gleam = screen(atlas, corner, glass, now);
                gleam += mirrored(atlas, corner, p, base, reflect(way, facing), now) * (0.030 + 0.6 * edge) * min(lit * 1.6 + 0.1, 1.0);
            } else if (within(texel, PANE)) {
                look.color = vec3(0.0);
                vec3 room = mirrored(atlas, corner, p, base, reflect(way, facing), now) * (0.030 + 0.6 * edge);
                gleam = through_window(atlas, corner, p, way, floor(facing.xz + 0.5), dist, max(length(px), length(py)), around + camera_lamp(eye, facing, now), room, now);
            } else if (within(texel, LIFT)) {
                // Which one it is, and about where on it. The rest is in where it is in the world, which the light hidden in the texture
                // coordinates doesn't blur
                look.color = vec3(0.0);
                vec2 q = (texel - LIFT.xy) / LIFT.zw * vec2(5.0, 1.0);
                vec2 ahead = floor(facing.xz + 0.5);
                vec2 side = vec2(ahead.y, -ahead.x);
                float along = dot(p.xz, side);
                float middle = floor(along - (fract(q.x) - 0.5) * 2.11 + 0.5);
                float grain = max(length(px), length(py));
                float which = hash(vec2(lamp_of(base + ivec2(floor(side * middle + ahead * floor(dot(p.xz, ahead) + 0.5))))) + 63.0);
                float further;
                vec3 way_ = vec3(dot(way.xz, side), way.y, -dot(way.xz, ahead));
                gleam = lift_front(atlas, corner, int(q.x), along - middle, p.y, way_, grain, grain / max(dist, 0.3), around + camera_lamp(eye, facing, now), which, now, ray_seen, further);
                ray_at += vec3(side * way_.x, way_.y).xzy * further / max(way_.z, 0.02);
                ray_rough = further > 0.0 ? 0.004 : 0.05;
            } else if (within(texel, CAR_WALLS)) {
                look.color = vec3(0.0);
                vec2 q = (texel - CAR_WALLS.xy) / CAR_WALLS.zw * vec2(5.0, 7.0);
                int part_ = int(q.y);
                // what's behind the mirror, which terrain.vsh put there, and made this much bigger
                bool mirrored_ = part_ == 6;
                // which way its door is: its walls say so themselves, and for the floor and the ceiling it's in how the texture lies
                vec3 over_ = (px * ty.y - py * tx.y) * sign(tx.x * ty.y - tx.y * ty.x);
                vec2 side = part_ == 4 || part_ == 5 ? (abs(over_.x) > abs(over_.z) ? vec2(sign(over_.x), 0.0) : vec2(0.0, sign(over_.z))) : floor(facing.xz + 0.5);
                side = part_ == 0 || mirrored_ ? vec2(side.y, -side.x) : part_ == 1 ? vec2(-side.y, side.x) : part_ == 3 ? -side : side;
                vec2 ahead = vec2(-side.y, side.x);
                vec2 f = (fract(q) - 0.5) / 0.8;
                if (mirrored_) {
                    // what moves has its picture on whole pixels, from the second of 16 to the fifteenth
                    f.x = (fract(q.x) * 16.0 - 8.375) / 13.0 * MIRROR_WIDER;
                }
                float along = dot(p.xz, side);
                float to_door = -dot(p.xz, ahead);
                float u = part_ == 2 ? -CAR.x : part_ == 3 ? CAR.x : along - floor(along - (part_ == 1 ? -f.x : f.x) * 2.0 * CAR.x + 0.5);
                float mid = 0.5 * (CAR.z + CAR_DOOR);
                float half_ = 0.5 * (CAR.z - CAR_DOOR);
                float in_ = part_ == 0 ? CAR.z : part_ == 1 ? CAR_DOOR : mirrored_ ? BEHIND : to_door - floor(to_door - mid - 2.0 * half_ * (part_ == 2 ? f.x : part_ == 3 ? -f.x : part_ == 4 ? -f.y : f.y) + 0.5);
                vec3 way_ = vec3(dot(way.xz, side), way.y, -dot(way.xz, ahead));
                float which = hash(vec2(lamp_of(base + ivec2(floor(side * (along - u) - ahead * (to_door - in_) + 0.5)))) + 63.0);
                vec3 there = vec3(u, p.y - CAR_UP, in_);
                vec3 seen = vec3(1.0);
                if (mirrored_) {
                    // from where one looks through the glass, back into the car
                    there -= way_ * ((BEHIND - CAR.z) / max(way_.z, 0.02));
                    way_.z = -way_.z;
                    vec4 at = car_meets(there - vec3(0.0, 0.0, 0.001), way_);
                    there = at.xyz;
                    part_ = int(at.w);
                    seen = GLASS_TINT;
                } else if (part_ == 0 && in_glass(there.xy) > 0.0 && worn_off(there.xy, stain(atlas, corner, there.xy * 0.55 + 0.3).g) < 0.5) {
#ifdef THINGS
                    // there's no hole in it, so this goes on behind it
                    further_in = 4.0;
                    way_.z = -way_.z;
                    vec4 at = car_meets(there - vec3(0.0, 0.0, 0.001), way_);
                    there = at.xyz;
                    part_ = int(at.w);
                    seen = GLASS_TINT;
#else
                    discard;
#endif
                }
                bool through;
                gleam = in_the_car(atlas, corner, int(q.x), part_, there, way_, max(length(px), length(py)), which, now, through) * seen;
                if (through) {
                    ray_at = p + vec3(side * (there.x - u) - ahead * (there.z - in_), there.y - p.y).xzy;
                    ray_way = vec3(side * way_.x - ahead * way_.z, way_.y).xzy;
                    ray_at += ray_way * ((CAR_DOOR + 0.01) / max(-way_.z, 0.02));
                    ray_seen = seen;
                }
            } else if (within(texel, FIRE)) {
                look.color = burning(atlas, corner, (texel - FIRE.xy) / FIRE.zw, one, now.time);
            } else if (within(texel, SHADE) || within(texel, BULB)) {
                light = vec3(1.30, 1.22, 1.10) * mix(0.10 + 0.4 * lit, 1.0, still_on(lamp_of(cell), now.dark, now.time));
            } else if (within(texel, LENS)) {
                // one of the two on a sign, which hangs on the block behind it
                vec2 ahead = abs(facing.x) > abs(facing.z) ? vec2(sign(facing.x), 0.0) : vec2(0.0, sign(facing.z));
                vec2 on_wall = p.xz - ahead * 0.4;
                vec2 its = battery(ivec2(floor(on_wall)), now);
                float much = dot(fract(on_wall) - 0.5, vec2(ahead.y, -ahead.x)) < 0.0 ? its.x : its.y;
                light = around;
                gleam = COLD * much * (1.6 + 5.0 * look.color.r);
            } else if (within(texel, LED)) {
                light = vec3(1.6) * (0.25 + 0.75 * step(0.5, fract(now.time * 0.5 + one)));
            } else if (within(texel, SKY)) {
                light = vec3(1.7);
            } else if (!within(texel, EXIT)) {
                // the machines are on the same wires as the lamps. The signs have batteries
                light *= mix(1.0, 0.94 + 0.06 * sin(now.time * 40.0 + one * 60.0), step(0.6, one)) * still_on(lamp_of(cell), now.dark, now.time);
            }
        } else if (within(texel, MIRROR)) {
            // old glass: what's in front of it, less where the silver has gone, which is mostly at its edges
            vec2 q = (texel - MIRROR.xy) / MIRROR.zw;
            float gone = silver_gone(q, stain(atlas, corner, q * 0.55 + one * 7.0).g);
            float film = stain(atlas, corner, q * 0.21 + one * 3.0).r;
            ray_rough = 0.004 + 0.02 * film;
            ray_seen = vec3(0.84, 0.91, 0.87) * (1.0 - 0.88 * gone) * (0.72 + 0.28 * film);
            look.color = mix(vec3(0.030, 0.034, 0.030), vec3(0.050, 0.042, 0.028), gone);
        } else if (texel.x > SHINY.x && texel.y < LIT || texel.y > SHINY_TOO.y && texel.x < SHINY_TOO.x) {
            gleam = mirrored(atlas, corner, p, base, reflect(way, facing), now) * min(lit * 1.6 + 0.1, 1.0);
            bool plate = within(texel, NUMBER);
            if (plate || within(texel, BRASS) || within(texel, CHROME)) {
                // metal is what it shows, in its own colour
                bool gold = plate || within(texel, BRASS);
                vec3 tint = look.color / max(max(look.color.r, look.color.g), 0.05);
                gleam *= mix(tint * tint, vec3(1.0), 0.3 * edge) * (plate ? 0.6 : 0.85) * (0.70 + 0.6 * max(look.color.r, look.color.g));
                // it's darker around where one never wipes it
                float dull = stain(atlas, corner, texel / 90.0 + p.xz * 0.13 + p.y * 0.21).g;
                look.color *= gold ? 0.20 + 0.30 * dull : 0.55;
                gleam *= gold ? 1.25 - 0.7 * dull : 1.0;
                if (plate) {
                    vec3 was = look.color;
                    look.color = room_number(atlas, corner, was, (texel - NUMBER.xy) / NUMBER.zw, one, wide / NUMBER.z);
                    gleam *= clamp(look.color.r / max(was.r, 0.001), 0.1, 1.0);
                }
            } else {
                gleam *= 0.045 + 0.7 * edge;
            }
            if (within(texel, TUBE)) {
                gleam += television((texel - TUBE.xy) / TUBE.zw, wide / TUBE.z, one, now);
            } else if (within(texel, PAINTING)) {
                look.color = painting(atlas, corner, (texel - PAINTING.xy) / PAINTING.zw, one, wide / PAINTING.z, now.time);
            } else if (within(texel, PENDULUM)) {
                look.color = pendulum((texel - PENDULUM.xy) / PENDULUM.zw, one, wide / PENDULUM.z, now.time);
            }
        } else {
            gleam = light * edge * (of.shows > 0.0 ? 0.04 : 0.10);
            vec2 q = (texel - XRAY.xy) / XRAY.zw;
            if (all(greaterThan(q, vec2(0.035, 0.10))) && all(lessThan(q, vec2(0.965, 0.895)))) {
                // the light behind the films, a tube that has seen better days in some
                float tube = q.x < 0.5 || one > 0.35 ? 1.0 : 0.10 + 0.5 * step(0.72, hash(vec2(floor(now.time * 11.0), one)));
                light = mix(light * 0.5, vec3(1.22, 1.30, 1.30) * tube, still_on(lamp_of(cell), now.dark, now.time));
            }
        }
        if (ray_seen.r > 0.0) {
            vec3 faces;
            vec4 back = traced(atlas, corner, ray_at, base, eye, ray_way, ray_rough, now, faces);
            float grain = max(length(px), length(py)) * (1.0 + back.a / max(dist, 0.05)) + ray_rough * back.a * 0.5;
            gleam += back.rgb * (faces == vec3(0.0) ? vec3(1.0) : fine_print(atlas, corner, ray_at + ray_way * back.a, faces, ray_way, grain, now)) * ray_seen;
        }
    } else if (part == ivec2(0, 1) && p.y < 1.0) {
        // a tile that came down
        look.color = to_linear(graded(atlas, texcoord, tx, ty).rgb) * (over ? 0.58 : 0.36);
        look.color = mostly(look.color, vec3(0.80, 0.70, 0.52), smoothstep(0.4, 0.7, stain(atlas, corner, texel / 512.0 * 0.7).g));
    } else if (rooms && part == ivec2(0, 1) && (hotel || cellar)) {
        float wide = max(length(px.xz), length(py.xz));
        vec4 made = hotel ? pressed(atlas, corner, p.xz, wide, lean, left) : slab(atlas, corner, p.xz, wide, lean, left);
        look.color = made.rgb;
        look.bump = made.a;
    } else if (rooms && part == ivec2(0, 1)) {
        vec4 made = hung(atlas, corner, p.xz, px.xz, py.xz, lean, left, now);
        look.color = made.rgb;
        look.bump = made.a;
    } else {
        // Lamps, vents, sockets and skirting have their own places in the texture
        look.color = to_linear(graded(atlas, texcoord, tx, ty).rgb);
        vec2 in_part = texel - vec2(1024.0, 512.0);
        if (rooms && in_part.x < 240.0 && in_part.y < 480.0 && (hotel || cellar)) {
            float much = lamp_on(plan(atlas, corner, ivec2(floor(on)), 0).b & 15, lamp_of(ivec2(floor(p.xz))), now);
            float age = hash(floor(p.xz) + 3.0);
            float wide = max(length(tx), length(ty)) * float(textureSize(atlas, 0).x);
            vec2 q = in_part - vec2(120.0, 240.0);
            float glass;
            if (hotel) {
                // a long dome of frosted glass in a ring of brass
                float out_of = (length(q / vec2(84.0, 204.0)) - 1.0) * 100.0;
                glass = cover(-out_of, wide * 1.4);
                look.color = mix(pressed(atlas, corner, p.xz, wide / 480.0, lean, left).rgb, vec3(0.42, 0.25, 0.07) * (0.7 + 0.5 * sin(out_of * 0.7)), cover(14.0 - out_of, wide * 1.4));
                lamp_color = vec3(1.0, 0.86 - 0.05 * age, 0.60 - 0.10 * age) * vec3(1.0, vec2(1.0 - 0.16 * smoothstep(-55.0, 0.0, out_of)));
                light = light * 0.8 + much * vec3(1.6, 1.05, 0.55) * exp(-max(out_of, 0.0) * 0.03);
            } else {
                // two tubes under a tray of white tin
                float off = min(abs(q.x - 48.0), abs(q.x + 48.0));
                glass = cover(12.0 - off, wide) * cover(198.0 - abs(q.y), wide);
                glass = max(glass, step(14.0, wide));
                float cap = cover(15.0 - off, wide) * cover(214.0 - abs(q.y), wide) * (1.0 - cover(198.0 - abs(q.y), wide));
                look.color = mix(vec3(0.62, 0.64, 0.60) * (0.75 + 0.25 * cover(104.0 - abs(q.x), wide)), vec3(0.10), cap);
                lamp_color = vec3(1.0, 1.0, 0.97) * vec3(1.0, vec2(1.0 - 0.20 * smoothstep(120.0, 198.0, abs(q.y)) * age));
                light = light + much * vec3(1.5, 1.7, 1.7) * (0.5 + 1.4 * exp(-max(off - 12.0, 0.0) * 0.045));
            }
            glows = step(0.5, glass) * step(0.6, much);
            if (glows < 0.5) {
                look.color = mix(look.color, vec3(0.60, 0.56, 0.47) * (0.4 + much), glass);
            }
            corner_dark = 1.0;
        } else if (rooms && in_part.x < 240.0 && in_part.y < 480.0) {
            float much = lamp_on(plan(atlas, corner, ivec2(floor(on)), 0).b & 15, lamp_of(ivec2(floor(p.xz))), now);
            float edge = min(min(in_part.x, 240.0 - in_part.x), min(in_part.y, 480.0 - in_part.y));
            // from far off the frame can't be told from the glass
            float blur = min(0.5 * max(length(tx), length(ty)) * float(textureSize(atlas, 0).x), 14.0);
            float glass = smoothstep(15.0 - blur, 18.0 - blur, edge);
            // tubes age, and not all alike
            float age = hash(floor(p.xz) + 3.0);
            vec3 white = mix(vec3(1.0, 0.965, 0.80), vec3(1.0, 0.92, 0.66), age * age);
            float cold = 0.7 * max(now.area.z, now.area.w);
            white = mix(white, vec3(0.96, 1.0, 0.98), cold);
            light = mix(light + much * 2.0, light * 0.55 + white * much * (9.0 + 3.0 * age), glass);
            glows = step(0.5, glass) * step(0.6, much);
            lamp_color = vec3(1.0, 1.0 - 0.02 * (1.0 - look.color.g) - 0.015 * age * age, 0.96 - (0.24 * (1.0 - look.color.b) + 0.12 * age * age) * (1.0 - cold));
            corner_dark = 1.0;
        } else if (rooms && p.y > TOP + 0.003) {
            // up in the dark, over the tiles
            if (in_part.y > 400.0 && in_part.x > 360.0) {
                gleam = overhead(atlas, corner, p, eye, base, ivec2(floor(p.xz)), flat_light(atlas, corner, on, false, now) + SPARK * 0.5 * length(now.flash), now);
                look.color = vec3(0.0);
            }
            light = light * exp(-(p.y - TOP) * 7.0) * 0.5;
            float much = lamp_on(plan(atlas, corner, ivec2(floor(on)), 0).b & 15, lamp_of(ivec2(floor(p.xz))), now);
            light += much * vec3(2.4, 2.3, 1.9);
            // from far off a lamp's frame is as bright as the lamp
            glows = step(0.03, max(length(px), length(py))) * step(0.6, much);
            lamp_color = vec3(1.0, 0.98, 0.84);
        } else if (rooms && in_part.y < 40.0 && in_part.x >= 256.0 && p.y < 0.2) {
            // skirting
            if (tiled) {
                look = glazed(atlas, corner, vec2(u, -p.y), max(length(gx), length(gy)), vec3(0.055, 0.190, 0.185), left, n, right, vec3(0.0, -1.0, 0.0), slant);
            } else if (ward) {
                look.color = vec3(0.045, 0.060, 0.050);
                look.gloss = 0.3;
            } else if (hotel) {
                look.color = wood(atlas, corner, vec2(p.y, u), plane);
                look.gloss = 0.4;
                look.rough = 0.06;
            } else if (cellar) {
                look.color = bare(atlas, corner, vec2(u, -p.y), plane * 0.1) * vec3(0.50, 0.48, 0.44);
            } else {
                vec3 mid = stain(atlas, corner, vec2(p.x + p.z, p.y) / 5.0);
                look.color = mostly(look.color, vec3(0.66, 0.58, 0.44), smoothstep(0.35, 0.75, mid.g));
                look.color = mostly(look.color, vec3(0.45, 0.38, 0.27), now.area.y);
            }
            look.color *= mix(0.55, 1.0, smoothstep(0.0, 0.02, p.y));
        }
    }

    // a wall right by a lamp doesn't burn out
    float most = max(light.r, light.g);
    light *= look.bump * (glows > 0.5 ? 1.0 : 1.0 / (1.0 + 0.42 * max(most - 0.75, 0.0)));
    if (under && part == ivec2(0, 1)) {
        light = mix(light, vec3(dot(light, vec3(0.299, 0.587, 0.114))), 0.26) * 1.08;
    }
    if (under) {
        // the ceiling is white where the walls are, and water throws light on it
        look.color = mix(look.color, vec3(dot(look.color, vec3(0.299, 0.587, 0.114))) * vec3(1.02, 1.03, 0.96), 0.8 * max(now.area.z, now.area.w));
        if (tiled) {
            light *= 1.0 + 0.11 * (web(p.xz * 0.5, now.time * 0.8, 0.02) - 1.0) * smoothstep(-0.05, 0.25, depth_at(atlas, corner, p.xz, 0.80 * now.area.z));
        }
    }
    light *= corner_dark;
    vec3 shines = vec3(0.0);
    if (glows < 0.5 && dist < 26.0 && (furniture ? of.shows > 0.0 : !under)) {
        float more = by_lamps(atlas, corner, own ? p + facing * 0.03 : p, base, cell, own ? facing : n, look, of, way, whole, kept, lamps, now, shines);
        light *= mix(1.0, more, smoothstep(26.0, 14.0, dist));
        shines *= corner_dark * smoothstep(26.0, 14.0, dist);
    }
    vec3 torch = camera_lamp(eye, look.n, now);
    vec3 spark = SPARK * max(dot(look.n, now.flash), 0.0);
    if (furniture) {
        // the wire itself
        gleam += SPARK * 6.0 * smoothstep(6.0, 10.0, length(now.flash));
    }
    vec3 c = look.color * (light + (torch + beam.light + shone + spark) * mix(1.0, corner_dark, 0.5)) + gleam + shines;

    if (look.gloss > 0.0) {
        // what's in front of it, in it: most at a slant
        float straight = clamp(-dot(way, look.n), 0.0, 1.0);
        float much = shown_in(straight, look.gloss, look.rough);
        vec3 r = reflect(way, look.n);
        // never into the wall it comes from
        r += n * max(0.004 - dot(r, n), 0.0) * 2.0;
        vec3 faces;
#ifdef IN_FLOORS
        vec4 shows = go == SHOWS ? vec4(shown_there, 1.0) : traced(atlas, corner, out_, base, eye, r, look.rough, now, faces);
#else
        vec4 shows = traced(atlas, corner, out_, base, eye, r, look.rough, now, faces);
#endif
        c = mix(c, shows.rgb * mix(1.0, corner_dark, 0.6), much);
        in_floor = over && look.gloss > 0.25 ? shows.a : 0.0;
        c += torch * look.gloss * 6.0 * pow(straight, 1.0 / (look.rough * look.rough * 4.0 + 0.0008));
    }
    // light off damp carpet, and a little off everything seen from low down
    if (shine > 0.0) {
        float slant = 1.0 - abs(dot(way, n));
        vec3 seen = light;
        if (over) {
            vec3 r = reflect(way, n);
            // that can be in the next piece
            vec2 there = p.xz + r.xz * min((TOP - p.y) / max(r.y, 0.06), 6.0);
            // and behind a wall, which nothing here checks, so a dark room doesn't shine with the light of the one next to it
            seen = min(flat_light(atlas, corner, there + vec2(to_sheet(base + ivec2(floor(there))) + base), true, now), 2.5 * flat_light(atlas, corner, on, true, now));
        }
        c += seen * shine * (0.02 + 0.5 * pow(slant, 5.0)) * 0.55;
    }

#ifdef IN_FLOORS
    if (go == SHOWN) {
        return c;
    }
#endif
    return glows > 0.5 ? lamp_color : min(expose(through_air(c, dist, light.r, now)), vec3(0.98));
}
