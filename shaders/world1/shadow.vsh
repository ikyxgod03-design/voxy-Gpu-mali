#version 330 compatibility
#include "/lib/mobile_state.glsl"


#include "/lib/settings.glsl"

#define RENDER_SHADOW


/*
!! DO NOT REMOVE !!
This code is from Chocapic13' shaders
Read the terms of modification and sharing before changing something below please !
!! DO NOT REMOVE !!
*/

out DATA {
	float LIGHTNING;
	vec4 color;
	vec2 texcoord;
};

#ifdef END_ISLAND_LIGHT
	uniform int renderStage;
	uniform mat4 shadowModelViewInverse;
	uniform int entityId;

	#include "/lib/entities.glsl"
#endif

#include "/lib/blocks.glsl"
in vec4 mc_Entity;


//#include "/lib/Shadow_Params.glsl"

// uniform int entityId;


void main() {
	#ifdef END_ISLAND_LIGHT
		vec3 shadowViewPos = mat3(gl_ModelViewMatrix) * vec3(gl_Vertex) + gl_ModelViewMatrix[3].xyz;
		vec3 feetPlayerPos = mat3(shadowModelViewInverse) * shadowViewPos + shadowModelViewInverse[3].xyz;
	#endif


	#ifdef END_ISLAND_LIGHT
		texcoord.xy = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
		color = gl_Color;

		// hide lightning and dragon death beams
		vec3 normal = normalize(gl_NormalMatrix * gl_Normal);
		LIGHTNING = 0.0;
		if (renderStage == MC_RENDER_STAGE_ENTITIES && (entityId == ENTITY_LIGHTNING || (entityId == 0 && gl_Color.a < 0.2 && abs(normal.y) < 0.2))) LIGHTNING = 1.0;

		#ifdef PLANET_CURVATURE
			float curvature = length(feetPlayerPos.xz) / (16*8);
			feetPlayerPos.y -= curvature*curvature * CURVATURE_AMOUNT;
		#endif

		gl_Position = customShadowPerspectiveEclipse * customShadowMatrixEclipse * vec4(feetPlayerPos, 1.0);
	
  		gl_Position.z /= 6.0;

		if(mc_Entity.x == BLOCK_WATER) gl_Position = vec4(-1.0);
#else
		gl_Position = vec4(-1.0);
	#endif
}
