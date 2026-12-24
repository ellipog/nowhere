// The computers' programs. Made by tools/build.calx.

const ivec2 PROGRAM_SHEET = ivec2(2560, 3328);
const int ROWS_FROM = 96;
const int ROWS_DOWN = 160;

const int LOOK_GREEN = 0;
const int LOOK_AMBER = 1;
const int LOOK_WHITE = 2;
const int LOOK_COLOR = 3;
const int LOOK_PAPER = 4;
const int SHOWS_MAP = 1;
const int SHOWS_CAMERA = 2;
const int SHOWS_DEFRAG = 3;
const int SHOWS_PONG = 4;
const int SHOWS_HEART = 5;
const int SHOWS_HALL = 6;
const int SHOWS_LAND = 7;
const int SHOWS_STARS = 8;
const int SHOWS_LOGO = 9;

// Each one's first row, the first of when it shows what, how many tenths of a second it takes, and how it looks.
const ivec4 PROGRAMS[25] = ivec4[25](ivec4(0, 50, 306, 0), ivec4(24, 51, 683, 0), ivec4(75, 53, 441, 1), ivec4(95, 54, 429, 2), ivec4(135, 55, 677, 4), ivec4(168, 57, 303, 2), ivec4(217, 58, 342, 1), ivec4(289, 59, 404, 0), ivec4(310, 60, 329, 0), ivec4(401, 61, 523, 3), ivec4(415, 63, 240, 3), ivec4(483, 64, 318, 3), ivec4(537, 65, 600, 3), ivec4(554, 67, 302, 3), ivec4(622, 68, 526, 0), ivec4(647, 70, 600, 16), ivec4(664, 72, 340, 34), ivec4(732, 73, 1200, 51), ivec4(749, 76, 1200, 66), ivec4(766, 79, 600, 96), ivec4(783, 81, 600, 115), ivec4(868, 83, 600, 130), ivec4(885, 85, 600, 147), ivec4(902, 87, 600, 83), ivec4(919, 89, 288, 1));

// Which one a computer runs, in an office and in the ward.
const int OFFICE[64] = int[64](0, 0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 5, 5, 5, 6, 6, 6, 7, 7, 8, 8, 8, 9, 9, 9, 10, 10, 10, 11, 11, 12, 12, 12, 13, 13, 13, 14, 14, 15, 15, 15, 15, 16, 16, 16, 16, 17, 17, 17, 18, 18, 19, 19, 20, 20, 20, 21, 22, 22);
const int WARD[64] = int[64](0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 9, 9, 9, 10, 11, 11, 12, 13, 13, 14, 14, 15, 15, 16, 16, 16, 17, 17, 18, 19, 20, 20, 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 24, 24, 24, 24, 24, 24, 24, 24, 24, 24, 24, 24);
