// BlissReforged V2 interaction field. Consume the previous completed simulation.
#include "/lib/interactionGrid.glsl"
bool RippleSample(in vec3 worldPos, out vec4 waves) {
	vec4 state = texelFetch(colortex12, ivec2(0), 0);
    waves = vec4(0.0);
    if (!(abs(state.w) > 0.0001)) return false;
    vec3 previousPlayer = previousCameraPosition + state.xyz;
    vec2 prevCell = floor(previousPlayer.xz * RIPPLE_PX + 0.5);
	vec2 gp = worldPos.xz * RIPPLE_PX - prevCell + 0.5 * RIPPLE_GRIDF;
	if (clamp(gp, vec2(2.0), vec2(RIPPLE_GRIDF - 2.0)) != gp) return false;
    // Half-float color attachments are linearly filtered. Use one interpolated read.
    waves = textureLod(colortex12, gp / RIPPLE_GRIDF, 0.0);
	return true;
}

// Apply the same height-weighted slope before Eclipse reflection and refraction.
vec2 blissWake(vec3 worldPos, vec3 playerEye) {
    if (abs(playerEye.y - worldPos.y) >= 2.5 ||
        any(greaterThan(abs(playerEye.xz-worldPos.xz),vec2(7.0)))) return vec2(0.0);
    vec4 field;
    if (!RippleSample(worldPos,field)) return vec2(0.0);
    return -field.zw * min(sqrt(sqrt(abs(field.x))),1.0) * BLISS_WAKE_STRENGTH;
}
