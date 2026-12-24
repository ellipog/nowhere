// How far somebody is into a wall that they walk through. pieces.glsl and sheet.glsl have to be included before.

bool wall_there(sampler2D atlas, ivec2 corner, ivec2 cell) {
    ivec2 c = (cell + to_sheet(cell)) % SHEET;
    c += SHEET * ivec2(lessThan(c, ivec2(0)));
    return (int(texelFetch(atlas, corner + PLAN + ivec2(c.x * 4, c.y), 0).b * 255.0 + 0.5) & 16) != 0;
}

// Blocks from the nearest open side of the block of wall they're in, or 0 where there's no wall.
float into_a_wall(sampler2D atlas, ivec2 corner, ivec2 cell, vec2 inside) {
    if (!wall_there(atlas, corner, cell)) {
        return 0.0;
    }
    float far = 1.0;
    far = wall_there(atlas, corner, cell + ivec2(1, 0)) ? far : min(far, 1.0 - inside.x);
    far = wall_there(atlas, corner, cell - ivec2(1, 0)) ? far : min(far, inside.x);
    far = wall_there(atlas, corner, cell + ivec2(0, 1)) ? far : min(far, 1.0 - inside.y);
    far = wall_there(atlas, corner, cell - ivec2(0, 1)) ? far : min(far, inside.y);
    return far;
}
