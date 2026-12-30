#include "/lib/settings.glsl"

#include "/lib/mobile_state.glsl"

#ifdef OVERWORLD_SHADER
  in DATA {
    flat vec3 WsunVec;

  };
#endif

uniform sampler2D noisetex;
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;

#include "/lib/eclipse_lod_depth.glsl"


uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex3;
uniform sampler2D colortex4;
uniform sampler2D colortex5;
uniform sampler2D vlNoiseTex;
uniform sampler2D colortex7;
uniform sampler2D colortex8;
uniform sampler2D colortex9;
uniform sampler2D colortex10;
uniform sampler2D colortex11;
uniform sampler2D colortex13;
uniform sampler2D colortex14;
uniform vec2 texelSize;

uniform float viewHeight;
uniform float viewWidth;
uniform float nightVision;
uniform float fogEnd;
uniform vec3 fogColor;
uniform vec3 sunVec;
uniform float frameTimeCounter;
uniform int frameCounter;
uniform bool worldTimeChangeCheck;
uniform float far;
uniform float near;
uniform float farPlane;
uniform float dhVoxyNearPlane;
uniform float dhVoxyFarPlane;

uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferModelView;
uniform mat4 gbufferPreviousModelView;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferProjection;
uniform mat4 gbufferPreviousProjection;
uniform vec3 cameraPosition;
uniform vec3 previousCameraPosition;

uniform int hideGUI;
uniform int dhVoxyRenderDistance;
uniform int isEyeInWater;
uniform ivec2 eyeBrightnessSmooth;
uniform ivec2 eyeBrightness;
uniform float rainStrength;
uniform float blindness;
uniform float darknessFactor;
uniform float darknessLightFactor;
uniform float caveDetection;
uniform float sunElevation;

  uniform int worldDay;


#include "/lib/waterBump.glsl"
#include "/lib/res_params.glsl"
#include "/lib/vl_grid.glsl"

#ifdef OVERWORLD_SHADER
  #include "/lib/climate_settings.glsl"
#endif

#include "/lib/sky_gradient.glsl"

#if RAINBOW > 0 && defined OVERWORLD_SHADER
  uniform float rainbowAmount;
  #include "/lib/hsv.glsl"
#endif

uniform float eyeAltitude;

#define diagonal3(m) vec3((m)[0].x, (m)[1].y, m[2].z)
#define  projMAD(m, v) (diagonal3(m) * (v) + (m)[3].xyz)

// float ld(float depth) {
//     return 1.0 / (zMults.y - depth * zMults.z);		// (-depth * (far - near)) = (2.0 * near)/ld - far - near
// }

float convertHandDepth(float depth) {
    float ndcDepth = depth * 2.0 - 1.0;
    ndcDepth /= MC_HAND_DEPTH;
    return ndcDepth * 0.5 + 0.5;
}

float linearize(float dist) {
  return (2.0 * near) / (far + near - dist * (far - near));
}

float luma(vec3 color) {
	return dot(color,vec3(0.21, 0.72, 0.07));
}

vec3 toLinear(vec3 sRGB){
	return sRGB * (sRGB * (sRGB * 0.305306011 + 0.682171111) + 0.012522878);
}

vec3 toScreenSpace(vec3 p) {
	vec4 iProjDiag = vec4(gbufferProjectionInverse[0].x, gbufferProjectionInverse[1].y, gbufferProjectionInverse[2].zw);
    vec3 playerPos = p * 2. - 1.;
    vec4 fragposition = iProjDiag * playerPos.xyzz + gbufferProjectionInverse[3];
    return fragposition.xyz / fragposition.w;
}

#include "/lib/DistantHorizons_projections.glsl"

float interleaved_gradientNoise_temporal(){
	#ifdef TAA
		return fract(52.9829189*fract(0.06711056*gl_FragCoord.x + 0.00583715*gl_FragCoord.y ) + 1.0/1.6180339887 * frameCounter);
#else
		return fract(52.9829189*fract(0.06711056*gl_FragCoord.x + 0.00583715*gl_FragCoord.y ) + 1.0/1.6180339887);
	#endif
}

float interleaved_gradientNoise(){
	vec2 coord = gl_FragCoord.xy;
	float noise = fract(52.9829189*fract(0.06711056*coord.x + 0.00583715*coord.y));
	return noise;
}

float R2_dither(){
	vec2 coord = gl_FragCoord.xy ;

	#ifdef TAA
		coord +=  (frameCounter%40000) * 2.0;
	#endif
	
	vec2 alpha = vec2(0.75487765, 0.56984026);
	return fract(alpha.x * coord.x + alpha.y * coord.y ) ;
}

float blueNoise(){
	#ifdef TAA
  		return fract(texelFetch(noisetex, ivec2(gl_FragCoord.xy)%512, 0).a + 1.0/1.6180339887 * frameCounter);
#else
		return fract(texelFetch(noisetex, ivec2(gl_FragCoord.xy)%512, 0).a + 1.0/1.6180339887);
	#endif
}

vec4 blueNoise(vec2 coord){
  return texelFetch(vlNoiseTex, ivec2(coord)%512 , 0) ;
}

vec3 normVec (vec3 vec){
	return vec*inversesqrt(dot(vec,vec));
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

vec2 decodeVec2(float a){
    const vec2 constant1 = 65535. / vec2( 256., 65536.);
    const float constant2 = 256. / 255.;
    return fract( a * constant1 ) * constant2 ;
}

vec3 decode (vec2 encn){
    vec3 n = vec3(0.0);
    encn = encn * 2.0 - 1.0;
    n.xy = abs(encn);
    n.z = 1.0 - n.x - n.y;
    n.xy = n.z <= 0.0 ? (1.0 - n.yx) * sign(encn) : encn;
    return clamp(normalize(n.xyz),-1.0,1.0);
}

vec3 worldToView(vec3 worldPos) {
    vec4 pos = vec4(worldPos, 0.0);
    pos = gbufferModelView * pos;
    return pos.xyz;
}

vec3 viewToWorld(vec3 viewPosition) {
    vec4 pos;
    pos.xyz = viewPosition;
    pos.w = 0.0;
    pos = gbufferModelViewInverse * pos;
    return pos.xyz;
}

vec2 clampUV(in vec2 uv, vec2 texcoord){
  // return uv;

  // get the gradient when a refracted axis and non refracted axis go above 1.0 or below 0.0
  // use this gradient to lerp between refracted and non refracted uv
  // the goal of this is to stretch the uv back to normal when the refracted image exposes off screen uv
  // emphasis on *stretch*, as i want the transition to remain looking like refraction, not a sharp cut.

  float vignette = max(uv.x * texcoord.x, 0.0);
  vignette = max(uv.y * texcoord.y, vignette);
  vignette = max((uv.x-1.0) * (texcoord.x-1.0), vignette);
  vignette = max((uv.y-1.0) * (texcoord.y-1.0), vignette);
  vignette *= vignette*vignette*vignette*vignette;

  return clamp(mix(uv, texcoord, vignette),0.0,0.9999999);
}

vec3 doRefractionEffect( inout vec2 passTexcoord, vec2 normal, float linearDistance, bool isReflectiveEntity, bool underwater){
  // correct normal directions to match texcoord directions (right facing X, up facing Y)
  normal.y = -normal.y;
  vec2 texcoord = passTexcoord;

  if (all(equal(normal,vec2(0.0)))) return texelFetch(colortex3,ivec2(gl_FragCoord.xy),0).rgb;
  vec3 color = vec3(0.0);

  float refractAmount = float(FAKE_REFRACTION_AMOUNT)/4.0;
  float dispersionAmount = float(FAKE_DISPERSION_AMOUNT)/4.0;
  float smudgeAmount = float(REFRACTION_SMUDGE_AMOUNT)/4.0;

  refractAmount *= 0.5 / (1.0 + pow(linearDistance,0.8) * (underwater ? 0.1 : 1.0));
  if(isReflectiveEntity) refractAmount *= 0.5;

  dispersionAmount *= 0.035;
  smudgeAmount *= 0.035;

  vec2 dispersion = (clamp(normal, -0.2, 0.2) / 0.2);
  
  #if REFRACTION_SMUDGE_AMOUNT > 0
    vec2 smudge = smudgeAmount * dispersion * (blueNoise()-0.5);
#else
    vec2 smudge = vec2(0.0, 0.0);
  #endif

  dispersion *= dispersionAmount;

  #if FAKE_DISPERSION_AMOUNT > 0
    // do not offset texcoord if alpha is 1.0
    refractAmount *= min(  decodeVec2(texelFetch(colortex11, ivec2(clampUV(texcoord - ((normal + dispersion) + smudge)*refractAmount, texcoord)/texelSize),0).b).g,
                           decodeVec2(texelFetch(colortex11, ivec2(clampUV(texcoord - ((normal - dispersion) + smudge)*refractAmount, texcoord)/texelSize),0).b).g  ) > 0.0 ? 1.0 : 0.0;

    // create offsets
    vec2 offsetTexcoord = clampUV(texcoord - (normal + smudge)*refractAmount, texcoord);
    passTexcoord = offsetTexcoord;

    // sample color with offsetted texcoord. in this case, the red and blue channels have offsets in opposite directions for a dispersion effect.
    color.g = texture(colortex3, offsetTexcoord).g;

    offsetTexcoord = clampUV(texcoord - ((normal + dispersion) + smudge)*refractAmount, texcoord);
    color.r = texture(colortex3, offsetTexcoord).r;

    offsetTexcoord = clampUV(texcoord - ((normal - dispersion) + smudge)*refractAmount, texcoord);
    color.b = texture(colortex3, offsetTexcoord).b;
#else
    // do not offset texcoord if alpha is 1.0
    refractAmount *= decodeVec2(texelFetch(colortex11, ivec2(clampUV(texcoord - (normal + smudge)*refractAmount, texcoord)/texelSize),0).b).g > 0.0 ? 1.0 : 0.0; 

    // create offsets
    vec2 offsetTexcoord = clampUV(texcoord - (normal + smudge)*refractAmount, texcoord);
    passTexcoord = offsetTexcoord;

    // sample color with distorted texcoords
    color.rgb = texture(colortex3, offsetTexcoord).rgb;
  #endif

  return color;
}

vec3 toClipSpace3Prev(vec3 viewSpacePosition) {
    return projMAD(gbufferPreviousProjection, viewSpacePosition) / -viewSpacePosition.z * 0.5 + 0.5;
}

vec3 toClipSpace3Prev_DH( vec3 viewSpacePosition, bool depthCheck ) {

	#if defined DISTANT_HORIZONS || defined VOXY
		mat4 projectionMatrix = depthCheck ? dhVoxyProjectionPrev : gbufferPreviousProjection;
   		return projMAD(projectionMatrix, viewSpacePosition) / -viewSpacePosition.z * 0.5 + 0.5;
#else
    	return projMAD(gbufferPreviousProjection, viewSpacePosition) / -viewSpacePosition.z * 0.5 + 0.5;
	#endif
}

// The low-res buffer occupies the lower-left of the render target.
// Use pixel centers in that rectangle. Never fetch a texel in its unused area.
vec4 eclipseCloudResolve(vec2 fragcoord, sampler2D field, out float edge,
                          float ref, sampler2D depth, bool hand, const int channel,
                          out vec4 lo, out vec4 hi) {
    vec2 shift = vlShift(frameCounter);
    vec2 grid = (fragcoord-shift) * VL_RENDER_SCALE - 0.5;
    vec2 sub = fract(grid);
    ivec2 base = ivec2(floor(grid));
    ivec2 maxDepth = max(ivec2(RENDER_SCALE / texelSize + 0.499) - 1, ivec2(0));
    ivec2 last = max(ivec2(RENDER_SCALE * VL_RENDER_SCALE / texelSize + 0.499) - 1, ivec2(0));
    vec4 sum = vec4(0.0);
    float total = 0.0;
    edge = 0.0;
    lo = vec4(65000.0);
    hi = vec4(0.0);
    #if defined DISTANT_HORIZONS || defined VOXY
        float threshold = hand ? 0.0015 : 0.0038;
    #else
        float threshold = hand ? 0.003 : max(0.005, ref * 0.04);
    #endif
    for (int i=0; i<4; i++) {
        ivec2 o = ivec2(i & 1, i >> 1);
        ivec2 q = clamp(base + o, ivec2(0), last);
        vec2 bilinear = mix(1.0-sub, sub, vec2(o));
        ivec2 dp = clamp(ivec2((vec2(q)+0.5)/VL_RENDER_SCALE + shift), ivec2(0),maxDepth);
        #if defined DISTANT_HORIZONS || defined VOXY
            float z = texelFetch(depth,dp,0)[channel];
        #else
            float z = linearize(texelFetch(depth, dp, 0).r);
        #endif
        float diff = abs(z - ref);
        float reject = smoothstep(threshold, threshold*2.0, diff);
        edge = max(edge, reject * min(1.0, 6.0*bilinear.x*bilinear.y));
        vec4 c = texelFetch(field, q, 0);
        // At a silhouette the central tap can have the wrong depth and
        // all matching neighbours can have exactly zero bilinear weight.
        float w = max(bilinear.x*bilinear.y,0.0002)*(1.0-reject);
        sum += c*w;
        total += w;
        if (reject < 0.99) {
            lo = min(lo,c);
            hi = max(hi,c);
        }
    }
    vec4 resolved = sum/max(total,0.000001);
    // No matching depth at a thin foreground silhouette. Avoid sky light leaking in.
    if (total < 0.0001) {
        resolved = vec4(0.0,0.0,0.0,1.0);
        hi = lo = resolved;
        edge = 1.0;
    }
    return resolved;
}

vec4 bilateralUpsample(vec2 fragcoord, sampler2D field, out float edge, float ref,
                       sampler2D depth, bool hand, const int channel) {
    vec4 lo,hi;
    return eclipseCloudResolve(fragcoord, field, edge, ref, depth, hand, channel, lo, hi);
}

vec4 VLTemporalFiltering(vec3 playerPosIn, float ref, sampler2D depth, bool hand, bool skyPixel) {
    float edge;
    vec4 lo,hi;
    vec4 current = eclipseCloudResolve(gl_FragCoord.xy, colortex0, edge, ref, depth, hand, 2, lo, hi);
    if (frameCounter < 2 || edge > 0.99 || hand || worldTimeChangeCheck) return current;
    vec3 delta = cameraPosition-previousCameraPosition;
    if (dot(delta,delta)>256.0) return current;
    vec3 player = playerPosIn + delta;
    // A distant sky rotates with the view but does not slide with nearby blocks.
    if (skyPixel) {
        player = playerPosIn - gbufferModelViewInverse[3].xyz;
        #if defined OVERWORLD_SHADER && defined CloudLayer0
            // Approximate the depth of the lower deck only where it is visible.
            // Fade to rotation-only reprojection close to or within the deck.
            float altitude = CloudLayer0_height-cameraPosition.y;
            float factor = smoothstep(6.0,65.0,altitude)*smoothstep(0.20,0.88,1.0-current.a);
            player += delta * (factor*max(player.y,0.0)/max(altitude+0.22*CloudLayer0_tallness,1.0));
        #endif
    }
    vec3 oldView = mat3(gbufferPreviousModelView)*player + (skyPixel ? vec3(0.0) : gbufferPreviousModelView[3].xyz);
    if (oldView.z >= -0.0001) return current;
    #if defined VOXY || defined DISTANT_HORIZONS
        bool lodPixel = !skyPixel && texelFetch(depthtex0,ivec2(gl_FragCoord.xy),0).x >= 1.0;
        vec2 prior = toClipSpace3Prev_DH(oldView,lodPixel).xy;
    #else
        vec2 prior = toClipSpace3Prev(oldView).xy;
    #endif
    vec2 uv = prior*RENDER_SCALE;
    if (any(lessThan(uv,texelSize)) || any(greaterThan(uv,RENDER_SCALE-texelSize))) return current;
    vec4 history = textureLod(colortex10, uv, 0.0);
    if (any(isnan(history)) || any(isinf(history))) return current;
    // Give stationary atmospheric noise a little latitude while keeping
    // a strict local envelope during disocclusion.
    vec4 spread = (hi-lo)*0.09*(1.0-edge);
    vec4 limited = clamp(history,lo-spread,hi+spread);
    vec2 velocity = (uv - gl_FragCoord.xy*texelSize)/texelSize;
    float motion = smoothstep(0.35,7.0,length(velocity));
    float change = smoothstep(0.02,0.13,abs(limited.a-history.a));
    vec2 phase = abs(fract((gl_FragCoord.xy-vlShift(frameCounter))*VL_RENDER_SCALE)-0.5);
    float center = 1.0-smoothstep(0.0,0.5,max(phase.x,phase.y));
    float still = skyPixel ? mix(0.105,0.31,center) : 0.145;
    float fresh = mix(still, skyPixel ? 0.72 : 0.82, max(motion,max(change,edge)));
    return clamp(mix(limited, current, fresh),0.0,65000.0);
}

uniform float waterEnteredAltitude;

void blendAllFogTypes( inout vec3 color, inout float bloomyFogMult, vec4 volumetrics, float linearDistance, vec3 playerPos, vec3 cameraPosition, bool isSky, bool isLightning){

  // blend cave fog
  #if defined OVERWORLD_SHADER && defined CAVE_FOG
    if (isEyeInWater == 0 && eyeAltitude < 1500){
      vec3 cavefogCol = vec3(CaveFogColor_R, CaveFogColor_G, CaveFogColor_B) * 0.3;
      cavefogCol *= 1.0-pow(1.0-pow(1.0 - max(1.0 - linearDistance/far,0),2),CaveFogFallOff);
      cavefogCol *= exp(-7.0*clamp(playerPos.y*0.5+0.5,0,1)) * 0.999 + 0.001;

      float skyhole = pow(clamp(1.0-pow(max(playerPos.y - 0.6,0.0)*5.0,2.0),0.0,1.0),2);

      #if CAVE_DETECTION < 2
        #if CAVE_DETECTION == 1
          float caveFactor = 1.0 - smoothstep(60.0, 63.0, cameraPosition.y);
#else
          const float caveFactor = 1.0;
        #endif
#else
        const float caveFactor = 0.0;
      #endif

      color.rgb = mix(color.rgb + cavefogCol * caveDetection, cavefogCol, isSky ? skyhole * caveDetection * caveFactor: 0.0);
    }
  #endif

  /// water absorption; it is completed when volumetrics are blended.
  if(isEyeInWater == 1){
    vec3 totEpsilon = vec3(Water_Absorb_R, Water_Absorb_G, Water_Absorb_B);
		vec3 scatterCoef = Dirt_Amount * vec3(Dirt_Scatter_R, Dirt_Scatter_G, Dirt_Scatter_B) / 3.14;

	  float distanceFromWaterSurface = playerPos.y + 1.0 + (cameraPosition.y - waterEnteredAltitude)/waterEnteredAltitude;
    distanceFromWaterSurface = clamp(distanceFromWaterSurface,0,1);

    vec3 transmittance = exp(-totEpsilon * linearDistance);
    color.rgb *= transmittance;

    vec3 transmittance2 = exp(-totEpsilon * 50.0);
    float fogfade = 1.0 - max((1.0 - linearDistance / min(far, 16.0*7.0) ),0);
    color.rgb += (transmittance2 * scatterCoef) * fogfade;
    
    bloomyFogMult *= dot(transmittance,vec3(0.3333))*0.75 + 0.25;
  }

  /// blend volumetrics
  if(!isLightning) color = color * volumetrics.a;
  color += volumetrics.rgb;
  
  // make bloomy fog only work outside of the overworld (unless underwater)
  #if !defined OVERWORLD_SHADER
    bloomyFogMult = min(bloomyFogMult, volumetrics.a);
  #endif

  // blend vanilla fogs (blindness, darkness, lava, powdered snow)
  if(isEyeInWater > 1 || blindness > 0 || darknessFactor > 0){
    float enviornmentFogDensity = 1.0 - clamp(linearDistance/fogEnd,0,1);
    enviornmentFogDensity = 1.0 - enviornmentFogDensity*enviornmentFogDensity;
    enviornmentFogDensity *= enviornmentFogDensity;
    enviornmentFogDensity =  mix(enviornmentFogDensity, 1.0, min(darknessLightFactor*2.0,1));

    color = mix(color, toLinear(fogColor), enviornmentFogDensity);
  }
}

void blendForwardRendering( inout vec3 color, vec4 translucentShader ){
  // REMEMBER that forward rendered color is written as color.rgb/10.0, invert it.
  if(translucentShader.a > 0) {
    color = color * (1.0 - translucentShader.a) + translucentShader.rgb * 10.0;
  }
}

float getBorderFogDensity(float linearDistance, vec3 playerPos, bool sky){

  if(sky) return 0.0;

  // Never flatten a real terrain pixel to sky colour, even at a 2-chunk view.
  float span = max(far,96.0);
  #if defined DISTANT_HORIZONS || defined VOXY
      span = max(span,float(dhVoxyRenderDistance));
  #endif
  float edge = smoothstep(0.82,1.04,linearDistance / span);
  float borderFogDensity = HORIZON_FADE*edge*(1.0-clamp(caveDetection,0.0,1.0));
  borderFogDensity *= 1.0-smoothstep(0.0,0.34,playerPos.y);
  return borderFogDensity;
}

void main() {
  /* RENDERTARGETS:7,3,10 */

	////// --------------- SETUP STUFF --------------- //////
  vec2 texcoord = gl_FragCoord.xy*texelSize;
  float depth = texelFetch(depthtex0, ivec2(gl_FragCoord.xy),0).x;
  bool hand = depth < 0.56;
  float z = depth;

  float frDepth = linearize(z);

	#if defined DISTANT_HORIZONS || defined VOXY
    float DH_depth0 = 0.0;
    bool isDHrange = z >= 1.0;
    if(isDHrange) DH_depth0 = eclipseReadLod(dhVoxyDepthTex,ivec2(gl_FragCoord.xy));

    bool isSky = isDHrange && DH_depth0 >= 1.0;
#else
    bool isSky = z >= 1.0;
		float DH_depth0 = 1.0;
	#endif

  #if !defined DISTANT_HORIZONS && !defined VOXY
    float z2 = texelFetch(depthtex1, ivec2(gl_FragCoord.xy),0).x;
  #endif

	vec3 viewPos = toScreenSpace_DH(texcoord/RENDER_SCALE, z, DH_depth0);
	vec3 playerPos = mat3(gbufferModelViewInverse) * viewPos + gbufferModelViewInverse[3].xyz;

  float linearDistance = length(playerPos);
  float linearDistance_cylinder = length(playerPos.xz);
	vec3 playerPos_normalized = normalize(playerPos);

  #if !defined DISTANT_HORIZONS && !defined VOXY
    vec3 viewPos_alt = toScreenSpace(vec3(texcoord/RENDER_SCALE, z2));
    vec3 playerPos_alt = mat3(gbufferModelViewInverse) * viewPos_alt + gbufferModelViewInverse[3].xyz;
    float linearDistance_cylinder_alt = length(playerPos_alt.xz);
  #endif

	// float lightleakfix = clamp(pow(eyeBrightnessSmooth.y/240.,2.) ,0.0,1.0);
	// float lightleakfixfast = clamp(eyeBrightness.y/240.,0.0,1.0);

	////// --------------- UNPACK OPAQUE GBUFFERS --------------- //////
	// float opaqueMasks = decodeVec2(texture(colortex1,texcoord).a).y;
	// bool isOpaque_entity = abs(opaqueMasks-0.45) < 0.01;

	////// --------------- UNPACK TRANSLUCENT GBUFFERS --------------- //////
	vec4 data = texelFetch(colortex11,ivec2(texcoord/texelSize),0).rgba;
	vec4 unpack0 = vec4(decodeVec2(data.r),decodeVec2(data.g));
	vec2 unpack1 = decodeVec2(data.b);
	
	vec4 albedo = vec4(unpack0.ba,unpack1);
	vec2 tangentNormals = unpack0.xy*2.0-1.0;
  
	bool nameTagMask = abs(data.a - 0.1) < 0.01;
  float nametagbackground = nameTagMask ? 0.25 : 1.0;

  if(albedo.a < 0.01) tangentNormals = vec2(0.0);

	////// --------------- UNPACK MISC --------------- //////
	// 1.0 = water mask
	// 0.9 = entity mask
	// 0.8 = reflective entities
	// 0.7 = reflective blocks
  float translucentMasks = texelFetch(colortex7, ivec2(gl_FragCoord.xy),0).a;

	bool isWater = translucentMasks > 0.99;
	bool isReflectiveEntity = abs(translucentMasks - 0.2) < 0.01;
	bool isReflective = abs(translucentMasks - 0.1) < 0.01 || isWater || isReflectiveEntity;
	bool isEntity = abs(translucentMasks - 0.4) < 0.01 || isReflectiveEntity;

  ////// --------------- get volumetrics
  #if defined DISTANT_HORIZONS || defined VOXY
	  float DH_mixedLinearZ = texelFetch(colortex9,ivec2(gl_FragCoord.xy),0).z;
    vec4 temporallyFilteredVL = VLTemporalFiltering(playerPos, DH_mixedLinearZ, colortex9, hand, isSky);
#else
    vec4 temporallyFilteredVL = VLTemporalFiltering(playerPos, frDepth, depthtex0, hand, isSky);
  #endif

  gl_FragData[2] = temporallyFilteredVL;
  float bloomyFogMult = 1.0;

  ////// --------------- MAIN COLOR BUFFER
  ////// --------------- distort texcoords as a refraction effect
  vec2 refractedCoord = texcoord;
  #if FAKE_REFRACTION_AMOUNT > 0
    vec3 color;
    #if defined DISTANT_HORIZONS || defined VOXY

    bool isLOD = abs(data.a - 0.5) < 0.01;
    if(isDHrange || hand || isLOD) {
      color = texture(colortex3, texcoord).rgb;
    }
    else
    #endif
    {
      color = doRefractionEffect(refractedCoord, tangentNormals.xy, linearDistance, isReflectiveEntity, isWater && isEyeInWater == 1);
    }
#else
    vec3 color = texture(colortex3, texcoord).rgb;
  #endif

  ////// --------------- lightning effect

  bool isLightning = false;


  vec4 TranslucentShader = texelFetch(colortex2, ivec2(gl_FragCoord.xy), 0);
  bool translucentCheck = TranslucentShader.a > 0.0000011 && TranslucentShader.a < 1.0;
  vec4 VLBehindTranslucents = vec4(0.0,0.0,0.0,1.0);
  if (translucentCheck) {
      float blank;
      refractedCoord = clamp(refractedCoord,0.5*texelSize,RENDER_SCALE-0.5*texelSize);
      #if defined DISTANT_HORIZONS || defined VOXY
          DH_mixedLinearZ = texelFetch(colortex9,ivec2(gl_FragCoord.xy),0).a;
          VLBehindTranslucents = bilateralUpsample(refractedCoord/texelSize,colortex13,blank,DH_mixedLinearZ,colortex9,hand,3);
      #else
          float backDepth = linearize(texelFetch(depthtex1,ivec2(refractedCoord/texelSize),0).x);
          VLBehindTranslucents = bilateralUpsample(refractedCoord/texelSize,colortex13,blank,backDepth,depthtex1,hand,3);
      #endif
  } else if (!isWater && TranslucentShader.a < 0.9995) {
      // Only the cloud-free fog alpha contributes to bloom on opaque geometry.
      vec2 last = max(floor(RENDER_SCALE*VL_RENDER_SCALE/texelSize+0.499)-0.5,vec2(0.5));
      vec2 q = clamp((gl_FragCoord.xy-vlShift(frameCounter))*VL_RENDER_SCALE,vec2(0.5),last);
      VLBehindTranslucents.a = textureLod(colortex13,q*texelSize,0.0).a;
  }

  // ensure that bloomy fog mask in this VLBehindTranslucents.a does not darken outside of glass areas.
  if(translucentCheck) color.rgb = color.rgb * VLBehindTranslucents.a + VLBehindTranslucents.rgb;
  // to avoid bloomy fog applying to the surface of water, and the clouds, swap between high and low quality VL buffers.
  bloomyFogMult *= isWater ? temporallyFilteredVL.a * 0.75 + 0.25 : (TranslucentShader.a < 0.9995 ? VLBehindTranslucents.a * 0.75 + 0.25 : 1.0);

  // blend border fog. be sure to blend before and after forward rendered color blends.
  #if defined BorderFog && defined OVERWORLD_SHADER
    float borderFogDensity = getBorderFogDensity(linearDistance_cylinder, playerPos_normalized, isSky);
    vec4 borderFog;

    #if !defined SKY_GROUND
      borderFog.rgb = skyFromTex(playerPos_normalized, colortex4)/1200.0 * Sky_Brightness;
#else
      borderFog.rgb = skyGroundColEclipse / 1200.0 * Sky_Brightness;
    #endif
    // Neutral daylight haze rather than saturated blue at grazing angles.
    borderFog.rgb = mix(vec3(dot(borderFog.rgb,vec3(0.2126,0.7152,0.0722))),borderFog.rgb,0.45);
    borderFog.a = borderFogDensity;
    
    #if !defined DISTANT_HORIZONS && !defined VOXY
      if (translucentCheck && !isWater && z2 < 1.0) {
          float behind = getBorderFogDensity(linearDistance_cylinder_alt,normalize(playerPos_alt),false);
          color = mix(color,borderFog.rgb,max(behind-borderFogDensity,0.0)/max(1.0-borderFogDensity,0.001));
      }
    #endif
#else
    vec4 borderFog = vec4(0.0);
  #endif

  // apply block breaking effect.
  bool isBlockBreaking = data.a > 0.99;
  if(albedo.a > 0.01 && !isWater && !isEntity && isBlockBreaking && !hand) color = mix(color*6.0, color, luma(albedo.rgb)) * albedo.rgb;
  
  // apply multiplicative color blend for glass n stuff
  #ifdef Glass_Tint
    if(
      #ifndef BIOME_TINT_WATER
      !isWater &&
      #endif
      translucentCheck && !isBlockBreaking) color *= mix(normalize(albedo.rgb+1e-7), vec3(1.0), max(borderFog.a, min(max(0.1-albedo.a,0.0) * 10.0,1.0))) ;
  #endif

  // blend forward rendered programs onto the color.
  blendForwardRendering(color, TranslucentShader);

  #if defined BorderFog && defined OVERWORLD_SHADER
    color = mix(color, borderFog.rgb, borderFogDensity);
  #endif
  
  // tweaks to VL for nametag rendering
	#if defined IS_IRIS
    temporallyFilteredVL.a = min(temporallyFilteredVL.a + (1.0-nametagbackground),1.0);
    temporallyFilteredVL.rgb *= nametagbackground;
  #endif

  // blend all fog types. volumetric fog, volumetric clouds, distance based fogs for lava, powdered snow, blindness, and darkness.
  blendAllFogTypes(color, bloomyFogMult, temporallyFilteredVL, linearDistance, playerPos_normalized, cameraPosition, isSky, isLightning);

  ////// --------------- RAINBOW

  #if RAINBOW > 0  && defined OVERWORLD_SHADER
    #if RAINBOW > 1 
      float rainbowAmount = 1.0;
    #endif

    float cosAngle = dot(-WsunVec, playerPos_normalized);
    if (isEyeInWater == 0 && rainbowAmount > 0.0 && cosAngle < 0.7431448 && cosAngle > 0.7071068) {
      #if defined DISTANT_HORIZONS || defined VOXY
        float clippingDistance = dhVoxyFarPlane;
#else
        float clippingDistance = 4.0 * far;
      #endif
      if (RAINBOW_DISTANCE > 0.99999*clippingDistance) {
        if (linearDistance > 0.99999*clippingDistance) linearDistance = 1.1 * RAINBOW_DISTANCE; // allow rainbow distances greater than clipping distance
      }

      float angleFromSun = degrees(acos(cosAngle));
      float rainbowHue = 1.0 - smoothstep(41.4, 44.0, angleFromSun); // remove the red at the bottom
      vec3 rainbowColor = HsvToRgb(vec3(rainbowHue, 1.0, RAINBOW_BRIGHTNESS)) * smoothstep(42.0, 43.0, angleFromSun) * smoothstep(44.0, 43.0, angleFromSun);

      rainbowColor *= smoothstep(RAINBOW_DISTANCE*0.9, RAINBOW_DISTANCE*1.1, linearDistance) * smoothstep(0.025, 0.1, sunElevation);

      #if RAINBOW < 2
        rainbowColor *= rainbowAmount * (1.0 - rainStrength); 
      #endif

      #ifndef RAINBOW_ONLY_BELOW_CLOUDS
        rainbowColor *= smoothstep(CloudLayer0_height+CloudLayer0_tallness, CloudLayer0_height, playerPos_normalized.y*RAINBOW_DISTANCE+cameraPosition.y);
#else
        rainbowColor = mix(rainbowColor*temporallyFilteredVL.a, rainbowColor, smoothstep(CloudLayer0_height+CloudLayer0_tallness, CloudLayer0_height, playerPos_normalized.y*RAINBOW_DISTANCE+cameraPosition.y));
      #endif

      color += rainbowColor * (1.0 - caveDetection);
    } 
  #endif

  // (bloomy) rain effect
  #ifdef OVERWORLD_SHADER
    #if RAIN_MODE == 0 // brighten the color behind
      float rainDrops = texelFetch(colortex9,ivec2(texcoord/texelSize),0).r;
      if(hand) rainDrops *= (1.0-TranslucentShader.a);

      if(rainDrops > 0.01) {
        bloomyFogMult *= clamp(1.0 - pow(rainDrops*5.0,2),0.0,1.0);
        color.rgb += color.rgb * RAIN_BRIGHTNESS * rainDrops;
      }
#else
      vec4 rainDrops = texelFetch(colortex9,ivec2(texcoord/texelSize),0);
      rainDrops = vec4(decodeVec2(rainDrops.x), decodeVec2(rainDrops.y));
      if(hand) rainDrops.a *= (1.0-TranslucentShader.a);

      if(rainDrops.a > 0.01) {
        bloomyFogMult *= clamp(1.0 - pow(rainDrops.a*5.0,2),0.0,1.0);
        color.rgb += RAIN_BRIGHTNESS * rainDrops.rgb * rainDrops.a;
      }
    #endif
  #endif

////// --------------- FINALIZE
  #ifdef display_LUT
      float zoomLevel = 2.0;
      vec3 thingy = texelFetch(colortex4,ivec2(gl_FragCoord.xy/zoomLevel),0).rgb /1200.0;

      if(luma(thingy) > 0.0){
        color.rgb =  thingy;
        bloomyFogMult = 1.0;
      }

    #if defined OVERWORLD_SHADER
      if( hideGUI == 1) color.rgb = skyCloudsFromTex(playerPos_normalized, colortex4).rgb/1200.0;
#else
      if( hideGUI == 1) color.rgb = volumetricsFromTex(playerPos_normalized, colortex4, 0.0).rgb/1200.0;
    #endif

  #endif
  gl_FragData[0] = vec4(bloomyFogMult,0.0,0.0,1.0); // pass fog alpha so bloom can do bloomy fog
  gl_FragData[1].rgb = clamp(color.rgb, 0.0,68000.0);

  // gl_FragData[1].rgb =  vec3(tangentNormals.xy,0.0) * 0.1  ;
  // gl_FragData[1].rgb =  vec3(1.0) * ld(    (data.a > 0.0 ? data.a : texture(depthtex0, texcoord).x   )              )   ;
  // gl_FragData[1].rgb = gl_FragData[1].rgb * (1.0-TranslucentShader.a) + TranslucentShader.rgb*10.0;
  // gl_FragData[1].rgb = 1-(texcoord.x > 0.5 ? vec3(TranslucentShader.a) : vec3(data.a));

}
