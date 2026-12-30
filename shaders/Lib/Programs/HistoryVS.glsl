#include "/Lib/UniformDeclare.glsl"

void main(){
    vec2 extent = vec2(1.0);
    #if defined FAST_FILTERS && (defined PROGRAM_GI_0 || IT_DIRECT_POST == 1)
        extent = HistoryExtent() * pixelSize;
    #endif
    gl_Position = vec4(gl_Vertex.xy * extent * 2.0 - 1.0, 0.0, 1.0);
}
