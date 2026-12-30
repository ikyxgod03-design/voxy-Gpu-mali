#include "/lib/settings.glsl"

#include "/lib/mobile_state.glsl"

#define EXCLUDE_WRITE_TO_LUT

uniform float skyLightLevelSmooth;


uniform sampler2D noisetex;
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;

#include "/lib/eclipse_lod_depth.glsl"


uniform sampler2D colortex0;
uniform sampler2D colortex2;
uniform sampler2D colortex3;
// uniform sampler2D colortex4;
uniform sampler2D vlNoiseTex;
uniform sampler2D colortex7;
uniform sampler2D colortex10;
uniform sampler2D colortex11;
uniform sampler2D colortex14;


in DATA {
	flat vec3 WsunVec;
	flat vec3 WrealSunVec;
	flat vec3 WmoonVec;
};

uniform vec3 sunVec;
uniform float sunElevation;

// uniform float far;
uniform float near;
uniform float dhVoxyFarPlane;
uniform float dhVoxyNearPlane;

uniform mat4 gbufferPreviousModelView;
uniform vec3 previousCameraPosition;
uniform vec3 relativeEyePosition;

#if defined VIVECRAFT
	uniform bool vivecraftIsVR;
	uniform vec3 vivecraftRelativeMainHandPos;
	uniform vec3 vivecraftRelativeOffHandPos;
	uniform mat4 vivecraftRelativeMainHandRot;
	uniform mat4 vivecraftRelativeOffHandRot;
#endif

uniform int frameCounter;
uniform float frameTimeCounter;

uniform vec2 texelSize;

uniform int isEyeInWater;
uniform float rainStrength;
uniform ivec2 eyeBrightnessSmooth;
uniform float eyeAltitude;
uniform float caveDetection;

// uniform int dhVoxyRenderDistance;
#define DHVLFOG
#define diagonal3(m) vec3((m)[0].x, (m)[1].y, m[2].z)
#define  projMAD(m, v) (diagonal3(m) * (v) + (m)[3].xyz)

#include "/lib/color_transforms.glsl"
#include "/lib/color_dither.glsl"
#include "/lib/projections.glsl"
#include "/lib/res_params.glsl"
#include "/lib/vl_grid.glsl"
#include "/lib/sky_gradient.glsl"
#include "/lib/Shadow_Params.glsl"
#include "/lib/waterBump.glsl"

#include "/lib/DistantHorizons_projections.glsl"

float DH_ld(float dist) {
    return (2.0 * dhVoxyNearPlane) / (dhVoxyFarPlane + dhVoxyNearPlane - dist * (dhVoxyFarPlane - dhVoxyNearPlane));
}
float DH_inv_ld (float lindepth){
	return -((2.0*dhVoxyNearPlane/lindepth)-dhVoxyFarPlane-dhVoxyNearPlane)/(dhVoxyFarPlane-dhVoxyNearPlane);
}

float linearizeDepthFast(const in float depth, const in float near, const in float far) {
    return (near * far) / (depth * (near - far) + far);
}

uniform float nightVision;

#ifdef OVERWORLD_SHADER
	uniform float auroraAmount;
	const bool shadowHardwareFiltering = true;
	uniform sampler2DShadow shadowtex0HW;

	#ifdef TRANSLUCENT_COLORED_SHADOWS
		uniform sampler2D shadowcolor0;
		uniform sampler2DShadow shadowtex1HW;
	#endif
	
	
	#include "/lib/scene_controller.glsl"

	#define TIMEOFDAYFOG
	#include "/lib/lightning_stuff.glsl"

	#include "/lib/volumetricClouds.glsl"

	#include "/lib/climate_settings.glsl"
	#include "/lib/overworld_fog.glsl"
#endif
#ifdef NETHER_SHADER
uniform sampler2D colortex4;
	#include "/lib/nether_fog.glsl"
#endif
#ifdef END_SHADER
uniform sampler2D colortex4;
	#include "/lib/end_fog.glsl"
#endif

#undef diagonal3
#undef projMAD
#include "/lib/util.glsl"

bool eyeInWater = isEyeInWater == 1;

float invLinZ (float lindepth){
	return -((2.0*near/lindepth)-far-near)/(far-near);
}

/*
from https://blog.demofox.org/2022/01/01/interleaved-gradient-noise-a-different-kind-of-low-discrepancy-sequence/
Copyright 2019 Alan Wolfe

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the “Software”), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED “AS IS”, WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
*/
float interleaved_gradientNoise_temporal(){
	vec2 coord = gl_FragCoord.xy + 5.588238 * float(frameCounter%64);
	float noise = fract(52.9829189*fract(0.06711056*coord.x + 0.00583715*coord.y)) ;
	return noise;
}
float interleaved_gradientNoise(){
	vec2 coord = gl_FragCoord.xy;
	float noise = fract(52.9829189*fract(0.06711056*coord.x + 0.00583715*coord.y));
	return noise;
}

float blueNoise(){
  return fract(texelFetch(noisetex, ivec2(gl_FragCoord.xy)%512, 0).a + 1.0/1.6180339887 * frameCounter );
}

float R2_dither(){
  	// #ifdef TAA
		vec2 coord = gl_FragCoord.xy + (frameCounter%40000) * 2.0;
	// #else
	// 	vec2 coord = gl_FragCoord.xy;
	// #endif
	vec2 alpha = vec2(0.75487765, 0.56984026);
	return fract(alpha.x * coord.x + alpha.y * coord.y ) ;
}

uniform float waterEnteredAltitude;
float lightSourceCheck = float(sunElevation > 1e-5)*2.0 - 1.0;

uniform vec3 fogColor;


float waterPhase(float VdotL) {
	// from https://www.desmos.com/calculator/tbl4g5bvlc

	const float ge = 100.0;
	const float gHG = -0.27;
	const float gHG2 = gHG*gHG;
	const float wk = 0.797;

	float fKN = ge / (2.0 * PI * (ge * (1.0 - VdotL) + 1.0) * log(2.0 * ge + 1.0));
	float fCS = (3.0 * (1.0 - gHG2)) / (8.0 * PI * (2.0 + gHG2)) * ((1.0 + VdotL * VdotL) / pow(1.0 + gHG2 - 2.0 * gHG * VdotL, 1.5));


	return fKN * wk + fCS * (1.0 - wk);
}

float waterPhase2(in float x)
	{
		const float g = 0.7;
		const float a = 0.9;
		float gg = g * g;
		return ((1 - gg)*(1 + a*x*x))/(4.*(1 + (a*(1 + 2*gg))/3.) * 3.1415926 * pow(1 + gg - 2*g*x,1.5));
	}

vec4 waterVolumetrics(vec3 rayStart, vec3 rayEnd, float rayLength, vec2 dither, vec3 waterCoefs, vec3 scatterCoef, vec3 ambient, vec3 lightSource, float VdotL, vec3 LPV){
	const int spCount = 8;

	vec3 start = toShadowSpaceProjected(rayStart);
	vec3 end = toShadowSpaceProjected(rayEnd);
	vec3 dV = (end-start);

	//limit ray length at 32 blocks for performance and reducing integration error
	//you can't see above this anyway
	float maxZ = min(rayLength,32.0)/(1e-8+rayLength);
	
	dV *= maxZ;
	rayLength *= maxZ;

	vec3 dVWorld = mat3(gbufferModelViewInverse) * (rayEnd - rayStart) * maxZ;

	vec3 absorbance = vec3(1.0);
	vec3 vL = vec3(0.0);
	
	#ifdef OVERWORLD_SHADER
		float phase = fogPhase(VdotL) * 5.0;
#else
		const float phase = 0.0;
	#endif

	float thing = -normalize(dVWorld).y;
	thing = clamp(thing + 0.333,0.0,1.0);
	thing = pow(1.0-pow(1.0-thing,2.0),2.0);
	thing *= 15.0;

	const float expFactor = 11.0;
	float stepRatio = exp2(log2(expFactor)/float(spCount));
    float stepWidth = (stepRatio-1.0)/(expFactor-1.0);
    float stepStart = 0.0;
    for (int i=0;i<spCount;i++) {
        float d = stepStart+stepWidth*dither.x;
        float dd = stepWidth;
        stepStart += stepWidth;
        stepWidth *= stepRatio;
		
		vec3 progressP = gbufferModelViewInverse[3].xyz + d*dVWorld;
		vec3 progressW = progressP + cameraPosition;
		
		float distanceFromWaterSurface = max(-(progressW.y - waterEnteredAltitude),0.0);

		vec3 sh = vec3(1.0);
		#ifdef OVERWORLD_SHADER
			vec3 spPos = start.xyz + dV*d;

			//project into biased shadowmap space
			#if defined DISTORT_SHADOWMAP && defined OVERWORLD_SHADER
				float distortFactor = calcDistort(spPos.xy);
#else
				float distortFactor = 1.0;
			#endif

			vec3 pos = vec3(spPos.xy*distortFactor, spPos.z);
			if (abs(pos.x) < 1.0-0.5/2048. && abs(pos.y) < 1.0-0.5/2048){
				pos = pos*vec3(0.5,0.5,0.5/6.0)+0.5;
				// sh = texture( shadowtex0HW, pos).x;

				if (pos.z < 1.0 && pos.z > 0.0) {
					#ifdef TRANSLUCENT_COLORED_SHADOWS
						sh = vec3(texture(shadowtex0HW, pos));

						if(texture(shadowtex1HW, pos) > pos.z && sh.x < 1.0){
							vec4 translucentShadow = texture(shadowcolor0, pos.xy);
							if(translucentShadow.a < 0.9) sh = normalize(translucentShadow.rgb+0.0001);
						}
#else
						sh = vec3(texture(shadowtex0HW, pos));
					#endif
				}
			}


		#endif

		float bubble = exp2(-10.0 * clamp(1.0 - length(d*dVWorld) / 16.0, 0.0,1.0));
		float caustics = max(max(waterCaustics(progressW, WsunVec, -(progressW.y - waterEnteredAltitude)), phase*0.5) * mix(0.5, 1.5, bubble), phase);

		vec3 sunAbsorbance = exp(-waterCoefs * (distanceFromWaterSurface/max(abs(WsunVec.y),0.001)));
		vec3 WaterAbsorbance = exp(-waterCoefs * (distanceFromWaterSurface + thing));

		vec3 Directlight = lightSource * sh * phase * caustics * sunAbsorbance;

		vec3 _ambient = ambient;

		// #ifdef BIOME_TINT_WATER
		// 	_ambient *= sqrt(fogColor);
		// 	Directlight *= pow(fogColor, vec3(0.01,0.01,3.75));
		// #endif

		#ifdef OVERWORLD_SHADER
			float horizontalDist = length((progressP.xz) - lightningBoltPosition.xz);
			if (horizontalDist < 250.0 && lightningBoltPosition.w > 0.0) {
				float lightningIntensity = exp(-horizontalDist * 0.02) * lightningFlash;
				_ambient = mix(_ambient, vec3(1.3,1.5,3.0) * sh, lightningIntensity);
			}
		#endif

		vec3 Indirectlight = _ambient * WaterAbsorbance;

		vec3 light = (Indirectlight + Directlight + LPV) * scatterCoef;
		
		vec3 volumeCoeff = exp(-waterCoefs * (dd*rayLength));
		vL += (light - light * volumeCoeff) / waterCoefs * absorbance;
		absorbance *= volumeCoeff;

	}

	return vec4(vL, dot(absorbance,vec3(0.333333)));
}

vec4 blueNoise(vec2 coord){
  return texelFetch(vlNoiseTex, ivec2(coord)%512 , 0) ;
}
vec2 R2_samples(int n){
	vec2 alpha = vec2(0.75487765, 0.56984026);
	return fract(alpha * n);
}

float fogPhase2(float lightPoint){
	float linear = 1.0 - clamp(lightPoint*0.5+0.5,0.0,1.0);
	float linear2 = 1.0 - clamp(lightPoint,0.0,1.0);

	float exponential = exp2(pow(linear,0.3) * -15.0 ) * 1.5;
	exponential += sqrt(exp2(sqrt(linear) * -12.5));

	return exponential;
}
//encoding by jodie
float encodeVec2(vec2 a){
    const vec2 constant1 = vec2( 1., 256.) / 65535.;
    vec2 temp = floor( a * 255. );
	return temp.x*constant1.x+temp.y*constant1.y;
}

uniform int framemod8;
#include "/lib/TAA_jitter.glsl"

float convertHandDepth(float depth) {
    float ndcDepth = depth * 2.0 - 1.0;
    ndcDepth /= MC_HAND_DEPTH;
    return ndcDepth * 0.5 + 0.5;
}

float swapperlinZ(float depth, float _near, float _far) {
    return (2.0 * _near) / (_far + _near - depth * (_far - _near));
	// l = (2*n)/(f+n-d(f-n))
	// f+n-d(f-n) = 2n/l
	// -d(f-n) = ((2n/l)-f-n)
	// d = -((2n/l)-f-n)/(f-n)

}


vec3 alterCoords(in vec3 coords, bool lighting){

	float theDistance = length(coords + (lighting ? vec3(0.0) : cameraPosition));

	coords.x = coords.x*3;

	coords.y = coords.y;

	coords.z = coords.z*3;
	
	return coords;
}

uniform float viewHeight;
uniform float viewWidth;
vec4 waterVolumetrics_alt( vec3 rayStart, vec3 rayEnd, float estEndDepth, float estSunDepth, float rayLength, float dither, vec3 waterCoefs, vec3 scatterCoef, vec3 ambient, vec3 lightSource, float VdotL){
	int spCount = rayMarchSampleCount;

	vec3 start = toShadowSpaceProjected(rayStart);
	vec3 end = toShadowSpaceProjected(rayEnd);
	vec3 dV = (end-start);

	//limit ray length at 32 blocks for performance and reducing integration error
	//you can't see above this anyway
	float maxZ = min(rayLength,12.0)/(1e-8+rayLength);
	dV *= maxZ;
	rayLength *= maxZ;
	estEndDepth *= maxZ;
	estSunDepth *= maxZ;
	
	vec3 dVWorld = mat3(gbufferModelViewInverse) * rayStart;
	vec3 wpos = dVWorld + gbufferModelViewInverse[3].xyz;
	
    #ifdef OVERWORLD_SHADER
		float phase = fogPhase(VdotL) * 5.0;
#else
		const float phase = 1.0;
	#endif

	vec3 absorbance = vec3(1.0);
	vec3 vL = vec3(0.0);
	
	float expFactor = 11.0;
	vec3 sh = vec3(1.0);

	// do this outside raymarch loop, masking the water surface is good enough
	#if defined OVERWORLD_SHADER
	#endif
	
	float thing = -normalize(dVWorld).y;
	thing = clamp(thing - 0.333,0.0,1.0);
	thing = pow(1.0-pow(1.0-thing,2.0),2.0);
	thing *= 15.0;

	float stepRatio = exp2(log2(expFactor)/float(spCount));
    float stepWidth = (stepRatio-1.0)/(expFactor-1.0);
    float stepStart = 0.0;
    for (int i=0;i<spCount;i++) {
        float d = stepStart+stepWidth*dither;
        float dd = stepWidth;
        stepStart += stepWidth;
        stepWidth *= stepRatio;

		#if defined OVERWORLD_SHADER || (defined LPV_VL_FOG_ILLUMINATION && defined IS_LPV_ENABLED && defined LPV_VL_FOG_ILLUMINATION_HANDHELD_WATER)
			vec3 progressP = gbufferModelViewInverse[3].xyz + d*dVWorld + dVWorld;
		#endif

		vec3 sh2 = sh;

		#ifdef OVERWORLD_SHADER
			vec3 spPos = start.xyz + dV*d;

			//project into biased shadowmap space
			#ifdef DISTORT_SHADOWMAP
				float distortFactor = calcDistort(spPos.xy);
#else
				float distortFactor = 1.0;
			#endif

			vec3 pos = vec3(spPos.xy*distortFactor, spPos.z);
			if (abs(pos.x) < 1.0-0.5/2048. && abs(pos.y) < 1.0-0.5/2048.){
				pos = pos*vec3(0.5,0.5,0.5/6.0)+0.5;
				// sh = texture( shadowtex0HW, pos).x;

				if (pos.z < 1.0 && pos.z > 0.0) {
					#ifdef TRANSLUCENT_COLORED_SHADOWS
						sh2 *= vec3(texture(shadowtex0HW, pos));

						if(texture(shadowtex1HW, pos) > pos.z && sh2.x < 1.0){
							vec4 translucentShadow = texture(shadowcolor0, pos.xy);
							if(translucentShadow.a < 0.9) sh2 = normalize(translucentShadow.rgb+0.0001);
						}
#else
						sh2 *= vec3(texture(shadowtex0HW, pos));
					#endif
				}
			}
		#endif

		vec3 sunAbsorbance = exp(-waterCoefs * estSunDepth * d);
		vec3 ambientAbsorbance = exp(-waterCoefs * (estEndDepth * d + thing));

		vec3 Directlight = lightSource * sh2 * phase * sunAbsorbance;

		vec3 _ambient = ambient;

		#ifdef OVERWORLD_SHADER
			float horizontalDist = length(progressP.xz - lightningBoltPosition.xz);
			if (horizontalDist < 250.0 && lightningBoltPosition.w > 0.0) {
				float lightningIntensity = exp(-horizontalDist * 0.02) * lightningFlash;
				_ambient = mix(_ambient, vec3(1.3,1.5,3.0) * sh2, lightningIntensity);
			}
		#endif


		vec3 Indirectlight = _ambient * ambientAbsorbance;

		vec3 light = (Indirectlight + Directlight) * scatterCoef;
		
		vec3 volumeCoeff = exp(-waterCoefs * dd * rayLength);
		vL += (light - light * volumeCoeff) / waterCoefs * absorbance;
		absorbance *= volumeCoeff;
	}
	
    return vec4(vL, dot(absorbance,vec3(0.333333)));
}

vec2 decodeVec2(float a){
    const vec2 constant1 = 65535. / vec2( 256., 65536.);
    const float constant2 = 256. / 255.;
    return fract( a * constant1 ) * constant2 ;
}


//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////


void main() {

	/* RENDERTARGETS:0,13 */

	gl_FragData[1] = vec4(0.0,0.0,0.0, 1.0);

	float noise_1 = interleaved_gradientNoise_temporal();
	// float noise_2 = blueNoise();
	// float noise_2 = interleaved_gradientNoise_temporal();
	vec2 bnoise = blueNoise(gl_FragCoord.xy ).rg;

	int seed = frameCounter%40000;
	vec2 r2_sequence = R2_samples(seed).xy*5.0;
	#ifdef TAA
        vec2 BN = fract(r2_sequence + bnoise);
    #else
        vec2 BN = vec2(0.5);
    #endif

	// Convert once, in pixel space. Dividing UV by texelSize again can round
    // to the wrong side of a depth edge, especially at fractional scales.
    vec2 lastCenter = max(floor(RENDER_SCALE/texelSize+0.499)-0.5,vec2(0.5));
    vec2 pixel = clamp(gl_FragCoord.xy / VL_RENDER_SCALE + vlShift(frameCounter),vec2(0.5),lastCenter);
    vec2 tc = pixel*texelSize;

    // bool iswater = texture(colortex7,tc).a > 0.99;

	ivec2 texcoord = ivec2(pixel);

	float alpha = texelFetch(colortex7,texcoord,0).a ;
	float blendedAlpha = texelFetch(colortex2, texcoord,0).a;

	bool iswater = alpha > 0.99;

	float z0 = texelFetch(depthtex0, texcoord,0).x;
	
	// z0 = depth < 0.56 ? convertHandDepth(depth) : depth;

	#if defined DISTANT_HORIZONS || defined VOXY
		float DH_z0 = 0.0;
		
		if (z0 >= 1.0) DH_z0 = eclipseReadLod(dhVoxyDepthTex,texcoord);
#else
		float DH_z0 = 0.0;
	#endif
	
	vec3 viewPos0 = toScreenSpace_DH(tc/RENDER_SCALE, z0, DH_z0);
	vec3 playerPos = mat3(gbufferModelViewInverse) * viewPos0 + gbufferModelViewInverse[3].xyz;
	vec3 playerPos_normalized = normalize(playerPos);

	// vec3 waterEpsilon = vec3(Water_Absorb_R, Water_Absorb_G, Water_Absorb_B);
	// vec3 dirtEpsilon = vec3(Dirt_Absorb_R, Dirt_Absorb_G, Dirt_Absorb_B);
	vec3 totEpsilon = vec3(Water_Absorb_R, Water_Absorb_G, Water_Absorb_B);
	vec3 scatterCoef = Dirt_Amount * vec3(Dirt_Scatter_R, Dirt_Scatter_G, Dirt_Scatter_B) / 3.14;

	vec3 directLightColor = lightSourceColorEclipse / 2400.0;

	vec3 directSunlightColor = sunColorEclipse / 2400.0;
	#ifdef CUSTOM_MOON_ROTATION
		directSunlightColor *= smoothstep(0.005, 0.09, length(WmoonVec - WrealSunVec));
	#endif

	vec3 directMoonlightColor = moonColorEclipse / 2400.0;
	#ifdef CUSTOM_MOON_ROTATION
		directMoonlightColor *= mix(0.0, 1.0, clamp(WmoonVec.y + 0.05, 0.0, 0.1)/0.1);
	#endif

	vec3 indirectLightColor = skyGroundColEclipse / 1200.0;
	vec3 indirectLightColor_dynamic = averageSkyCol_CloudsEclipse / 1200.0;

		vec4 LPV_ILLUMINATION = vec4(0.0,0.0,0.0,1.0);

	vec3 indirectLight = indirectLightColor_dynamic * skyLightLevelSmooth * ambient_brightness; 
    float minimumLightAmount = 0.02*nightVision + 0.001 * mix(MIN_LIGHT_AMOUNT_INSIDE, MIN_LIGHT_AMOUNT, clamp(skyLightLevelSmooth, 0.0, 1.0));
    indirectLight += vec3(1.0) * minimumLightAmount;
	
    vec3 indirectLight_fog = indirectLightColor * ambient_brightness; 
    indirectLight_fog += vec3(1.0) * (0.02*nightVision + 0.001 * mix(MIN_LIGHT_AMOUNT_INSIDE, MIN_LIGHT_AMOUNT, skyLightLevelSmooth));


	float cloudPlaneDistance = 0.0;


	// A refracted ray may sample this pixel from behind a nearby glass surface.
    gl_FragData[1] = vec4(0.0,0.0,0.0,1.0);
    vec4 VolumetricFog;
    #ifdef OVERWORLD_SHADER
		vec4 VolumetricClouds;
	#endif
	
	if (eyeInWater){
		vec4 underWaterFog =  waterVolumetrics(vec3(0.0), viewPos0, length(viewPos0), vec2(noise_1, BN.y), totEpsilon, scatterCoef, indirectLightColor_dynamic, directLightColor, dot(normalize(viewPos0), normalize(sunVec * lightSourceCheck)), LPV_ILLUMINATION.rgb);
		VolumetricFog = vec4(underWaterFog.rgb, 1.0);
	} else {
		#ifdef OVERWORLD_SHADER
			bool skyRay0 = z0 >= 1.0;
            #if defined DISTANT_HORIZONS || defined VOXY
                skyRay0 = skyRay0 && DH_z0 >= 1.0;
            #endif
            VolumetricClouds = GetVolumetricClouds(viewPos0, BN, WrealSunVec, WmoonVec, directSunlightColor, directMoonlightColor, indirectLightColor, cloudPlaneDistance, skyRay0);
			

			#ifdef CAVE_FOG
				#if CAVE_DETECTION < 2
					#if CAVE_DETECTION == 1
						float caveFactor = 1.0 - smoothstep(60.0, 63.0, cameraPosition.y);
#else
						const float caveFactor = 1.0;
					#endif
#else
					const float caveFactor = 0.0;
				#endif

				float skyhole = pow(clamp(1.0-pow(max(playerPos_normalized.y - 0.6,0.0)*5.0,2.0),0.0,1.0),2)* caveDetection * caveFactor;
				VolumetricClouds.rgb *= 1.0-skyhole;
				VolumetricClouds.a = mix(VolumetricClouds.a, 1.0, skyhole);
			#endif

			VolumetricFog = GetVolumetricFog(viewPos0, WsunVec, BN, directLightColor, indirectLight_fog, indirectLightColor_dynamic, cloudPlaneDistance);


			// for bloomy fog mask
			gl_FragData[1].a = VolumetricFog.a;

			VolumetricFog = vec4(VolumetricClouds.rgb * VolumetricFog.a  + VolumetricFog.rgb, VolumetricFog.a*VolumetricClouds.a);
		#endif
		
		#if defined NETHER_SHADER || defined END_SHADER
			VolumetricFog = GetVolumetricFog(viewPos0, noise_1, noise_1);


			// for bloomy fog mask
			gl_FragData[1].a = VolumetricFog.a;
		#endif
	}

	// VolumetricFog = raymarchTest(viewPos0, BN);
	// VolumetricFog = vec4(0.0,0.0,0.0,1.0);
	// VolumetricFog.rgb = vec3(0);

	gl_FragData[0] = clamp(VolumetricFog, 0.0, 65000.0);

	/// FOG BEHIND TRANSLUCENTS

	if((blendedAlpha > 0.0000011 && blendedAlpha < 1.0) || iswater){
		vec2 lightmap = decodeVec2(texelFetch(colortex14,texcoord,0).z);
		lightmap = min(max(lightmap - 0.05,0.0)*1.06,1.0);

		#ifndef OVERWORLD_SHADER
			lightmap.y = 1.0;
		#endif

		vec2 curvedLightmaps = lightmap;
		float lightmapBrightspot = min(max(lightmap.x-0.7,0.0)*3.3333,1.0);
		lightmapBrightspot *= lightmapBrightspot*lightmapBrightspot;
		float lightmapLight = 1.0-sqrt(1.0-lightmap.x);
		lightmapLight *= lightmapLight;
		curvedLightmaps.x = mix(lightmapLight, 2.5, lightmapBrightspot);
		curvedLightmaps.y = (pow(lightmap.y,15.0)*2.0 + lightmap.y*lightmap.y)/3.0;

		float z1 = texelFetch(depthtex1, texcoord,0).x;

		#if defined DISTANT_HORIZONS || defined VOXY
			float DH_z1 = 0.0;
			if (z1 >= 1.0) DH_z1 = eclipseReadLod(dhVoxyDepthTex1,texcoord);
#else
			float DH_z1 = 0.0;
		#endif

		// Depth-preserving particles and overlays cannot add a second air column.
        #ifdef OVERWORLD_SHADER
            if (!iswater && !eyeInWater && z1 == z0 && DH_z1 == DH_z0) {
                gl_FragData[1] = vec4(0.0,0.0,0.0,1.0);
                return;
            }
        #endif
        vec3 viewPos1 = toScreenSpace_DH(tc/RENDER_SCALE, z1, DH_z1);

		indirectLight = indirectLightColor_dynamic * skyLightLevelSmooth * ambient_brightness;


		if(iswater && !eyeInWater){
            #ifdef VOXY
                // Use the same deep water column as the opaque pass. Scattering
                // already limits integration to the first 12 blocks.
                if (z0>=1.0 && DH_z0<1.0 && z1>=1.0 && DH_z1>=1.0 &&
                    playerPos.y<gbufferModelViewInverse[3].y)
                    viewPos1 = viewPos0 + normalize(viewPos0)*96.0;
            #endif
            float Vdiff = distance(viewPos1, viewPos0);
			float estimatedDepth = Vdiff * abs(playerPos_normalized.y);
			float estimatedSunDepth = Vdiff / max(abs(WsunVec.y),0.01); //assuming water plane

			float lightleakfix = clamp(lightmap.y + (1.0-caveDetection),0.0,1.0);

			directLightColor *= lightleakfix;

			// #ifdef BIOME_TINT_WATER
			// 	vec4 data = texelFetch(colortex11,texcoord,0).rgba;			
			// 	bool isBlockBreaking = data.a > 0.99;
// 
// 
			// 	if(!isBlockBreaking) {
			// 		vec4 albedo = vec4(decodeVec2(data.g),decodeVec2(data.b));
			// 		scatterCoef *= 0.85 + vec3(0.35,0.35,1.0)*log(albedo.rgb + 1e-6);
			// 	}
			// #endif

			indirectLight *= curvedLightmaps.y;

			indirectLight += mix(MIN_LIGHT_AMOUNT * 0.004 + nightVision*0.02, MIN_LIGHT_AMOUNT_INSIDE * 0.004 + nightVision*0.02, 1.0 - lightmap.y);

			indirectLight += vec3(TORCH_R,TORCH_G,TORCH_B)	* curvedLightmaps.x  * TORCH_AMOUNT * blendedAlpha;

			VolumetricFog = waterVolumetrics_alt(viewPos0, viewPos1, estimatedDepth, estimatedSunDepth, Vdiff, noise_1, totEpsilon, scatterCoef, indirectLight, directLightColor, dot(normalize(viewPos0), normalize(sunVec*lightSourceCheck)));
		} else {
			#if defined OVERWORLD_SHADER
				vec4 frontMedium = VolumetricFog;
                bool skyRay1 = z1 >= 1.0;
            #if defined DISTANT_HORIZONS || defined VOXY
                skyRay1 = skyRay1 && DH_z1 >= 1.0;
            #endif
            VolumetricClouds = GetVolumetricClouds(viewPos1, BN, WrealSunVec, WmoonVec, directSunlightColor, directMoonlightColor, indirectLightColor, cloudPlaneDistance, skyRay1);

		
				VolumetricFog = GetVolumetricFog(viewPos1, WsunVec, BN, directLightColor, indirectLight_fog, indirectLightColor_dynamic, cloudPlaneDistance);

				VolumetricFog = vec4(VolumetricClouds.rgb*VolumetricFog.a + VolumetricFog.rgb, VolumetricFog.a*VolumetricClouds.a);
                // The front medium is applied once in composite4 after glass blending.
                if (!eyeInWater) {
                    float invFront = 1.0/max(frontMedium.a,0.001);
                    VolumetricFog.rgb = max(VolumetricFog.rgb-frontMedium.rgb,vec3(0.0))*invFront;
                    VolumetricFog.a = clamp(VolumetricFog.a*invFront,0.0,1.0);
                }
			#endif
			
			#if defined NETHER_SHADER || defined END_SHADER
				VolumetricFog = GetVolumetricFog(viewPos1, noise_1, noise_1);
			#endif
		}
		
		gl_FragData[1] = clamp(VolumetricFog, 0.0, 65000.0);
	}
}
