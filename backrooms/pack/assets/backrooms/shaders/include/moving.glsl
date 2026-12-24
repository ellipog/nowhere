// What moves by itself: the hands of the clocks and what's on the computers' screens.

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

// Snow, as on a television with no station. Each grain is about a pixel of the tube.
float snow(vec2 q, float time) {
    vec2 grain = floor(q * vec2(200.0, 150.0));
    float frame = floor(time * 30.0);
    float n = hash(grain + frame * vec2(17.0, 31.0));
    // some rows are brighter, and a bar goes down them
    n *= 0.75 + 0.5 * hash(vec2(grain.y, frame));
    n *= 1.0 - 0.45 * smoothstep(0.10, 0.0, abs(fract(q.y - time * 0.23) - 0.5));
    return n;
}

// Letters nobody can read, in rows of 40 with 14 on the screen, typed one after the other. From 0 to 1.
float letters(vec2 q, float one, float time) {
    vec2 at = q * vec2(40.0, 14.0);
    vec2 cell = floor(at);
    vec2 in_ = fract(at);
    float typed = time * 9.0;
    // what's full moves up a row at a time
    float rows = 0.0;
    float left = mod(typed, 420.0);
    float first = floor(typed / 420.0);
    float row = 0.0;
    for (int i = 0; i < 13; i++) {
        float len = floor(4.0 + 34.0 * pow(hash(vec2(first * 13.0 + float(i), one * 97.0)), 1.6));
        if (hash(vec2(first * 13.0 + float(i), one * 31.0)) < 0.22) {
            len = 0.0;
        }
        bool now_ = left < len + 6.0;
        if (float(i) == cell.y - 0.0) {
            float upto = now_ ? min(left, len) : len;
            float cursor = now_ && cell.x == min(floor(left), len) ? step(0.5, fract(time * 1.9)) : 0.0;
            float dot_ = 0.0;
            if (cell.x < upto && hash(vec2(cell.x + 40.0 * first, float(i) + one * 61.0)) > 0.17) {
                // three by five dots for each
                vec2 spot = floor(in_ * vec2(4.0, 7.0));
                if (spot.x < 3.0 && spot.y > 0.0 && spot.y < 6.0) {
                    float which = floor(hash(vec2(cell.x * 3.0 + first, float(i) * 7.0 + one * 11.0)) * 40.0);
                    dot_ = step(0.42, hash(vec2(which * 5.0 + spot.x, spot.y)));
                }
            }
            return max(dot_, cursor * step(0.12, in_.y) * step(in_.y, 0.88) * step(in_.x, 0.8));
        }
        if (now_) {
            return 0.0;
        }
        left -= len + 6.0;
    }
    return 0.0;
}

// A computer's screen that's on, as light. `q` goes from 0 to 1, right and down, and `wide` is how much of it a pixel has.
vec3 screen(vec2 q, float wide, float one, bool all_out, float time) {
    float kind = fract(one * 37.0);
    vec2 c = q - 0.5;
    float round_ = 1.0 - 1.1 * dot(c, c);
    // the picture is drawn again and again, just too slowly for a camera
    float roll = 0.88 + 0.12 * smoothstep(0.0, 0.35, fract(q.y - time * 0.41));
    float lines = mix(0.82 + 0.18 * sin(q.y * 240.0 * 3.14159), 0.82, smoothstep(0.001, 0.004, wide));
    vec3 light;
    if (all_out || kind > 0.80) {
        // the lights go out and they lose what they had
        float n = snow(q, time);
        light = vec3(0.80, 0.88, 1.0) * mix(n * n * 1.5, 0.45, smoothstep(0.006, 0.03, wide));
    } else {
        float t = time + one * 900.0;
        float much = wide > 0.012 ? 0.16 : letters((q - 0.05) / 0.90, one, t);
        vec3 ink = kind < 0.45 ? vec3(0.10, 1.10, 0.35) : kind < 0.62 ? vec3(1.25, 0.62, 0.08) : vec3(0.75, 0.80, 0.95);
        vec3 back = kind < 0.62 ? ink * 0.018 + 0.006 : vec3(0.012, 0.020, 0.16);
        light = back + ink * much;
    }
    return light * round_ * roll * lines;
}
