// Full-resolution pixel units. A full-size volumetric buffer needs no shift.
vec2 vlShift(int frame) {
    #ifdef TAA
        vec2 phase = vec2(float(frame & 1), float(((frame >> 1) ^ frame) & 1));
        return (phase - 0.5) * min(1.0,1.0 / VL_RENDER_SCALE - 1.0);
    #else
        return vec2(0.0);
    #endif
}
