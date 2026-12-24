// The hands of the clocks.

// A line from the middle of a clock, `turn` of the way around it, from `near` to `far` and this thick. How much of a pixel it covers.
float hand(vec2 q, float turn, float near, float far, float thick, float wide) {
    float a = 6.2831853 * turn;
    vec2 way = vec2(sin(a), -cos(a));
    float along = clamp(dot(q, way), near, far);
    return clamp((thick - length(q - way * along)) / wide + 0.5, 0.0, 1.0);
}

// Draws the hands on a clock's face. `q` is from its middle, right and down, with its rim 1 away. `one` tells it from others.
vec3 clock_hands(vec3 face, vec2 q, float wide, float one, float time) {
    // a hand jumps, and shakes for a moment
    float second = floor(time);
    float since = fract(time);
    second += 1.0 - 0.35 * exp(-since * 16.0) * cos(since * 95.0) - step(since, 0.02);
    // Half of them go with the camcorder, and most others are at some other time. In some the battery is nearly out, and the
    // hand tries and can't. In a few it goes the other way
    float kind = fract(one * 53.0);
    float start = kind < 0.45 ? 11827.0 : floor(one * 43200.0);
    float t = start + second;
    if (kind > 0.93) {
        t = start - second;
    } else if (kind > 0.80) {
        t = start + 0.8 * exp(-since * 9.0) * step(0.04, since);
    }
    float hours = fract(t / 43200.0);
    float minutes = fract(t / 3600.0);
    float seconds = fract(t / 60.0);
    for (int i = 0; i < 2; i++) {
        // first their shade
        vec2 at = i == 0 ? q - vec2(0.018, 0.030) : q;
        float w = i == 0 ? max(wide, 0.05) : wide;
        float dark = max(hand(at, hours, -0.12, 0.46, 0.036, w), hand(at, minutes, -0.14, 0.72, 0.026, w));
        float thin = hand(at, seconds, -0.22, 0.80, 0.009, max(w, 0.006)) * min(0.018 / max(w, 0.018), 1.0);
        float hub = clamp((0.060 - length(at)) / w + 0.5, 0.0, 1.0);
        if (i == 0) {
            face *= 1.0 - 0.38 * max(max(dark, hub), 0.6 * thin);
        } else {
            face = mix(face, vec3(0.012, 0.012, 0.013), max(dark, hub));
            face = mix(face, vec3(0.42, 0.020, 0.015), thin);
            face = mix(face, vec3(0.42, 0.020, 0.015), clamp((0.030 - length(at)) / w + 0.5, 0.0, 1.0));
        }
    }
    return face;
}
