// Whether the camera is in the level.
//
// A player keeps the pack on wherever they are, so outside of the level everything has to look as the game has it. The level is laid out this
// far out both ways, where nobody gets in any other world, and that's how all the shaders know. plugin/slips.calx has the same.

const int MIDDLE = 2000160;
const int EDGE = 1000000;

bool in_there(ivec3 camera) {
    return max(abs(camera.x - MIDDLE), abs(camera.z - MIDDLE)) < EDGE;
}
