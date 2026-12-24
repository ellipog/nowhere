// Where some of the furniture's pictures are in the texture: left, top, width and height. Made by tools/build.calx.

const vec4 WINDOW = vec4(2468.0, 2268.0, 232.0, 364.0);
const vec4 EXIT = vec4(2708.0, 2268.0, 270.0, 122.0);
const vec4 BRAND = vec4(2708.0, 2398.0, 270.0, 64.0);
const vec4 LIFT = vec4(2708.0, 2470.0, 160.0, 72.0);
const vec4 CAR_WALLS = vec4(2986.0, 2268.0, 80.0, 112.0);
const vec4 SHADE = vec4(2708.0, 2550.0, 96.0, 72.0);
const vec4 SCREEN_ON = vec4(2812.0, 2550.0, 96.0, 65.0);
const vec4 FIRE = vec4(2812.0, 2623.0, 80.0, 60.0);
const vec4 PANE = vec4(2876.0, 2470.0, 40.0, 64.0);
const vec4 SKY = vec4(2900.0, 2623.0, 60.0, 60.0);
const vec4 LENS = vec4(2708.0, 2630.0, 48.0, 48.0);
const vec4 DOORWAY = vec4(2916.0, 2542.0, 48.0, 48.0);
const vec4 BULB = vec4(2764.0, 2630.0, 32.0, 32.0);
const vec4 LED = vec4(2764.0, 2670.0, 12.0, 12.0);
const vec4 PAINTING = vec4(2696.0, 2004.0, 160.0, 120.0);
const vec4 TUBE = vec4(2468.0, 2160.0, 130.0, 100.0);
const vec4 MIRROR = vec4(2742.0, 2132.0, 90.0, 122.0);
const vec4 PENDULUM = vec4(1564.0, 3588.0, 40.0, 110.0);
const vec4 CHROME = vec4(2960.0, 2116.0, 96.0, 96.0);
const vec4 BRASS = vec4(1564.0, 3706.0, 72.0, 72.0);
const vec4 NUMBER = vec4(2840.0, 2220.0, 60.0, 34.0);
const vec4 XRAY = vec4(2356.0, 3588.0, 320.0, 173.0);
const vec4 CLOCK = vec4(1665.0, 2692.0, 190.0, 190.0);

bool within(vec2 texel, vec4 place) {
    return all(greaterThan(texel, place.xy - 2.0)) && all(lessThan(texel, place.xy + place.zw + 2.0));
}
