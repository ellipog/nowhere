// Which piece of the level is where, as tools/pieces.calx works it out for the plugin.

// Blocks along each side of a piece, and across and down the sheet they're all on.
const int SIDE = 24;
const ivec2 SHEET = ivec2(96, 216);

const int COLUMNS[4] = int[4](0, 1, 3, 2);
const int ROWS[9] = int[9](0, 1, 6, 8, 2, 3, 5, 7, 4);

// The same number for the same place.
uint pick(ivec2 at, uint salt) {
    uint h = (uint(at.x) * 374761393u) ^ (uint(at.y) * 668265263u) ^ (salt * 2246822519u);
    h = (h ^ (h >> 13)) * 1274126177u;
    h = (h ^ (h >> 16)) * 2654435769u;
    return h >> 12;
}

int west(ivec2 piece) {
    return int(pick(piece, 41u) % 2u);
}

int north(ivec2 piece) {
    return int(pick(piece, 43u) % 3u);
}

// How far it is from a block in the world to the same block on the sheet.
ivec2 to_sheet(ivec2 cell) {
    // whole numbers divide towards 0, so all of them are moved above it first
    ivec2 piece = (cell + SIDE * 2000000) / SIDE - 2000000;
    int column = COLUMNS[west(piece) * 2 + west(piece + ivec2(1, 0))];
    int row = ROWS[north(piece) * 3 + north(piece + ivec2(0, 1))];
    return (ivec2(column, row) - piece) * SIDE;
}

bool chair_at(ivec2 cell) {
    return pick(cell, 53u) % 4u == 0u;
}

bool hole_at(ivec2 cell) {
    return pick(cell, 59u) % 2u == 0u;
}

const int FURNISHED[8] = int[8](0, 0, 0, 1, 1, 2, 2, 3);

// Which set of furniture is in the piece a block is in, or 0 for none.
int set_at(ivec2 cell) {
    ivec2 piece = (cell + SIDE * 2000000) / SIDE - 2000000;
    return FURNISHED[int(pick(piece, 61u) % 8u)];
}
