// Which piece of the level is where, as tools/pieces.calx works it out for the plugin.

// Blocks along each side of a piece, and across and down the sheet they're all on.
const int SIDE = 24;
const ivec2 SHEET = ivec2(96, 216);

const int COLUMNS[4] = int[4](0, 1, 3, 2);
const int ROWS[9] = int[9](0, 1, 6, 8, 2, 3, 5, 7, 4);

// The whole number below a part.
ivec2 part_of(ivec2 at, int by) {
    return (at + by * 200000) / by - 200000;
}

// How far up a lift's car is from its place in the level: it's at the bottom of the world. Whoever is in its mirror is RAISED too low, so they're
// out of the world, where the game draws what there is at once.
const float CAR_UP = -127.0;
const float RAISED = 1.01;

// Whether a height is one down there.
bool by_a_car(float y) {
    return y < 64.0 + 0.5 * CAR_UP;
}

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

// Whether one sees from right before a computer's glass, where the plugin puts whoever uses it, by how high up that is. Nobody's eyes are
// there otherwise, and what's in their hand is in the way.
bool at_a_screen(float y) {
    return y > 65.21 && y < 65.262;
}

bool chair_at(ivec2 cell) {
    return pick(cell, 53u) % 4u == 0u;
}

bool hole_at(ivec2 cell) {
    return pick(cell, 59u) % 2u == 0u;
}

// Areas that are different from the rest are about this many blocks apart.
const int AREA = 176;
// What's in them, by one of 16 numbers: 0 for nothing else, 1 for dead lamps, 2 for standing water, 3 for tiles, 4 for a ward, 5 for
// a hotel and 6 for a cellar.
const int AREAS[16] = int[16](0, 0, 0, 0, 5, 5, 6, 1, 1, 6, 2, 2, 3, 3, 4, 4);

// Which of those it is at a place, `inside` blocks past the corner of a block, and how much of it. They fade out towards each
// other, so where the first changes the second is 0.
vec2 area_at(ivec2 cell, vec2 inside) {
    ivec2 square = (cell + AREA * 200000) / AREA - 200000;
    float first = 1e9;
    float second = 1e9;
    ivec2 nearest = square;
    for (int k = -1; k <= 1; k++) {
        for (int i = -1; i <= 1; i++) {
            ivec2 s = square + ivec2(i, k);
            ivec2 middle = s * AREA + AREA / 4 + ivec2(pick(s, 71u) % uint(AREA / 2), pick(s, 73u) % uint(AREA / 2));
            float far = length(vec2(middle - cell) - inside);
            if (far < first) {
                second = first;
                first = far;
                nearest = s;
            } else {
                second = min(second, far);
            }
        }
    }
    int what = AREAS[int(pick(nearest, 79u) % 16u)];
    return vec2(float(what), what == 0 ? 0.0 : smoothstep(8.0, 34.0, second - first));
}

// What kind of area a block is in, by the same numbers. Whole numbers only, as the plugin has to come to the same.
int kind_at(ivec2 cell) {
    ivec2 square = (cell + AREA * 200000) / AREA - 200000;
    int least = 0x7FFFFFFF;
    ivec2 nearest = square;
    for (int k = -1; k <= 1; k++) {
        for (int i = -1; i <= 1; i++) {
            ivec2 s = square + ivec2(i, k);
            ivec2 far = s * AREA + AREA / 4 + ivec2(pick(s, 71u) % uint(AREA / 2), pick(s, 73u) % uint(AREA / 2)) - cell;
            int d = far.x * far.x + far.y * far.y;
            if (d < least) {
                least = d;
                nearest = s;
            }
        }
    }
    return AREAS[int(pick(nearest, 79u) % 16u)];
}

const int FURNISHED[8] = int[8](0, 0, 0, 1, 1, 2, 2, 3);

// Which set of furniture is in the piece a block is in, or 0 for none. Most kinds of area have their own.
int set_at(ivec2 cell) {
    ivec2 piece = (cell + SIDE * 2000000) / SIDE - 2000000;
    int set = FURNISHED[int(pick(piece, 61u) % 8u)];
    if (set == 0) {
        return 0;
    }
    int area = kind_at(piece * SIDE + SIDE / 2);
    if (set == 3) {
        return area == 3 || area == 5 ? 0 : set;
    }
    return area == 3 ? 6 : area == 4 ? set + 3 : area == 5 ? 7 : area == 6 ? 8 : set;
}

// The sets of the piece a block is in and of any others that are up to 3 blocks from it. Those are two each way at most, so each
// has the four bits that its being odd or even across and down says, and what's in any of them finds its own.
int sets_around(ivec2 cell) {
    ivec2 first = (cell - 3 + SIDE * 2000000) / SIDE;
    ivec2 last = (cell + 3 + SIDE * 2000000) / SIDE;
    int all = 0;
    for (int z = first.y; z <= last.y; z++) {
        for (int x = first.x; x <= last.x; x++) {
            all |= set_at((ivec2(x, z) - 2000000) * SIDE) << ((x & 1) + (z & 1) * 2) * 4;
        }
    }
    return all;
}

int set_of(int sets, ivec2 cell) {
    ivec2 piece = (cell + SIDE * 2000000) / SIDE;
    return sets >> ((piece.x & 1) + (piece.y & 1) * 2) * 4 & 15;
}
