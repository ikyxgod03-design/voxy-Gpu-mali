#include "/lib/settings.glsl"
#include "/lib/res_params.glsl"

#include "/lib/mobile_state.glsl"

#if defined BorderFog || (defined CUMULONIMBUS_LIGHTNING && CUMULONIMBUS) > 0
	uniform sampler2D colortex4;
	#include "/lib/scene_controller.glsl"
#endif

#ifdef OVERWORLD_SHADER
	out DATA {
	flat vec3 WsunVec;
	
	};
#endif

uniform float far;
uniform float near;
uniform float dhVoxyFarPlane;
uniform float dhVoxyNearPlane;

uniform mat4 gbufferModelViewInverse;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform float sunElevation;
uniform int framemod8;
#include "/lib/TAA_jitter.glsl"

//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////

void main() {

	#ifdef OVERWORLD_SHADER
		#ifdef SMOOTH_SUN_ROTATION
			WsunVec = WsunVecSmooth;
#else
			WsunVec = normalize(mat3(gbufferModelViewInverse) * sunPosition);
		#endif


	#endif

	gl_Position = ftransform();
    #ifdef TAA_UPSCALING
        gl_Position.xy = (gl_Position.xy+1.0)*RENDER_SCALE-1.0;
    #endif
}
