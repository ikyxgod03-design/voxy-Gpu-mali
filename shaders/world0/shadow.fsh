#version 330 compatibility

#include "/lib/settings.glsl"

in DATA {
	vec2 texcoord;
	vec3 color;	
	vec3 playerpos;
};

uniform sampler2D gtexture;
uniform sampler2D noisetex;

#if defined DISTANT_HORIZONS && DH_CHUNK_FADING > 1
	uniform float far;
#endif

in float LIGHTNING;
uniform float frameTimeCounter;

float blueNoise(){
  return fract(texelFetch(noisetex, ivec2(gl_FragCoord.xy)%512, 0).a + 1.0/1.6180339887 );
}

uniform int renderStage;

//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////


void main() {
	if (LIGHTNING > 0.0) discard;

	#if defined DISTANT_HORIZONS && DH_CHUNK_FADING > 1 && !defined DISTANT_HORIZONS_SHADOWMAP
		float viewDist = length(playerpos);
		float minDist = min(shadowDistance, far);

		float ditherFade = smoothstep(0.93 * minDist, minDist, viewDist);

		if (step(ditherFade, blueNoise()) == 0.0) discard;
	#endif
	
    // Terrain cutouts need a deterministic alpha test even on backends without
    // a fixed-function alpha discard. Transparent texels must never write depth.
    vec4 caster = textureLod(gtexture, texcoord.xy, 0.0);
    if (caster.a <= 0.001) discard;
    bool translucent = renderStage == MC_RENDER_STAGE_TERRAIN_TRANSLUCENT ||
                       renderStage == MC_RENDER_STAGE_ENTITIES ||
                       renderStage == MC_RENDER_STAGE_BLOCK_ENTITIES ||
                       renderStage == MC_RENDER_STAGE_NONE;
    if (!translucent && caster.a < 0.5) discard;
    #ifdef Stochastic_Transparent_Shadows
        if (translucent && caster.a < 0.999 && caster.a < blueNoise()) discard;
    #endif
    gl_FragData[0] = vec4(caster.rgb*color,caster.a);
}
