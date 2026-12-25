#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:globals.glsl>
#include <backrooms:there.glsl>
#include <camcorder:camera.glsl>

// What goes on the tape: noise from the dark, and what the camera writes over the picture.
uniform sampler2D InSampler;
uniform sampler2D MeterSampler;
uniform sampler2D FontSampler;
uniform sampler2D MainSampler;

layout(location = 0) out vec4 fragColor;

const vec2 CELL = vec2(16.0, 24.0);
vec2 ink = vec2(0.0);

// Puts a letter down. `at` is its top left corner, in lines from the top.
void letter(vec2 pen, vec2 at, int code) {
    vec2 q = pen - at;
    if (q.x < 0.0 || q.y < 0.0 || q.x >= CELL.x || q.y >= CELL.y || code < 32) {
        return;
    }
    int i = code - 32;
    ivec2 cell = ivec2(i % 16, i / 16) * ivec2(CELL);
    ink = max(ink, texelFetch(FontSampler, cell + ivec2(q), 0).rg);
}

void number(vec2 pen, vec2 at, int n) {
    letter(pen, at, 48 + (n / 10) % 10);
    letter(pen, at + vec2(CELL.x - 2.0, 0.0), 48 + n % 10);
}

// Whether someone holds a sheet of paper before the lens, for which item.vsh puts a few pixels in the corner, or is right at a
// computer's screen. What the camera writes would be in the way then.
bool reads() {
    ivec2 size = textureSize(MainSampler, 0);
    vec3 a = texelFetch(MainSampler, ivec2(2, 2), 0).rgb * 255.0;
    vec3 b = texelFetch(MainSampler, ivec2(2, size.y - 3), 0).rgb * 255.0;
    const vec3 SIGN = vec3(17.0, 91.0, 203.0);
    float y = float(CameraBlockPos.y) - CameraOffset.y;
    // the same as at_a_screen in pieces.glsl
    return distance(a, SIGN) < 3.0 || distance(b, SIGN) < 3.0 || y > 65.21 && y < 65.262;
}

void main() {
    if (!rolls(MeterSampler)) {
        fragColor = vec4(0.0);
        return;
    }
    ivec2 p = ivec2(gl_FragCoord.xy);
    vec3 c = texelFetch(InSampler, p, 0).rgb;
    float t = seconds();
    float field = floor(t * 59.94);
    float e = exposure(MeterSampler);

    // grain: coarser along the line than down, and worse the more the light is turned up
    float gain = 0.022 + 0.014 * clamp(log2(max(e, 0.5)) + 0.6, 0.0, 3.0);
    vec2 q = vec2(p);
    float n = hash(q + field * vec2(17.13, 9.71)) + hash(vec2(floor(q.x / 2.0), q.y) + field * vec2(5.3, 13.7) + 91.0) - 1.0;
    c.r += n * gain * (1.15 - 0.75 * c.r);
    float nu = hash(vec2(floor(q.x / 11.0), floor(q.y / 3.0)) + field * vec2(3.1, 7.7)) - 0.5;
    float nv = hash(vec2(floor(q.x / 11.0), floor(q.y / 3.0)) + field * vec2(8.3, 2.9) + 57.0) - 0.5;
    c.gb += vec2(nu, nv) * gain * 0.62;

    // ---- the display
    vec2 pen = vec2(float(p.x), VIDEO.y - 1.0 - float(p.y));
    float step_ = CELL.x - 2.0;
    int s = int(t);

    // REC
    vec2 at = vec2(76.0, 34.0);
    letter(pen, at, 82);
    letter(pen, at + vec2(step_, 0.0), 69);
    letter(pen, at + vec2(step_ * 2.0, 0.0), 67);
    vec2 dot_ = pen - vec2(61.0, 45.0);
    float red = fract(t * 0.5) < 0.62 ? smoothstep(7.6, 6.2, length(dot_)) : 0.0;
    float round_ = fract(t * 0.5) < 0.62 ? smoothstep(9.6, 8.2, length(dot_)) : 0.0;

    // how long it's been
    at = vec2(VIDEO.x - 48.0 - step_ * 7.0, 34.0);
    letter(pen, at, 48 + (s / 3600) % 10);
    letter(pen, at + vec2(step_, 0.0), 58);
    number(pen, at + vec2(step_ * 2.0, 0.0), (s / 60) % 60);
    letter(pen, at + vec2(step_ * 4.0, 0.0), 58);
    number(pen, at + vec2(step_ * 5.0, 0.0), s % 60);
    // SP
    letter(pen, at - vec2(step_ * 3.2, 0.0), 83);
    letter(pen, at - vec2(step_ * 2.2, 0.0), 80);

    // the battery, with one bar left
    vec2 b = pen - vec2(VIDEO.x - 48.0 - 52.0, 66.0);
    if (b.x >= -2.0 && b.x < 54.0 && b.y >= -2.0 && b.y < 22.0) {
        bool case_ = b.x >= 0.0 && b.x < 46.0 && b.y >= 0.0 && b.y < 20.0;
        bool nub = b.x >= 46.0 && b.x < 51.0 && b.y >= 6.0 && b.y < 14.0;
        bool hollow = b.x >= 2.0 && b.x < 44.0 && b.y >= 2.0 && b.y < 18.0;
        bool bar = b.x >= 5.0 && b.x < 16.0 && b.y >= 5.0 && b.y < 15.0;
        bool bar2 = b.x >= 18.0 && b.x < 29.0 && b.y >= 5.0 && b.y < 15.0;
        bool edge = b.x < 48.0 || (b.x < 53.0 && b.y >= 4.0 && b.y < 16.0);
        ink = max(ink, vec2(((case_ && !hollow) || nub || bar || bar2) ? 1.0 : 0.0, hollow ? 0.25 : edge ? 0.9 : 0.0));
    }

    // the time and the day
    int clock = 3 * 3600 + 17 * 60 + 8 + s;
    at = vec2(48.0, VIDEO.y - 86.0);
    letter(pen, at, 65);
    letter(pen, at + vec2(step_, 0.0), 77);
    letter(pen, at + vec2(step_ * 3.0, 0.0), 48 + (clock / 3600) % 10);
    letter(pen, at + vec2(step_ * 4.0, 0.0), 58);
    number(pen, at + vec2(step_ * 5.0, 0.0), (clock / 60) % 60);
    at = vec2(48.0, VIDEO.y - 60.0);
    const int day[11] = int[](83, 69, 80, 32, 50, 51, 32, 49, 57, 57, 54);
    for (int i = 0; i < 11; i++) {
        letter(pen, at + vec2(step_ * float(i), 0.0), day[i]);
    }

    // nor does it write over one's own eyelids
    Shift s_ = shifts(MeterSampler);
    float clear = s_.kind == COLLAPSE ? 1.5 : s_.kind == THROUGH ? 0.45 : s_.kind == BACKWARDS ? 1.0 : s_.kind == BLINKING ? 0.5 : s_.kind == EATEN ? 0.42 : s_.kind == POWER_CUT ? 1.1 : s_.kind == TUNNEL ? 0.95 : s_.kind == PAPERED ? 0.3 : 0.0;
    if (reads() || s_.over && s_.t < clear) {
        fragColor = vec4(c, 1.0);
        return;
    }
    c = mix(c, vec3(0.05, 0.5, 0.5), max(ink.g, round_) * 0.66);
    c = mix(c, vec3(0.93, 0.5, 0.5), ink.r);
    c = mix(c, vec3(0.40, 0.40, 0.86), red);
    fragColor = vec4(c, 1.0);
}
