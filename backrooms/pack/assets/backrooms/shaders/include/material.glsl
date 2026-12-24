// How the lamps fall on what isn't flat or shines. The light in the texture says how bright a place is but not from where, so that comes from
// the four lamps each block gets the most from. It comes after stuff.glsl.

// What a surface is besides its colour: how rough it is, how much it shows of what's straight ahead, and how much of a metal it is, whose
// colour that has too.
struct Matter {
    float rough;
    float shows;
    float metal;
};

// The same place with the bumps of a picture on it, `lean` as that has it: to the right, down, and how high it is. `much` makes more of them.
vec3 leaning(vec3 n, vec3 right, vec3 down, vec3 lean, float much) {
    return normalize(n + (right * lean.x + down * lean.y) * much);
}

// How much more or less light a place gets with its own bumps, `look.n`, than it would flat, as `n`, and in `shine` what it throws back of the
// lamps. `keeps` is how much of its light the furniture leaves it.
float by_lamps(sampler2D atlas, ivec2 corner, vec3 p, ivec2 base, ivec2 cell, vec3 n, Look look, Matter of, vec3 way, vec3 light, float keeps, Lamps all, Now now, out vec3 shine) {
    shine = vec3(0.0);
    vec4 far = all.east * all.east + all.south * all.south + all.up * all.up;
    // each as it'd be straight in front
    vec4 gives = all.up * all.power / (far * sqrt(far) + 0.05);
    vec4 near = inversesqrt(far);
    vec4 flat_ = max(all.east * n.x + all.south * n.z + all.up * n.y, 0.0) * near;
    vec4 bent = max(all.east * look.n.x + all.south * look.n.z + all.up * look.n.y, 0.0) * near;
    float before = pow(max(light.r, 0.001) * 0.807, 0.704);
    float was = dot(gives, flat_);
    // the rest comes from everywhere
    float share = min(was, 0.80 * before) / before * keeps;
    float more = was > 0.0 ? 1.0 + share * (clamp(dot(gives, bent) / was, 0.0, 2.5) - 1.0) : 1.0;

    vec3 r = reflect(way, look.n);
    float a = of.rough * of.rough;
    float sum = 0.0;
    float seen = max(-dot(look.n, way), 0.02);
    for (int k = 0; k < 4; k++) {
        // one that gives next to nothing shows nowhere either
        if (gives[k] < 0.02) {
            continue;
        }
        // the place on the lamp that's the closest to where it'd be mirrored
        vec2 middle = vec2(all.east[k], all.south[k]);
        vec2 on = middle + clamp(r.xz * (all.up / max(r.y, 0.05)) - middle, -LAMP_SIZE, LAMP_SIZE);
        vec3 to = normalize(vec3(on.x, all.up, on.y));
        float straight = dot(look.n, to);
        if (straight <= 0.0 || dot(n, to) <= 0.0) {
            continue;
        }
        // it's as wide as the lamp, and no brighter for that
        float wide = clamp(a + 0.16 * near[k], 0.0, 1.0);
        float h = max(dot(look.n, normalize(to - way)), 0.0);
        float d = h * h * (a * a - 1.0) + 1.0;
        float half_ = 0.5 * a;
        sum += gives[k] * straight * a * a / (d * d) * (a * a) / (wide * wide) * 0.25 / ((straight * (1.0 - half_) + half_) * (seen * (1.0 - half_) + half_));
    }
    float edge = of.shows + (1.0 - of.shows) * pow(1.0 - seen, 5.0) * (1.0 - of.rough);
    vec3 tint = mix(vec3(1.0), look.color / max(max(look.color.r, max(look.color.g, look.color.b)), 0.02), of.metal);
    // as bright as the light there, which has been through a curve, and somewhat more, as a camera has it
    shine = 2.2 * tint * edge * sum * keeps * light / before;
    // painted metal right under a lamp would burn out
    shine /= 1.0 + 1.6 * max(shine.r, shine.g);
    return more;
}

float height_in(sampler2D atlas, vec2 uv, vec2 dx, vec2 dy) {
    return sqrt(dot(graded(atlas, uv, dx, dy).rgb, vec3(0.30, 0.59, 0.11)));
}

// The way a side of furniture faces with the bumps its picture has: what's lighter in it is a little higher. `much` is how much, `wide` how
// many of the picture's pixels there are to one of the screen's.
vec3 embossed(sampler2D atlas, vec2 uv, vec2 tx, vec2 ty, vec3 px, vec3 py, vec3 n, vec3 color, float much, float wide) {
    much *= 1.0 - smoothstep(1.5, 4.0, wide);
    float area = tx.x * ty.y - tx.y * ty.x;
    if (much <= 0.0 || abs(area) < 1e-16) {
        return n;
    }
    vec2 size = vec2(textureSize(atlas, 0));
    vec2 e = max(wide, 1.0) / size;
    float here = sqrt(dot(color, vec3(0.30, 0.59, 0.11)));
    float across = height_in(atlas, uv + vec2(e.x, 0.0), tx, ty) - here;
    float along = height_in(atlas, uv + vec2(0.0, e.y), tx, ty) - here;
    // how far that is there
    vec3 u = (px * ty.y - py * tx.y) / area * e.x;
    vec3 v = (py * tx.x - px * ty.x) / area * e.y;
    const float HIGH = 0.026;
    vec3 slope = u * (across / max(dot(u, u), 1e-12)) + v * (along / max(dot(v, v), 1e-12));
    slope *= HIGH * much;
    // never steeper than it can be
    return normalize(n - slope / max(length(slope) / 0.9, 1.0));
}
