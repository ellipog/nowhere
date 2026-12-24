// Where some of the furniture's pictures are in the texture: left, top, width and height. Made by tools/build.calx.

const vec4 WINDOW = vec4(2468.0, 2268.0, 232.0, 364.0);
const vec4 EXIT = vec4(2708.0, 2268.0, 270.0, 122.0);
const vec4 BRAND = vec4(2708.0, 2398.0, 270.0, 64.0);
const vec4 SCREEN_ON = vec4(2708.0, 2470.0, 96.0, 65.0);
const vec4 TUBE = vec4(2468.0, 2160.0, 130.0, 100.0);
const vec4 MIRROR = vec4(2792.0, 2004.0, 90.0, 122.0);
const vec4 XRAY = vec4(4.0, 2436.0, 320.0, 173.0);
const vec4 CLOCK = vec4(2007.0, 2692.0, 190.0, 190.0);

bool within(vec2 texel, vec4 place) {
    return all(greaterThan(texel, place.xy - 2.0)) && all(lessThan(texel, place.xy + place.zw + 2.0));
}
