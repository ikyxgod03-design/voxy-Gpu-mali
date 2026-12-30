#include "/lib/settings.glsl"
#include "/lib/res_params.glsl"

#include "/lib/mobile_state.glsl"

/*
const int colortex0Format = RGBA16F;				// low res clouds (deferred->composite2) + low res VL (composite5->composite15)
const int colortex1Format = RGBA16;					// terrain gbuffer (gbuffer->composite2)
const int colortex2Format = RGBA16F;				// forward + transparencies (gbuffer->composite4)
const int colortex3Format = R11F_G11F_B10F;			// frame buffer + bloom (deferred6->final)
const int colortex4Format = RGBA16F;				// light values and skyboxes (everything)
const int colortex6Format = R11F_G11F_B10F;			// additional buffer for bloom (composite3->final)
const int colortex7Format = RGBA8;					// Final output, transparencies id (gbuffer->composite4)
const int colortex8Format = RGBA16;					// Specular Texture, flat normals, vanilla AO

const int colortex9Format = RGBA16;					// rain (encoded rg: gbuffers_weather -> composite3), resource pack sky (rgba: gbuffers_skytextured, gbuffers_skybasic -> deferred1), combined depth quarter res (ba: composite -> wherever)

const int colortex10Format = RGBA16F;				// cloud history
const int colortex11Format = RGBA16; 				// unchanged translucents albedo, alpha and tangent normals

const int colortex12Format = RGBA16F;                // Bliss wake height, velocity, dx, dz
const int colortex13Format = RGBA16F;				// low res VL (composite5->composite15)
const int colortex14Format = RGBA16;				// rg = SSAO and SS-SSS. z = skylightmap for translucents.
const int colortex15Format = RGBA16F; // persistent scene state


*/

//no need to clear the buffers, saves a few fps
const bool colortex0Clear = false;
const bool colortex1Clear = false;
const bool colortex2Clear = true;
const bool colortex3Clear = false;
const bool colortex4Clear = false;
const bool colortex5Clear = false;
const bool colortex6Clear = false;
const bool colortex7Clear = false;
const bool colortex8Clear = false;
const bool colortex9Clear = true;
const bool colortex10Clear = false;
const bool colortex11Clear = true;
const bool colortex12Clear = false;
const bool colortex13Clear = false;
const bool colortex14Clear = true;
const bool colortex15Clear = false;

#ifdef SCREENSHOT_MODE
	/*
	const int colortex5Format = RGBA32F;			//TAA buffer (everything)
	*/
#else
	/*
	const int colortex5Format = RGBA16F;			//TAA buffer (everything)
	*/
#endif

in DATA {
	vec2 texcoord;
	flat float tempOffsets;
};

uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex3;
uniform sampler2D colortex5;
uniform sampler2D colortex6;
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;

uniform vec2 texelSize;
uniform float frameTimeCounter;
uniform float viewHeight;
uniform float viewWidth;

uniform vec3 previousCameraPosition;
uniform mat4 gbufferPreviousModelView;
uniform mat4 gbufferPreviousModelViewInverse;

uniform int hideGUI;

#ifdef DAMAGE_TAKEN_EFFECT
	uniform float CriticalDamageTaken;
#endif

#include "/lib/util.glsl"
#include "/lib/projections.glsl"


uniform int framemod8;
uniform int frameCounter;
uniform bool worldTimeChangeCheck;
#include "/lib/TAA_jitter.glsl"

vec2 decodeVec2(float a){
    const vec2 constant1 = 65535. / vec2( 256., 65536.);
    const float constant2 = 256. / 255.;
    return fract( a * constant1 ) * constant2 ;
}

float luma(vec3 color) {
	return dot(color,vec3(0.21, 0.72, 0.07));
}
float interleaved_gradientNoise(){
	return fract(52.9829189*fract(0.06711056*gl_FragCoord.x + 0.00583715*gl_FragCoord.y)+tempOffsets);
}
float triangularize(float dither)
{
    float center = dither*2.0-1.0;
    dither = center*inversesqrt(max(abs(center),1e-12));
    return clamp(dither-fsign(center),0.0,1.0);
}
vec4 fp10Dither(vec4 color ,float dither){
	const vec3 mantissaBits = vec3(6.,6.,5.);
	vec3 exponent = floor(log2(color.rgb));
	return vec4(color.rgb + dither*exp2(-mantissaBits)*exp2(exponent), color.a);
}

vec3 toClipSpace3Prev(vec3 viewSpacePosition) {
    return projMAD(gbufferPreviousProjection, viewSpacePosition) / -viewSpacePosition.z * 0.5 + 0.5;
}
vec3 tonemap(vec3 col){
	return col/(1.+luma(col));
}
vec3 invTonemap(vec3 col){
	return col/(1.-luma(col));
}
void convertHandDepth(inout float depth) {
    float ndcDepth = depth * 2.0 - 1.0;
    ndcDepth /= MC_HAND_DEPTH;
    depth = ndcDepth * 0.5 + 0.5;
}
float convertHandDepth2( float depth) {
    float ndcDepth = depth * 2.0 - 1.0;
    ndcDepth /= MC_HAND_DEPTH;
    return ndcDepth * 0.5 + 0.5;
}


#include "/lib/eclipse_lod_depth.glsl"


uniform float near;
uniform float far;
uniform float dhVoxyFarPlane;
uniform float dhVoxyNearPlane;

#include "/lib/DistantHorizons_projections.glsl"


float ld(float dist) {
    return (2.0 * near) / (far + near - dist * (far - near));
}
float DH_ld(float dist) {
    return (2.0 * dhVoxyNearPlane) / (dhVoxyFarPlane + dhVoxyNearPlane - dist * (dhVoxyFarPlane - dhVoxyNearPlane));
}
float DH_inv_ld (float lindepth){
	return -((2.0*dhVoxyNearPlane/lindepth)-dhVoxyFarPlane-dhVoxyNearPlane)/(dhVoxyFarPlane-dhVoxyNearPlane);
}

float linearizeDepthFast(const in float depth, const in float near, const in float far) {
    return (near * far) / (depth * (near - far) + far);
}
float invertlinearDepthFast(const in float depth, const in float near, const in float far) {
	return ((2.0*near/depth)-far-near)/(far-near);
}

vec3 toClipSpace3Prev_DH( vec3 viewSpacePosition, bool depthCheck ) {

	#if defined DISTANT_HORIZONS || defined VOXY
		mat4 projectionMatrix = depthCheck ? dhVoxyProjectionPrev : gbufferPreviousProjection;
   		return projMAD(projectionMatrix, viewSpacePosition) / -viewSpacePosition.z * 0.5 + 0.5;
#else
    	return projMAD(gbufferPreviousProjection, viewSpacePosition) / -viewSpacePosition.z * 0.5 + 0.5;
	#endif
}

vec3 toScreenSpace_DH_special(vec3 POS, bool depthCheck ) {

	vec4 viewPos = vec4(0.0);
	vec3 feetPlayerPos = vec3(0.0);
	vec4 iProjDiag = vec4(0.0);
	#if defined DISTANT_HORIZONS || defined VOXY
    	if (depthCheck) {
			iProjDiag = vec4(dhVoxyProjectionInverse[0].x, dhVoxyProjectionInverse[1].y, dhVoxyProjectionInverse[2].zw);

    		feetPlayerPos = POS * 2.0 - 1.0;
    		viewPos = iProjDiag * feetPlayerPos.xyzz + dhVoxyProjectionInverse[3];
			viewPos.xyz /= max(viewPos.w,1e-7);

		} else {
	#endif
			iProjDiag = vec4(gbufferProjectionInverse[0].x, gbufferProjectionInverse[1].y, gbufferProjectionInverse[2].zw);

    		feetPlayerPos = POS * 2.0 - 1.0;
    		viewPos = iProjDiag * feetPlayerPos.xyzz + gbufferProjectionInverse[3];
			viewPos.xyz /= max(viewPos.w,1e-7);
			
	#if defined DISTANT_HORIZONS || defined VOXY
		}
	#endif

    return viewPos.xyz;
}

//Modified texture interpolation from inigo quilez
vec4 smoothfilter(in sampler2D tex, in vec2 uv)
{
	vec2 textureResolution = vec2(viewWidth,viewHeight);
	uv = uv*textureResolution + 0.5;
	vec2 iuv = floor( uv );
	vec2 fuv = fract( uv );

	#ifndef SMOOTHESTSTEP_INTERPOLATION
		uv = iuv + (fuv*fuv)*(3.0-2.0*fuv);
	#endif
	#ifdef SMOOTHESTSTEP_INTERPOLATION
		uv = iuv + fuv*fuv*fuv*(fuv*(fuv*6.0-15.0)+10.0);
	#endif

	uv = (uv - 0.5)/textureResolution;
	
	return texture(tex, uv);
}
vec2 smoothfilterUV(in vec2 uv)
{
	vec2 textureResolution = vec2(viewWidth,viewHeight);
	uv = uv*textureResolution + 0.5;
	vec2 iuv = floor( uv );
	vec2 fuv = fract( uv );

	#ifndef SMOOTHESTSTEP_INTERPOLATION
		uv = iuv + (fuv*fuv)*(3.0-2.0*fuv);
	#endif
	#ifdef SMOOTHESTSTEP_INTERPOLATION
		uv = iuv + fuv*fuv*fuv*(fuv*(fuv*6.0-15.0)+10.0);
	#endif

	uv = (uv - 0.5)/textureResolution;
	
	return uv;
}
//approximation from SMAA presentation from siggraph 2016
vec3 FastCatmulRom(sampler2D colorTex, vec2 texcoord, vec4 rtMetrics, float sharpenAmount)
{
    vec2 position = rtMetrics.zw * texcoord;
    vec2 centerPosition = floor(position - 0.5) + 0.5;
    vec2 f = position - centerPosition;
    vec2 f2 = f * f;
    #if defined ER_FSR_ACTIVE && defined ER_FSR_FAST
        // At zero tension the four outer weights vanish. The remaining
        // sample is a bilinear fetch with cubic coordinates.
        if (sharpenAmount<=0.0)
            return textureLod(colorTex,(centerPosition+f2*(3.0-2.0*f))*rtMetrics.xy,0.0).rgb;
    #endif
    vec2 f3 = f * f2;
    float c = sharpenAmount;
    vec2 w0 =        -c  * f3 +  2.0 * c         * f2 - c * f;
    vec2 w1 =  (2.0 - c) * f3 - (3.0 - c)        * f2         + 1.0;
    vec2 w2 = -(2.0 - c) * f3 + (3.0 -  2.0 * c) * f2 + c * f;
    vec2 w3 =         c  * f3 -                c * f2;

    vec2 w12 = w1 + w2;
    vec2 tc12 = rtMetrics.xy * (centerPosition + w2 / w12);
    vec3 centerColor = textureLod(colorTex, vec2(tc12.x, tc12.y),0.0).rgb;
    vec2 tc0 = rtMetrics.xy * (centerPosition - 1.0);
    vec2 tc3 = rtMetrics.xy * (centerPosition + 2.0);
    vec4 color =   vec4(textureLod(colorTex, vec2(tc12.x, tc0.y ),0.0).rgb, 1.0) * (w12.x * w0.y ) +
                   vec4(textureLod(colorTex, vec2(tc0.x,  tc12.y),0.0).rgb, 1.0) * (w0.x  * w12.y) +
                   vec4(centerColor,                                      1.0) * (w12.x * w12.y) +
                   vec4(textureLod(colorTex, vec2(tc3.x,  tc12.y),0.0).rgb, 1.0) * (w3.x  * w12.y) +
                   vec4(textureLod(colorTex, vec2(tc12.x, tc3.y ),0.0).rgb, 1.0) * (w12.x * w3.y );

	return color.rgb/color.a;

}

vec3 closestToCamera5taps(vec2 texcoord, sampler2D depth)
{
	vec2 du = vec2(texelSize.x, 0.0);
	vec2 dv = vec2(0.0, texelSize.y);

	vec3 dtl = vec3(texcoord,0.) + vec3(-texelSize, 				texture(depth, texcoord - dv - du).x);
	vec3 dtr = vec3(texcoord,0.) + vec3( texelSize.x, -texelSize.y, texture(depth, texcoord - dv + du).x);
	vec3 dmc = vec3(texcoord,0.) + vec3( 0.0, 0.0, 					texture(depth, texcoord).x);
	vec3 dbl = vec3(texcoord,0.) + vec3(-texelSize.x, texelSize.y, 	texture(depth, texcoord + dv - du).x);
	vec3 dbr = vec3(texcoord,0.) + vec3( texelSize.x, texelSize.y, 	texture(depth, texcoord + dv + du).x);

	vec3 dmin = dmc;
	dmin = dmin.z > dtr.z ? dtr : dmin;
	dmin = dmin.z > dtl.z ? dtl : dmin;
	dmin = dmin.z > dbl.z ? dbl : dmin;
	dmin = dmin.z > dbr.z ? dbr : dmin;
	
	#ifdef TAA_UPSCALING
		dmin.xy = dmin.xy/RENDER_SCALE;
	#endif

	return dmin;
}

#if defined DISTANT_HORIZONS || defined VOXY
// Scaled LOD attachments and vanilla depth can have different texture sizes.
// Look up neighbours in raster pixels and never compare the two projection spaces.
vec3 eclipseClosestLod(vec2 uv, float centerZ) {
    const ivec2 taps[4] = ivec2[4](ivec2(1,-1),ivec2(-1,-1),ivec2(-1,1),ivec2(1,1));
    ivec2 p = ivec2(uv/texelSize);
    vec3 best = vec3(uv,centerZ);
    for (int k=0; k<4; ++k) {
        float d = eclipseReadLod(dhVoxyDepthTex,p+taps[k]);
        if (d < best.z) best = vec3(uv+vec2(taps[k])*texelSize,d);
    }
    best.xy /= RENDER_SCALE;
    return best;
}
#endif

#ifdef ER_FSR_ACTIVE
// Iris allocates an integer history size. Scaling interpolated UVs back by
// the fractional viewport size can skip a row mid-image on odd resolutions.
ivec2 erRasterLast() {
    return max(ivec2(floor(RENDER_SCALE/texelSize+0.499))-1,ivec2(0));
}
ivec2 erRasterPixel() {
    return min(ivec2(gl_FragCoord.xy),erRasterLast());
}
#endif

vec4 computeTAA(vec2 texcoord, bool hand){

    vec2 historyStep = 1.0/vec2(textureSize(colortex5,0));
    #ifdef ER_FSR_ACTIVE
        ivec2 erCenter = erRasterPixel();
        ivec2 erLast = erRasterLast();
        vec2 adjTC = (vec2(erCenter)+0.5)*texelSize;
        #ifndef ER_FSR_FAST
            vec2 last = (vec2(erLast)+0.5)*texelSize;
            vec2 adjTC_noJitter = clamp(adjTC,texelSize*1.5,last-texelSize);
        #endif
    #else
        vec2 last = (floor(RENDER_SCALE/texelSize+0.499)-0.5)*texelSize;
        vec2 adjTC = clamp(texcoord*RENDER_SCALE,0.5*texelSize,last);
        #ifdef TAA_UPSCALING
            vec2 adjTC_noJitter = clamp(adjTC + offsets[framemod8]*texelSize*0.5,0.5*texelSize,last);
        #else
            vec2 adjTC_noJitter = adjTC;
        #endif
    #endif

	// get previous frames position stuff for UV	
	//use velocity from the nearest texel from camera in a 3x3 box in order to improve edge quality in motion	
	#if defined DISTANT_HORIZONS || defined VOXY
		float farZ = 1.0;
        if (texture(depthtex0,adjTC).x >= 1.0)
            farZ = eclipseReadLod(dhVoxyDepthTex,ivec2(adjTC/texelSize));
        bool depthCheck = farZ < 1.0;
        vec3 closestToCamera = depthCheck ? eclipseClosestLod(adjTC,farZ)
                                          : closestToCamera5taps(adjTC,depthtex0);
        vec3 viewPos = toScreenSpace_DH_special(closestToCamera, depthCheck);
#else
		vec3 closestToCamera = closestToCamera5taps(adjTC, depthtex0);
		vec3 viewPos = toScreenSpace(closestToCamera);
	#endif
	
	// Do not translate the sky with the terrain at the far clip plane.
    // The cloud history already tracks motion of the lower deck.
    bool sky = closestToCamera.z >= 1.0;
    vec3 delta = cameraPosition - previousCameraPosition;
    vec3 playerPos = mat3(gbufferModelViewInverse) * viewPos;
    if (!sky) playerPos += gbufferModelViewInverse[3].xyz + delta;
    vec3 previousPosition = mat3(gbufferPreviousModelView) * playerPos;
    if (!sky) previousPosition += gbufferPreviousModelView[3].xyz;
    bool invalidHistory = previousPosition.z >= -0.0001 || dot(delta,delta)>256.0 || worldTimeChangeCheck;
    previousPosition.z = min(previousPosition.z,-0.0001);
	
	#if defined DISTANT_HORIZONS || defined VOXY
		previousPosition = toClipSpace3Prev_DH(previousPosition, depthCheck);
#else
		previousPosition = toClipSpace3Prev(previousPosition);
	#endif

	vec2 velocity = previousPosition.xy - closestToCamera.xy;
	
	previousPosition.xy = texcoord + (hand ? vec2(0.0) : velocity);
	
	// sample current frame, and make sure it is de-jittered
	#ifdef ER_FSR_ACTIVE
        // Resolve TAA at the input size. Only EASU reconstructs the full image.
        vec3 currentFrame = texelFetch(colortex3,erCenter,0).rgb;
    #elif defined TAA_UPSCALING
        vec3 currentFrame = smoothfilter(colortex3, adjTC_noJitter).rgb;
#else
		vec3 currentFrame = texelFetch(colortex3, ivec2(gl_FragCoord.xy), 0).rgb;
	#endif

	//reject history if off-screen and early exit
	if (invalidHistory || frameCounter < 2 || any(lessThan(previousPosition.xy,historyStep*1.5)) || any(greaterThan(previousPosition.xy,1.0-historyStep*1.5))) return vec4(currentFrame, 1.0);

	#if defined TAA_UPSCALING && !defined ER_FSR_ACTIVE
		// Interpolating neighboorhood clampling boundaries between pixels
		vec3 colMax = texture(colortex0, adjTC).rgb;
		vec3 colMin = texture(colortex6, adjTC).rgb;
    #elif defined ER_FSR_ACTIVE && defined ER_FSR_FAST
        // Use a five-texel cross for history rejection. No filtered reads
        // across the viewport boundary, even at the right and top edges.
        vec3 west  = texelFetch(colortex3,max(erCenter-ivec2(1,0),ivec2(0)),0).rgb;
        vec3 east  = texelFetch(colortex3,min(erCenter+ivec2(1,0),erLast),0).rgb;
        vec3 south = texelFetch(colortex3,max(erCenter-ivec2(0,1),ivec2(0)),0).rgb;
        vec3 north = texelFetch(colortex3,min(erCenter+ivec2(0,1),erLast),0).rgb;
        vec3 colMin = min(currentFrame,min(min(west,east),min(south,north)));
        vec3 colMax = max(currentFrame,max(max(west,east),max(south,north)));
#else
		//Assuming the history color is a blend of the 3x3 neighborhood, we clamp the history to the min and max of each channel in the 3x3 neighborhood
		vec3 col0 = currentFrame;
        #ifdef ER_FSR_ACTIVE
            // At the outermost texels, move the center as in composite5.
            if (any(lessThan(adjTC,texelSize*1.5)) || any(greaterThan(adjTC,last-texelSize)))
                col0 = texelFetch(colortex3,ivec2(adjTC_noJitter/texelSize),0).rgb;
        #endif
		vec3 col1 = textureLod(colortex3, adjTC_noJitter + vec2( texelSize.x,	 texelSize.y),0.0).rgb;
		vec3 col2 = textureLod(colortex3, adjTC_noJitter + vec2( texelSize.x,	-texelSize.y),0.0).rgb;
		vec3 col3 = textureLod(colortex3, adjTC_noJitter + vec2(-texelSize.x,	-texelSize.y),0.0).rgb;
		vec3 col4 = textureLod(colortex3, adjTC_noJitter + vec2(-texelSize.x,	 texelSize.y),0.0).rgb;
		vec3 col5 = textureLod(colortex3, adjTC_noJitter + vec2( 0.0,			 texelSize.y),0.0).rgb;
		vec3 col6 = textureLod(colortex3, adjTC_noJitter + vec2( 0.0,			-texelSize.y),0.0).rgb;
		vec3 col7 = textureLod(colortex3, adjTC_noJitter + vec2(-texelSize.x,	 		 0.0),0.0).rgb;
		vec3 col8 = textureLod(colortex3, adjTC_noJitter + vec2( texelSize.x,	 		 0.0),0.0).rgb;

		vec3 colMax = max(col0,max(col1,max(col2,max(col3, max(col4, max(col5, max(col6, max(col7, col8))))))));
		vec3 colMin = min(col0,min(col1,min(col2,min(col3, min(col4, min(col5, min(col6, min(col7, col8))))))));
		
		colMin = 0.5 * (colMin + min(col0,min(col5,min(col6,min(col7,col8)))));
		colMax = 0.5 * (colMax + max(col0,max(col5,max(col6,max(col7,col8)))));

	#endif
	
    #ifdef DAMAGE_TAKEN_EFFECT
		////// when this triggers, use current frame UV to sample history, for a funny trailing effect.
		bool criticalDamageTaken = CriticalDamageTaken > 0.01;
		if(criticalDamageTaken) previousPosition.xy = texcoord;
	#endif

	float cameraMovement = length(velocity/historyStep);
    vec3 frameHistory;
    if (cameraMovement < 0.015 || hand) {
        frameHistory = texelFetch(colortex5,ivec2(gl_FragCoord.xy),0).rgb;
    } else {
        float tension = 0.62;
        #if defined ER_FSR_ACTIVE && defined ER_FSR_FAST
            // Keep sharp history on slow pans, use a single tap on fast pans.
            tension *= 1.0-smoothstep(2.0,5.0,cameraMovement);
        #endif
        frameHistory = max(FastCatmulRom(colortex5,previousPosition.xy,vec4(historyStep,1.0/historyStep),tension),0.0);
    }
    if (any(isnan(frameHistory)) || any(isinf(frameHistory))) return vec4(currentFrame,1.0);
	vec3 clampedframeHistory = clamp(frameHistory, colMin, colMax);

	float blendingFactor = BLEND_FACTOR;
	
	blendingFactor = mix(blendingFactor,max(blendingFactor,BLEND_FACTOR_DURING_MOVEMENT),
                         smoothstep(0.04,1.8,cameraMovement));
	if (sky) blendingFactor = max(blendingFactor,mix(0.27,0.68,smoothstep(0.25,3.0,cameraMovement)));
    if(hand) blendingFactor = clamp(cameraMovement, blendingFactor, 1.0);
	
	////// Increases blending factor when far from AABB, reduces ghosting
	blendingFactor = clamp(blendingFactor + luma(abs(clampedframeHistory - frameHistory)/max(clampedframeHistory,vec3(0.001))),0.0,1.0);
	
	////// Blend current pixel with clamped history, apply fast tonemap beforehand to reduce flickering
	vec3 finalResult = invTonemap(mix(tonemap(clampedframeHistory), tonemap(currentFrame), blendingFactor));
   
    #ifdef DAMAGE_TAKEN_EFFECT
		////// when this triggers, do a funny trailing effect.
		if(criticalDamageTaken) finalResult = mix(finalResult, frameHistory, sqrt(CriticalDamageTaken)*0.8);
	#endif
	#ifdef SCREENSHOT_MODE
		// when this is on, do "infinite frame accumulation	"
		if (hideGUI == 0) return vec4(finalResult, 1.0);

		vec4 superSampledHistory = texture(colortex5, previousPosition.xy);
		vec3 superSampledResult = superSampledHistory.rgb * superSampledHistory.a + currentFrame;

		return vec4(superSampledResult/(superSampledHistory.a+1.0), superSampledHistory.a+1.0);
	#endif

	return vec4(finalResult, 1.0);
}

void main() {
/* RENDERTARGETS:5 */
	#ifdef TAA
        #ifdef ER_FSR_ACTIVE
            ivec2 maskPixel = erRasterPixel();
            vec2 taauTC = (vec2(maskPixel)+0.5)*texelSize;
        #else
            vec2 taauTC = clamp(texcoord*RENDER_SCALE, vec2(0.0), RENDER_SCALE - texelSize*2.0);
            ivec2 maskPixel = ivec2(taauTC/texelSize);
        #endif
        float dataUnpacked = decodeVec2(texelFetch(colortex1,maskPixel,0).w).y;

		bool hand = abs(dataUnpacked-0.75) < 0.01 && texture(depthtex1,taauTC).x < 1.0;
		
		vec4 color = computeTAA(texcoord, hand);

		#ifdef SCREENSHOT_MODE
			gl_FragData[0] = clamp(color, 0.0, 65000.0);
#else
			gl_FragData[0] = clamp(fp10Dither(color, triangularize(interleaved_gradientNoise())), 0.0, 65000.0);
		#endif
#else
		vec3 color = clamp(fp10Dither(vec4(texture(colortex3,texcoord).rgb,1.0), triangularize(interleaved_gradientNoise())).rgb,0.0,65000.);
		gl_FragData[0].rgb = color;
	#endif
}
