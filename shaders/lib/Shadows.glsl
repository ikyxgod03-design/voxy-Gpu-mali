// Emin's and Gri's combined ideas to stop peter panning and light leaking, also has little shadowacne so thats nice
// https://www.complementary.dev/reimagined
// https://github.com/gri573
void GriAndEminShadowFix(
	inout vec3 WorldPos,
	vec3 FlatNormal,
	float transition
){
	transition = 1.0-transition;
	transition *= transition*transition*transition*transition*transition*transition;
	float zoomLevel = mix(0.0, 0.5, transition);

	if(zoomLevel > 0.001 && isEyeInWater != 1) WorldPos = WorldPos - (	fract(WorldPos+cameraPosition - WorldPos*0.0001)*zoomLevel - zoomLevel*0.5);
}

void applyShadowBias(inout vec3 projectedShadowPosition, in vec3 playerPos, in vec3 geoNormals){

    #ifdef CUSTOM_MOON_ROTATION
        vec3 lightNormal = mat3(customShadowMatrixEclipse) * geoNormals;
    #else
        vec3 lightNormal = mat3(shadowModelView) * geoNormals;
    #endif
    #if defined OVERWORLD_SHADER
        // Receiver offset in blocks, scaled by the local footprint of a distorted texel.
        float radius = length(projectedShadowPosition.xy);
        float footprint = 2.0 * shadowDistance / float(shadowMapResolution);
        #ifdef DISTORT_SHADOWMAP
            footprint *= min(2.0, d0*k + 3.25*radius/shadowDistance);
        #endif
        float slope = sqrt(max(0.0,1.0-lightNormal.z*lightNormal.z));
        float bias = clamp(footprint*(0.22 + 1.22*slope*SHADOW_SOFTNESS),0.006,0.18);
        projectedShadowPosition += lightNormal * (lightNormal.z < 0.0 ? -bias : bias);
        projectedShadowPosition.z += 0.0035;
    #else
        float bias = 0.6*shadowDistance/float(shadowMapResolution);
        projectedShadowPosition += lightNormal*bias*(1.0+length(projectedShadowPosition.xy)*12.8/shadowDistance);
    #endif
}

// Stable, mirrored sample pairs. The single-tap mode always uses the centre.
vec2 eclipseDiskOffset(int i, int count) {
    if (count == 1) return vec2(0.0);
    if (count == 3) {
        if (i == 0) return vec2(0.0,0.82);
        return vec2(i == 1 ? 0.71014 : -0.71014,-0.41);
    }
    if (count == 2) return (i == 0 ? 1.0 : -1.0)*vec2(0.48,0.36);
    if (i == count-1 && (count & 1) == 1) return vec2(0.0);
    int j = i / 2;
    float angle = 0.39269908 + 3.14159265 * float(j)/float(count/2);
    return (i % 2 == 0 ? 1.0 : -1.0) * vec2(cos(angle),sin(angle));
}
