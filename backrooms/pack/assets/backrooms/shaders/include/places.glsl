// Where some of the furniture's pictures are in the texture: left, top, width and height. Made by tools/build.calx.

const vec4 SCREEN_ON = vec4(2708.0, 2268.0, 270.0, 182.0);
const vec4 EXIT = vec4(2708.0, 2458.0, 270.0, 122.0);
const vec4 CLOCK = vec4(1388.0, 2436.0, 190.0, 190.0);

bool within(vec2 texel, vec4 place) {
    return all(greaterThan(texel, place.xy - 2.0)) && all(lessThan(texel, place.xy + place.zw + 2.0));
}
