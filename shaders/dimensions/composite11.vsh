#include "/lib/settings.glsl"

#include "/lib/res_params.glsl"
#ifdef ER_FSR_ACTIVE
    uniform sampler2D colortex5;
    uniform vec2 texelSize;
#endif
out vec2 texcoord;


//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////

void main() {
	gl_Position = ftransform();
    #ifdef ER_FSR_ACTIVE
        // Match the actual integer history size, even on odd display dimensions.
        vec2 ratio = vec2(textureSize(colortex5,0))*texelSize;
        gl_Position.xy = (gl_Position.xy+1.0)*ratio-1.0;
    #endif
	texcoord = gl_MultiTexCoord0.xy;
}
