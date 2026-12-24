#version 330
#extension GL_ARB_separate_shader_objects : require

// Places the corners of pictures on the screen, and of the sun and the moon. It takes over from the game's own shader of that name so that the
// hearts, the hotbar's frame and such aren't there in the level. See hud.glsl.

#include <minecraft:globals.glsl>
#include <minecraft:dynamictransforms.glsl>
#include <minecraft:projection.glsl>
#include <backrooms:there.glsl>

layout(location = 0) in vec3 Position;
layout(location = 1) in vec2 UV0;
layout(location = 2) in vec4 Color;

layout(location = 0) out vec2 uv;
layout(location = 1) out vec4 color;
// Where it is on the screen, in the game's own pixels, and where on the picture that is, from 0 to 1 each way
layout(location = 2) out vec4 spot;
// How many of those pixels the screen has, or nothing for what's outside of the level or isn't on the screen
layout(location = 3) flat out vec2 screen;

void main() {
    gl_Position = ProjMat * ModelViewMat * vec4(Position, 1.0);
    uv = UV0;
    color = Color;
    int corner = gl_VertexIndex & 3;
    spot = vec4(Position.xy, corner > 1 ? 1.0 : 0.0, corner == 1 || corner == 2 ? 1.0 : 0.0);
    // what's in the world gets smaller further off, and the screen doesn't
    screen = in_there(CameraBlockPos) && ProjMat[3][3] == 1.0 ? ceil(2.0 / abs(vec2(ProjMat[0][0], ProjMat[1][1])) - 0.01) : vec2(0.0);
}
