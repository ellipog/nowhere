#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:dynamictransforms.glsl>
#include <minecraft:fog.glsl>
#include <minecraft:oit.glsl>
#include <backrooms:outdoors.glsl>
#include <backrooms:lamps.glsl>
#include <backrooms:alive.glsl>
#include <backrooms:glass.glsl>
#include <backrooms:water.glsl>

uniform sampler2D Sampler0;
#ifdef DISSOLVE
uniform sampler2D DissolveMaskSampler;
#endif
#ifdef GLINT
uniform sampler2D GlintSampler;
#endif

layout(location = 0) in vec4 color;
layout(location = 1) in vec4 over;
layout(location = 2) in vec2 uv;
layout(location = 3) in vec2 glint_uv;
layout(location = 4) in vec3 eye;
layout(location = 5) in vec3 normal;
layout(location = 6) in vec2 area;
layout(location = 7) flat in vec4 lit;
layout(location = 8) in vec2 plain;
layout(location = 9) flat in vec4 glass;
layout(location = 10) flat in vec3 from;
layout(location = 11) in vec3 daylight;

#ifndef OIT_ALPHA_ONLY
layout(location = 0) out vec4 fragColor;
#endif

// Where in a skin a part of the doll has what's at a place on the head. Each is laid out as the head is, only with other sizes. The parts are
// the head, trunk, upper arms, thighs, slim upper arms, forearms, shins and slim forearms.
vec2 of_the_doll(vec2 at, int part_) {
    if (part_ == 1) return at;
    bool lower = part_ >= 9;
    if (lower) part_ -= 6;
    vec2 t = at * 64.0;
    bool outer = t.x >= 32.0;
    t.x -= outer ? 32.0 : 0.0;
    vec2 cell = min(floor(t / 8.0), vec2(3.0, 1.0));
    vec2 q = clamp(t / 8.0 - cell, 0.001, 0.999);
    vec3 size = part_ == 2 ? vec3(8.0, 12.0, 4.0) : part_ > 6 ? vec3(3.0, 12.0, 4.0) : vec3(4.0, 12.0, 4.0);
    vec2 base = part_ == 2 ? (outer ? vec2(16.0, 32.0) : vec2(16.0, 16.0))
        : part_ == 3 || part_ == 7 ? (outer ? vec2(40.0, 32.0) : vec2(40.0, 16.0))
        : part_ == 4 || part_ == 8 ? (outer ? vec2(48.0, 48.0) : vec2(32.0, 48.0))
        : part_ == 5 ? (outer ? vec2(0.0, 32.0) : vec2(0.0, 16.0))
        : (outer ? vec2(0.0, 48.0) : vec2(16.0, 48.0));
    vec2 corner;
    vec2 wide_;
    if (cell.y < 0.5) {
        corner = vec2(size.z + (cell.x > 1.5 ? size.x : 0.0), 0.0);
        wide_ = size.xz;
    } else {
        corner = vec2(cell.x < 0.5 ? 0.0 : cell.x < 1.5 ? size.z : cell.x < 2.5 ? size.z + size.x : 2.0 * size.z + size.x, size.z);
        wide_ = vec2(cell.x < 0.5 || cell.x > 1.5 && cell.x < 2.5 ? size.z : size.x, size.y);
        if (part_ != 2) {
            wide_.y = 6.0;
            if (lower) corner.y += 6.0;
        }
    }
    return (base + corner + q * wide_) / 64.0;
}

// The head goes in face first. On the other pieces the teeth travel down
// from the joint. One voxel is one texel of the unwrapped player skin.
bool taken(vec3 cell, vec3 size, int piece, float cut) {
    vec3 p = (cell + 0.5) / size;
    if (piece == 1) p = vec3(p.x, 1.0 - p.z, p.y);
    vec2 offset = p.xz - 0.5;
    float tooth = mod(cell.x + (piece == 1 ? cell.y : cell.z) * 2.0 + float(piece), 3.0);
    float notch = 0.23 - 0.74 * dot(offset, offset) + (tooth - 1.0) * 0.12;
    return p.y < cut + notch * (4.0 * cut * (1.0 - cut));
}

// Recover the viewing ray in the rotating box's own axes. Only walk the
// grid where a bite removed the outer voxel. A ray can hit a deeper block
// or go through altogether, including from the back and under the jaw.
vec4 bitten(vec4 skin, int piece, float cut, vec2 dx, vec2 dy, vec3 ex, vec3 ey) {
    vec3 size = piece == 1 ? vec3(8.0) : piece == 2 ? vec3(8.0, 12.0, 4.0)
        : vec3(piece == 7 || piece == 8 || piece >= 13 ? 3.0 : 4.0, 6.0, 4.0);
    vec2 tex = vec2(mod(uv.x * 8.0, 4.0), uv.y * 8.0);
    vec2 face = min(floor(tex), vec2(3.0, 1.0));
    vec2 q = clamp(tex - face, 0.001, 0.999);
    vec3 x = vec3(1.0, 0.0, 0.0), y = x.zxy, z = x.yzx;
    vec3 u, v, inward;
    if (face.y < 0.5) {
        u = x;
        v = z;
        inward = face.x < 1.5 ? y : -y;
    } else {
        u = face.x < 0.5 ? z : face.x < 1.5 ? x : face.x < 2.5 ? -z : -x;
        v = y;
        inward = face.x < 0.5 ? x : face.x < 1.5 ? -z : face.x < 2.5 ? -x : z;
    }
    vec3 p = size * (0.5 + u * (q.x - 0.5) + v * (q.y - 0.5) - inward * 0.4999);
    vec3 cell = floor(p);
    if (!taken(cell, size, piece, cut)) return skin;
    if (uv.x >= 0.5) discard; // no second shell inside a cut
    float det = dx.x * dy.y - dx.y * dy.x;
    if (abs(det) < 1e-16) discard;
    vec3 along = normalize((ex * dy.y - ey * dx.y) / det);
    vec3 down = normalize((ey * dx.x - ex * dy.x) / det);
    vec3 ray = u * dot(eye, along) + v * dot(eye, down) + inward * abs(dot(eye, cross(along, down)));
    vec3 step_ = mix(vec3(-1.0), vec3(1.0), greaterThanEqual(ray, vec3(0.0)));
    vec3 delta = 1.0 / max(abs(ray), vec3(1e-7));
    vec3 next_ = (0.5 + step_ * (cell + 0.5 - p)) * delta;
    for (int j = 0; j < 24; j++) {
        vec3 axis = vec3(lessThanEqual(next_, min(next_.yzx, next_.zxy)));
        cell += step_ * axis;
        if (any(lessThan(cell, vec3(0.0))) || any(greaterThanEqual(cell, size))) discard;
        if (!taken(cell, size, piece, cut)) {
            float shade = dot(axis, vec3(0.43, 0.66, 0.51));
            return vec4(skin.rgb * shade, skin.a);
        }
        next_ += delta * axis;
    }
    discard;
}

void main() {
    float over_floor = float(CameraBlockPos.y - 64) - CameraOffset.y;
    vec2 in_floor = on_floor(eye, from, over_floor, vec2(CameraBlockPos.xz % 240) - CameraOffset.xz);
    float wide = max(max(length(dFdx(in_floor)), length(dFdy(in_floor))), 0.0005);
    vec2 on_glass = vec2(0.5);
    if (glass.x > 0.5) {
        // only what the mirror shows, and none of the flames, which are out of a picture that's a lot bigger than a skin
        if (textureSize(Sampler0, 0).x > 512 || glass.x < 3.0 && !in_mirror(eye, from, glass, over_floor, GameTime * 1200.0)) {
            discard;
        }
        if (glass.x > 5.5) {
            on_glass = on_hanging(eye, from, glass, over_floor);
            if (any(greaterThan(abs(on_glass - 0.5), vec2(0.5)))) {
                discard;
            }
        }
    }
    int piece = int(-lit.w);
    vec4 c = lit.w < -1.5 ? textureLod(Sampler0, of_the_doll(uv, piece), 0.0) : texture(Sampler0, uv);
    if (piece > 0 && fract(-lit.w) > 0.0) {
        c = bitten(c, piece, fract(-lit.w) * (16.0 / 12.0), dFdx(uv), dFdy(uv), dFdx(eye), dFdy(eye));
    }
#ifdef OIT_ADDITIVE
    c.a = min(c.a, 0.99);
#endif
#ifdef ALPHA_CUTOUT
    if (c.a < ALPHA_CUTOUT) {
        discard;
    }
#endif

    vec4 tint = color;
#ifdef DISSOLVE
    if (tint.a < texture(DissolveMaskSampler, uv).a) {
        discard;
    }
    // what isn't gone yet is whole
    tint.a = 1.0;
#endif
    c *= tint * ColorModulator;
#ifdef GLINT
    c.a = max(c.a, GlintAlpha);
#endif
    if (glass.x > 2.5 && glass.x < 3.5 || glass.x > 5.5) {
        float much;
        if (glass.x > 5.5) {
            // nothing where the silver has gone
            much = 1.0 - silver_gone(on_glass, stain_g(on_glass * 0.55 + glass.w * 7.0));
        } else {
            // as much as the floor there shows
            much = shown_of(area, normalize(eye - from), in_floor, wide);
            // Right under whoever looks that's themself, whom they'd hardly make out otherwise
            much *= dot(eye.xz, eye.xz) < 1.4 ? 1.7 : 1.0;
        }
#ifdef NO_OVERLAY
        // what one wears isn't see-through, so only some of its pixels are there
        if (hash(gl_FragCoord.xy + fract(GameTime * 1200.0) * 61.0) > much) {
            discard;
        }
#else
        c.a *= much;
#endif
    }

#ifdef OIT_ALPHA_ONLY
    executeAlphaOnlyPhase(gl_FragCoord.z, c.a);
#else
    vec3 n = normalize(normal + 1e-9);
    float shade = plain.x;
#ifdef PER_FACE_LIGHTING
    // thin things are lit on both sides
    if (!gl_FrontFacing) {
        n = -n;
        shade = plain.y;
    }
#endif
#ifdef GLINT
    vec3 glint = GlintAlpha * texture(GlintSampler, glint_uv).rgb;
#else
    vec3 glint = vec3(0.0);
#endif
    if (lit.w > 1.5) {
        c.rgb = outdoors(mix(over.rgb, c.rgb * shade, over.a), daylight, glint, eye);
#ifdef OIT_ACCUMULATE
        c = sampleColorForAccumulation(c);
#endif
        fragColor = c;
        return;
    }
    c.rgb = mix(over.rgb, c.rgb, over.a);

    bool screen = lit.w > 0.5;
#ifdef EMISSIVE
    screen = true;
#endif
    if (screen) {
        c.rgb = min(c.rgb * shade, vec3(0.98));
    } else {
        vec3 ahead = -vec3(ModelViewMat[0][2], ModelViewMat[1][2], ModelViewMat[2][2]);
        c.rgb = in_the_level(c.rgb, eye, n, lit.z, now_at(area, lit.xy, ahead, GameTime * 1200.0));
        // the mirrors on the walls are old
        c.rgb *= glass.x > 5.5 ? (0.74 + 0.24 * stain_r(on_glass * 0.21 + glass.w * 3.0)) * GLASS_TINT : glass.x > 0.5 ? GLASS_TINT : vec3(1.0);
    }
    c.rgb += glint * glint;
#ifdef OIT_ACCUMULATE
    c = sampleColorForAccumulation(c);
#endif
    fragColor = c;
#endif
}
