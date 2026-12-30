#version 330 compatibility


#define DIMENSION_MAIN


#include "/Lib/UniformDeclare.glsl"
#include "/Lib/Utilities.glsl"


void main(){
    #if !defined CAUSTICS && (!defined VFOG || !defined UNDERWATER_VFOG)
        gl_Position = vec4(-2.0, -2.0, 0.0, 1.0);
        return;
    #endif
    const float maxCausticsNormalHeight = CAUSTICS_TEX_RESOLUTION;

    vec2 texCoord = gl_Vertex.xy;
    float tile = min(screenSize.y, maxCausticsNormalHeight);
    texCoord *= min((tile + 1.0) * pixelSize, vec2(1.0));

	gl_Position = vec4(texCoord * 2.0 - 1.0, 0.0, 1.0);
}
