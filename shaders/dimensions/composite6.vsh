#include "/lib/util.glsl"
#include "/lib/settings.glsl"

out DATA {
	vec2 texcoord;
	flat float tempOffsets;
};

uniform sampler2D colortex4;
uniform int frameCounter;


uniform int framemod8;
#include "/lib/TAA_jitter.glsl"

void main() {

	gl_Position = ftransform();
	texcoord = gl_MultiTexCoord0.xy;

	tempOffsets = HaltonSeq2(frameCounter%10000);

    // Cover the full TAA target, resized by Iris when FSR is enabled.

}
