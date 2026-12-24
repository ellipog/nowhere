// What the level's surfaces look like in a mirror or through a lift's doors. It comes after all of those that draw them.

// What's on a wall, a floor or a ceiling that's seen in a mirror or through a door, times its colour. A pixel is `wide` there.
vec3 fine_print(sampler2D atlas, ivec2 corner, vec3 at, vec3 n, float wide, Now now) {
    vec2 q = abs(n.y) > 0.5 ? at.xz : vec2(abs(n.x) > 0.5 ? -at.z * n.x : at.x * n.z, -at.y);
    vec3 big = stain(atlas, corner, q / 5.0 + n.xz * 0.37 + n.y * 0.61);
    float c = 0.88 + 0.24 * big.g;
    bool hotel = now.hotel > 0.5;
    bool ward = now.area.w > 0.5;
    bool tiled = now.area.z > 0.5;
    bool cellar = now.cellar > 0.5;
    if ((hotel || ward || tiled || cellar) && (n.y > -0.5 || hotel || cellar)) {
        // the very same as in the room itself, next to the plain colour the ray came back with
        float left = smoothstep(0.46, 0.70, stain(atlas, corner, at.xz / 60.0 + vec2(0.37, 0.11)).r);
        vec2 gx = vec2(wide, 0.0);
        vec2 gy = vec2(0.0, wide);
        Look look;
        if (n.y < -0.5) {
            vec4 made = hotel ? pressed(atlas, corner, at.xz, wide, vec2(0.0), left) : slab(atlas, corner, at.xz, wide, vec2(0.0), left);
            return made.rgb * made.a / (hotel ? CEILING : CONCRETE);
        }
        if (n.y > 0.5) {
            if (hotel) look = patterned(atlas, corner, at.xz, gx, gy, 1.0, vec2(0.0), left);
            else if (ward) look = vinyl(atlas, corner, at.xz, gx, gy, left);
            else if (tiled) look = glazed(atlas, corner, at.xz, wide, vec3(0.46, 0.54, 0.50), left, n, vec3(1.0, 0.0, 0.0), vec3(0.0, 0.0, 1.0));
            else look = poured(atlas, corner, at.xz, at.xz, gx, gy, 1.0, now.cellar, now.time, left);
            return look.color * look.bump / floor_seen(now);
        }
        vec3 right = abs(n.x) > 0.5 ? vec3(0.0, 0.0, -n.x) : vec3(n.z, 0.0, 0.0);
        float plane = floor((abs(n.x) > 0.5 ? at.x + n.x * 3.0 : at.z + 31.0 + n.z * 3.0) + 0.5);
        float row = floor(at.y * 8.0);
        if (hotel) look = papered_red(atlas, corner, q.x, at.y, gx, gy, plane, left, n, right);
        else if (ward) look = painted(atlas, corner, q.x, at.y, gx, gy, plane, left, n, right);
        else if (tiled) look = glazed(atlas, corner, q, wide, row == 8.0 || row == 22.0 ? vec3(0.055, 0.190, 0.185) : vec3(0.68, 0.72, 0.66), left, n, right, vec3(0.0, -1.0, 0.0));
        else look = formed(atlas, corner, q.x, at.y, gx, gy, plane, int(hash(floor(at.xz / 40.0) + 3.0) * 4.0), left, n, right);
        return look.color * look.bump / wall_seen(at.y, now);
    }
    if (n.y < -0.5) {
        vec2 bar = vec2(0.25 - 0.5 * abs(fract(q.x * 2.0) - 0.5), 0.5 - abs(fract(q.y) - 0.5));
        return vec3(c * (1.0 + 0.25 * max(line_cover(bar.x, 0.016, wide), line_cover(bar.y, 0.016, wide))));
    }
    vec3 mean = n.y > 0.5 ? vec3(155.0, 138.0, 83.0) : vec3(214.0, 190.0, 116.0);
    vec3 has = to_linear(surface(atlas, corner, vec2(n.y > 0.5 ? 2.0 : 0.0, 0.0), q, vec2(wide, 0.0), vec2(0.0, wide), mean, 0.03)) / to_linear(mean / 255.0);
    // the skirting is wood
    return c * (n.y < 0.5 && at.y < 0.09 ? vec3(1.15, 1.25, 1.9) : has);
}
