// What the game has on the screen while one plays, which isn't there in the level: only what's in the hotbar is.
//
// A shader doesn't know which picture it draws, but it does know where on the screen that is and how large, and all of these have their places.

bool is(vec2 a, vec2 b) {
    return all(lessThan(abs(a - b), vec2(0.3)));
}

// Whether a picture is one of them, by its corner, how large it and the screen are, how large the picture is that it's from, and a color of it.
bool of_the_hud(vec2 at, vec2 size, vec2 screen, ivec2 from, vec3 color) {
    vec2 middle = floor(screen * 0.5);
    float side = abs(at.x + size.x * 0.5 - middle.x);
    // the crosshair, and how far one is with the next blow under it
    if (is(size, vec2(15.0)) && is(at, floor((screen - 15.0) * 0.5)) || abs(at.y - middle.y - 9.0) < 0.3 && side < 9.0 && size.x < 16.5 && size.y < 16.5) {
        return true;
    }
    // hearts, armor, food and air
    if (is(size, vec2(9.0)) && side < 92.0 && at.y < screen.y - 38.5 && at.y > screen.y - 140.0) {
        return true;
    }
    // the bar of experience, and the others that take its place
    if (abs(size.y - 5.0) < 0.3 && size.x < 182.5 && abs(at.y - screen.y + 29.0) < 0.3 && at.x > middle.x - 91.5 && side < 92.0) {
        return true;
    }
    // the hotbar's frame, the one around what's in the hand, the one for the other hand, and the sword beside them
    if (at.y > screen.y - 23.5 && side < 125.0 && (is(size, vec2(182.0, 22.0)) || is(size, vec2(24.0, 23.0)) || is(size, vec2(29.0, 24.0)) || abs(size.x - 18.0) < 0.3 && size.y < 18.5)) {
        return true;
    }
    // a yellow boss's bar, with which the plugin turns down the light
    if (abs(size.y - 5.0) < 0.3 && size.x < 182.5 && side < 92.0 && at.y < screen.y * 0.4 && color.b < 0.4 * color.g && abs(color.r - color.g) < 0.25 * color.g) {
        return true;
    }
    // the dark edges, which would go over the camcorder's picture
    return from == ivec2(256) && at.x < 0.3 && at.y < 0.3 && all(greaterThan(size, screen - 1.5));
}
