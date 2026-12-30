// Rain slopes from BlissReforged V2 (eclipse_rain_ripples.glsl).
// RIPPLE CODE FROM https://www.shadertoy.com/view/ldfyzl

/*

A quick experiment with rain drop ripples.

This effect was written for and used in the launch scene of the
64kB PC intro "H - Immersion", by Ctrl-Alt-Test.

 > http://www.ctrl-alt-test.fr/productions/h-immersion/
 > https://www.youtube.com/watch?v=27PN1SsXbjM

-- 
Zavie / Ctrl-Alt-Test

*/

uniform float rippleAmount;

float RainRippleFade(float rain, float skyLight, float viewDistance) {
	return rain * smoothstep(0.0, 1.0, rippleAmount)
		* (1.0 - smoothstep(10.0, 35.0, viewDistance))
		* smoothstep(0.86, 0.985, skyLight);
}

float RainRippleHash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 19.19);
	return fract((p3.x + p3.y) * p3.z);
}
vec2 RainRippleHash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 19.19);
	return fract((p3.xx + p3.yz) * p3.zy);
}
vec2 GetRainRippleSlope(in vec2 worldXZ) {
	float cellDensity = 5.0 * RIPPLE_INTENSITY;
	float sizeCompensation = cellDensity / 5.0;
	vec2 uv = worldXZ * cellDensity;
	vec2 p0 = floor(uv);
	vec2 circles = vec2(0.0);
	for (int j = -1; j <= 1; ++j) {
		for (int i = -1; i <= 1; ++i) {
			vec2 cellPos = p0 + vec2(float(i), float(j));
			vec2 p = cellPos + RainRippleHash22(cellPos);
			float t = fract(0.9 * frameTimeCounter + RainRippleHash12(cellPos));
			vec2 v = p - uv;
			float vLen = max(length(v), 0.0001);
			float d = vLen - 2.0 * t * sizeCompensation;
			const float h = 0.01;
            // Outside this interval both finite-difference taps are zero.
            if (d < -0.6-h || d > h) continue;
            float d1 = d - h;
			float d2 = d + h;
			float p1 = sin(21.0 * d1) * smoothstep(-0.6, -0.3, d1) * (1.0 - smoothstep(-0.3, 0.0, d1));
			float p2 = sin(21.0 * d2) * smoothstep(-0.6, -0.3, d2) * (1.0 - smoothstep(-0.3, 0.0, d2));
			circles += 0.5 * (v / vLen) * ((p2 - p1) / (2.0 * h) * (1.0 - t) * (1.0 - t));
		}
	}
	circles /= 9.0;
	float circlesLen = length(circles);
	circles *= circlesLen > 0.8 ? 0.8 / circlesLen : 1.0;
	return circles;
}
