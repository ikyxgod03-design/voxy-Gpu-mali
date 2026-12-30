// Adapted from BlissReforged V2. Pixel (0,0) stores player offset and time left.
const int RIPPLE_GRID=256;
const float RIPPLE_GRIDF=256.0,RIPPLE_PX=20.0,RIPPLE_DELTA=0.4,RIPPLE_GRAD_SCALE=0.5;
uniform sampler2D colortex12;
vec4 RippleFetch(in ivec2 t) {
		if (all(equal(t,ivec2(0)))) return vec4(0.0);
        if (t.x < 0 || t.y < 0 || t.x >= RIPPLE_GRID || t.y >= RIPPLE_GRID) return vec4(0.0);
		return texelFetch(colortex12, t, 0);
	}
