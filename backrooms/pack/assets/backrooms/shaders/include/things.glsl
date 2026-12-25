// Furniture that's shown as items: what one sees of it through a door that's open or out of a lift, and what stands in for the level's own for
// a moment after somebody got there. It looks just as the blocks do, as it's drawn by level.glsl too. It comes after that.

// How much something lights up that somebody looks at, or has just clicked with 2. plugin/glows.calx says which.
float lights_up_by(int how, float time) {
    return how > 1 ? 1.6 : 0.62 + 0.14 * sin(time * 4.2);
}

// Whether a place on a lift's front, from the middle of its left block's floor, is of the button beside it.
bool calls_a_lift(vec3 at) {
    return abs(at.y - 1.0875) < 0.14 && length(at.xz) > 1.4670;
}

// How far it is along `way` from `origin` to the opening one sees it through, and to where the wall that's in ends, both from the camera.
// `far` is how far off the thing is. Under 0 if it can't be seen through that.
vec2 through_opening(vec3 origin, vec3 way, vec3 door, ivec2 is, float time) {
    vec2 to = AHEAD[is.x & 3];
    vec3 from = origin - door;
    // the middle of the opening, how high and half as wide as it is
    vec2 middle = vec2(0.5) - to * 0.5;
    vec2 low = vec2(0.41875, 0.0125);
    float high = 1.9186;
    // how far before the wall's face the opening is
    float before = 0.0032;
    if (is.x > 3) {
        middle = vec2(0.5) + 0.5 * to + 0.5 * vec2(to.y, -to.x);
        low = vec2(LIFT_DOOR.x * (is.y == CAR_LEAVES ? 1.0 - opening(time) : is.y == CAR_ARRIVES ? opening(time) : 1.0), 0.0);
        high = LIFT_DOOR.y;
        before = CAR_DOOR;
    }
    float along_ = dot(way.xz, to);
    if (along_ <= 1e-4) {
        return vec2(-1.0);
    }
    float in_ = dot(middle - from.xz, to);
    vec2 side = vec2(-to.y, to.x);
    float over = dot(from.xz - middle, side);
    float steep = dot(way.xz, side);
    float t0 = (in_ - before) / along_;
    float t1 = in_ / along_;
    if (t0 < 0.0) {
        // they're in it already
        return in_ > (is.x < 4 ? -0.95 : -1.6) && abs(over) < (is.x < 4 ? 0.5 : LIFT_DOOR.x) ? vec2(0.06, 0.02) : vec2(-1.0);
    }
    vec2 at = vec2(over + steep * t0, from.y + way.y * t0);
    vec2 next = is.x > 3 ? vec2(over + steep * t1, from.y + way.y * t1) : at;
    if (abs(at.x) > low.x || abs(next.x) > LIFT_DOOR.x || min(at.y, next.y) < low.y || max(at.y, next.y) > high) {
        return vec2(-1.0);
    }
    return vec2(t0, t1 + 0.005);
}

// How far along `way` to have the depth of something that's `dist` off, for what's seen through an opening at `t0`: just before that, and in
// the order it's there.
float in_opening(float t0, float dist) {
    return t0 - min(0.015, t0 * 0.25) / (1.0 + 0.2 * max(dist - t0, 0.0));
}

// Whether a wall is in the way of something, `there` in the level, from the other side of the opening.
bool behind_a_wall(sampler2D atlas, ivec2 corner, vec3 there, ivec2 base, vec3 way, float far, Now now) {
    vec3 n;
    vec4 seen = found(atlas, corner, there - way * far, base, vec3(0.0), way, 0.0, now, false, 90, n);
    return seen.a < far - 0.3;
}

// Whether a picture is of the furniture, or of what's in the walls and on the floor of the level by itself: sockets, vents, and tiles that came
// down, with `y` for how high that is.
bool is_thing(vec2 texel, float y) {
    bool more = texel.x > 1279.0 && texel.x < 1537.0 && texel.y > 556.0 && texel.y < 906.0 || texel.x < 512.0 && texel.y > 512.0 && texel.y < 1024.0 && y < 1.0;
    return more || texel.y >= MORE_THINGS || texel.x < 2048.0 && texel.y >= 2432.0 || texel.x >= SHINY.x && texel.y >= SHINY.y;
}
