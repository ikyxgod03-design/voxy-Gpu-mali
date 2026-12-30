#version 330 compatibility
// Adapted from BlissReforged V2 composite14 for Eclipse MobileGL.
/* RENDERTARGETS:12 */
#include "/lib/settings.glsl"
#include "/lib/entities.glsl"
layout(location=0) out vec4 rippleOut;
uniform int frameCounter,isEyeInWater,vehicleId;
uniform bool feetInWater,vehicleInWater,isRiding;
uniform vec3 cameraPosition,previousCameraPosition,vehicleLookVector;
uniform float frameTime;
uniform vec3 relativeEyePosition;
#include "/lib/interactionGrid.glsl"
float gK;
float gDelta;
float gDeltaTime;
float gDecay;
bool  gEmit;
bool  gBoat;
vec2  gEmitter;
vec2  gStepPx;
vec2  gBoatDir;
float gRadius;

float RippleDistFade(in vec2 px) {
	float dist = length(px - 0.5 * RIPPLE_GRIDF);
	return 1.0 - smoothstep(0.25 * RIPPLE_GRIDF, 0.49 * RIPPLE_GRIDF, dist);
}

float RippleEmit(in vec2 px) {
	if (!gEmit) return 0.0;
	vec2 rel = px - gEmitter;

	if (gBoat) {
		float t = clamp(dot(rel, gBoatDir), -0.73 * gRadius, 0.73 * gRadius);
		float d = length(rel - gBoatDir * t);
		float shape = 1.0 - smoothstep(0.7 * gRadius, gRadius, d);
		return gK * shape * (smoothstep(-0.75 * gRadius, 0.75 * gRadius, t) * 2.0 - 1.0);
	}

	vec2 segA = gEmitter - gStepPx;
	float segT = clamp(dot(px - segA, gStepPx) / max(dot(gStepPx, gStepPx), 1e-4), 0.0, 1.0);
	float d = length(px - (segA + gStepPx * segT));
	return gK * (1.0 - smoothstep(0.7 * gRadius, gRadius, d));
}

vec2 RippleStep(in vec2 st, in float sum4, in vec2 px) {
	float u = st.y + gDelta * (sum4 - 4.0 * st.x) * 0.25;
	float h = st.x + gDelta * u;
	u -= 0.0014 * gDeltaTime * h;
	u *= 1.0 - 0.006 * gDeltaTime;

	float fade = pow(RippleDistFade(px), gK);
	h *= gDecay * fade;
	u *= fade;
	h += RippleEmit(px);
	return vec2(h, u);
}

void main() {
	rippleOut = vec4(0.0);

	ivec2 t = ivec2(gl_FragCoord.xy);

    vec3 eyePosition = cameraPosition - relativeEyePosition;
    vec4 lastState = texelFetch(colortex12, ivec2(0), 0);
    vec3 previousPlayer = previousCameraPosition + lastState.xyz;
    bool initGrid = frameCounter < 2 || any(isnan(lastState)) || any(isinf(lastState));
    vec3 vel = (eyePosition - previousPlayer) / max(frameTime, 1e-3);
    vel.y *= 1.2;
    float speed = length(vel);
    #if IRIS_VERSION >= 11004
        bool riding = isRiding;
        gBoat = riding && (vehicleId == ENTITY_BOAT || vehicleId == ENTITY_SMALLSHIPS);
        gEmit = vehicleInWater || feetInWater || isEyeInWater == 1;
    #else
        // Older Iris has no foot-contact signal. Water shading also checks player height.
        bool riding = false;
        gBoat = false;
        gEmit = (speed > 0.15 || isEyeInWater == 1);
    #endif
    bool contact = gEmit && !initGrid;
    // Sign encodes previous contact. A stationary player creates only an entry impulse.
    gEmit = contact && (speed > 0.15 || lastState.w <= 0.0);
    float lifetime = initGrid ? 0.0 : (gEmit ? 2.75 : max(0.0, abs(lastState.w) - max(frameTime,0.001)));
    if (all(equal(t,ivec2(0)))) {
        rippleOut = vec4(-relativeEyePosition, contact ? max(lifetime,0.0001) : -lifetime);
        return;
    }
    // When dry, skip the entire stencil. Clear old texels so re-entry starts cleanly.
    if (lifetime <= 0.0001) return;
    {
		vec2 curCell  = floor(eyePosition.xz * RIPPLE_PX + 0.5);
		vec2 prevCell = floor(previousPlayer.xz * RIPPLE_PX + 0.5);
		ivec2 shift = ivec2(curCell - prevCell);

		bool reset = initGrid || max(abs(shift.x), abs(shift.y)) > RIPPLE_GRID * 2 / 5;

		if (!reset) {
			ivec2 s = t + shift;

			gK = clamp(frameTime * 60.0, 0.15, 2.0);
			gDelta = min(RIPPLE_DELTA * gK, 1.35);
			gDeltaTime = min(gK, 1.35);
			gDecay = pow(0.985, gK);

			float radiusBlocks = gBoat ? 0.825 : mix(0.25, 0.5, smoothstep(0.1, 13.0, speed));
			if (speed < 0.15 && riding) radiusBlocks = 0.0005;
			gRadius = max(radiusBlocks * RIPPLE_PX, 0.05);

			gEmitter = eyePosition.xz * RIPPLE_PX - curCell + 0.5 * RIPPLE_GRIDF;

			gStepPx = (eyePosition.xz - previousPlayer.xz) * RIPPLE_PX;
			if (length(gStepPx) > 60.0) gStepPx = vec2(0.0);

			#if IRIS_VERSION >= 11004
				vec2 look = vehicleLookVector.xz;
				float lookLen = length(look);
				gBoatDir = lookLen > 1e-4 ? look / lookLen : vec2(0.0, 1.0);
			#else
				gBoatDir = vec2(0.0, 1.0);
			#endif

			vec2 pxC = vec2(t) + 0.5;
			vec2 pxE = pxC + vec2( 1.0,  0.0);
			vec2 pxW = pxC + vec2(-1.0,  0.0);
			vec2 pxN = pxC + vec2( 0.0,  1.0);
			vec2 pxS = pxC + vec2( 0.0, -1.0);

            // A two-cell stencil is needed only in the interior.
            if (any(lessThan(s, ivec2(2))) || any(greaterThan(s, ivec2(RIPPLE_GRID-3))) ||
                distance(pxC,vec2(RIPPLE_GRIDF*0.5)) >= 0.495*RIPPLE_GRIDF) return;
            vec2 c  = RippleFetch(s).rg;
			vec2 e  = RippleFetch(s + ivec2( 1,  0)).rg;
			vec2 w  = RippleFetch(s + ivec2(-1,  0)).rg;
			vec2 n  = RippleFetch(s + ivec2( 0,  1)).rg;
			vec2 so = RippleFetch(s + ivec2( 0, -1)).rg;
			float ee = RippleFetch(s + ivec2( 2,  0)).r;
			float ww = RippleFetch(s + ivec2(-2,  0)).r;
			float nn = RippleFetch(s + ivec2( 0,  2)).r;
			float ss = RippleFetch(s + ivec2( 0, -2)).r;
			float ne = RippleFetch(s + ivec2( 1,  1)).r;
			float nw = RippleFetch(s + ivec2(-1,  1)).r;
			float se = RippleFetch(s + ivec2( 1, -1)).r;
			float sw = RippleFetch(s + ivec2(-1, -1)).r;

            if (length(pxC-gEmitter) > gRadius*1.8+length(gStepPx)+2.0 &&
                (dot(abs(c)+abs(e)+abs(w)+abs(n)+abs(so),vec2(1.0))
                 + abs(ee)+abs(ww)+abs(nn)+abs(ss)+abs(ne)+abs(nw)+abs(se)+abs(sw)) < 1.0e-6) return;
            vec2 c1 = RippleStep(c,  e.x + w.x + n.x + so.x, pxC);
			vec2 e1 = RippleStep(e,  ee + c.x + ne + se,     pxE);
			vec2 w1 = RippleStep(w,  c.x + ww + nw + sw,     pxW);
			vec2 n1 = RippleStep(n,  ne + nw + nn + c.x,     pxN);
			vec2 s1 = RippleStep(so, se + sw + c.x + ss,     pxS);

			vec2 c2 = RippleStep(c1, e1.x + w1.x + n1.x + s1.x, pxC);

			vec2 grad = vec2(e1.x - w1.x, n1.x - s1.x) * 0.5 * RIPPLE_GRAD_SCALE;

			c2 = clamp(c2, vec2(-20.0, -10.0), vec2(20.0, 10.0));
			grad = clamp(grad, vec2(-6.0), vec2(6.0));
			if (any(isnan(c2)) || any(isnan(grad)) || any(isinf(c2)) || any(isinf(grad))) { c2 = vec2(0.0); grad = vec2(0.0); }

			rippleOut = vec4(c2, grad);
		}
	}
}
