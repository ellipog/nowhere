// What the level's surfaces look like in a mirror or through a door. It comes after all of those that draw them.

// A wall, a floor or a ceiling that's seen in one, by something that goes `way`: the very same as in the room itself. A pixel is `wide`
// there, and `me` is where it is from whoever looks.
Look fine_look(sampler2D atlas, ivec2 corner, vec3 at, vec3 n, vec3 way, vec2 me, float wide, Now now) {
    // seen at a slant a pixel is longer that way
    float longer = wide / clamp(abs(dot(way, n)), 0.06, 1.0);
    vec2 along = abs(n.y) > 0.5 ? normalize(way.xz + 1e-5) : vec2(1.0, 0.0);
    vec2 gx = along * longer;
    vec2 gy = vec2(-along.y, along.x) * wide;
    wide = sqrt(wide * longer);
    vec3 right = abs(n.x) > 0.5 ? vec3(0.0, 0.0, -n.x) : vec3(n.z, 0.0, 0.0);
    float u = dot(at, right);
    vec2 slant = (n.y > 0.5 ? way.xz : vec2(dot(way, right), -way.y)) / max(-dot(way, n), 0.05);
    float plane = floor((abs(n.x) > 0.5 ? at.x + n.x * 3.0 : at.z + 31.0 + n.z * 3.0) + 0.5);
    float when = 0.5;
    if (n.y > -0.5) {
        when = torn(atlas, corner, at, n.y > 0.5, u, plane, 0.30 + 0.4 * hash(vec2(floor(u), plane) + 77.0), now.other);
    }
    float past = now.other - when;
    bool hotel = now.hotel > when;
    bool ward = now.area.w > when;
    bool tiled = now.area.z > when;
    bool cellar = now.cellar > when;
    float left = smoothstep(0.46, 0.70, stain(atlas, corner, at.xz / 60.0 + vec2(0.37, 0.11)).r);
    Look look;
    if (n.y < -0.5) {
        vec4 made;
        if (hotel) made = pressed(atlas, corner, at.xz, wide, vec2(0.0), left);
        else if (cellar) made = slab(atlas, corner, at.xz, wide, vec2(0.0), left);
        else made = hung(atlas, corner, at.xz, gx, gy, vec2(0.0), left, now);
        look.color = made.rgb;
        if (tiled || ward) {
            look.color = mix(look.color, vec3(dot(look.color, vec3(0.299, 0.587, 0.114))) * vec3(1.02, 1.03, 0.96), 0.8);
        }
        look.bump = made.a;
        look.n = n;
        look.gloss = 0.0;
        look.rough = 0.1;
        return look;
    }
    if (n.y > 0.5) {
        float shine;
        if (hotel) look = patterned(atlas, corner, at.xz, gx, gy, 1.0, vec2(0.0), left);
        else if (ward) look = vinyl(atlas, corner, at.xz, gx, gy, left);
        else if (tiled) look = flooded(atlas, corner, at.xz, me, wide, left, n, slant, now);
        else if (cellar) look = poured(atlas, corner, at.xz, me, gx, gy, 1.0, now.cellar, now.time, left);
        else look = carpeted(atlas, corner, at.xz, me, gx, gy, vec2(0.0), left, now, shine);
        if (now.other > 0.0) {
            // the carpet's cut edge, and the shade of it
            look.color = past > 0.0 ? look.color * (1.0 - 0.65 * exp(-past * 22.0)) : mostly(look.color, vec3(0.50, 0.42, 0.30), smoothstep(-0.045, -0.008, past) * 0.8);
        }
        return look;
    }
    float row = floor(at.y * 8.0);
    if (hotel) look = papered_red(atlas, corner, u, at.y, gx, gy, plane, left, n, right);
    else if (ward) look = painted(atlas, corner, u, at.y, gx, gy, plane, left, n, right);
    else if (tiled) look = glazed(atlas, corner, vec2(u, -at.y), wide, row == 8.0 || row == 22.0 ? vec3(0.055, 0.190, 0.185) : vec3(0.68, 0.72, 0.66), left, n, right, vec3(0.0, -1.0, 0.0), slant);
    else if (cellar) look = formed(atlas, corner, u, at.y, gx, gy, plane, int(hash(floor(at.xz / 40.0) + 3.0) * 4.0), left, n, right);
    else {
        look = papered(atlas, corner, u, at.y, gx, gy, plane, floor(u), left, now.area.y, n, right);
        if (at.y < 0.09) {
            // the skirting
            look.color = mostly(vec3(0.40, 0.33, 0.19), vec3(0.45, 0.38, 0.27), now.area.y);
        }
    }
    if (now.other > 0.0) {
        // glue that stayed on it, and the back of the paper where it tore
        look.color = past > 0.0 ? mostly(look.color, vec3(0.80, 0.70, 0.46), exp(-past * 7.0) * 0.8) : mix(look.color, vec3(0.62, 0.57, 0.42), smoothstep(-0.030 - wide, -0.012, past));
        look.gloss *= past > 0.0 ? 1.0 - exp(-past * 14.0) : 1.0;
    }
    return look;
}

// The same next to the plain colour a ray came back with.
vec3 next_to_plain(Look look, vec3 at, vec3 n, Now now) {
    return look.color * look.bump / (n.y > 0.5 ? floor_seen(now) : n.y < -0.5 ? mix(CEILING, CONCRETE, now.cellar) : wall_seen(at.y, now));
}

vec3 fine_print(sampler2D atlas, ivec2 corner, vec3 at, vec3 n, vec3 way, float wide, Now now) {
    return next_to_plain(fine_look(atlas, corner, at, n, way, vec2(9.0), wide, now), at, n, now);
}
