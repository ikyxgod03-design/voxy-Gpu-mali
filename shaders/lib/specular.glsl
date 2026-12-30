float invLinZ (float lindepth){
	return -((2.0*near/lindepth)-far-near)/(far-near);
}

float DH_invLinZ (float lindepth){
	return -((2.0*dhVoxyNearPlane/lindepth)-dhVoxyFarPlane-dhVoxyNearPlane)/(dhVoxyFarPlane-dhVoxyNearPlane);
}

float linZ(float depth) {
	return (2.0 * near) / (far + near - depth * (far - near));
}

float linZ2(float depth, float near, float far) {
	return (2.0 * near) / (far + near - depth * (far - near));
}

#include "/lib/eclipse_reflection.glsl"

float invertLinearizeDepthFast(const in float z) {
	return (far * (z - near)) / (z * (far - near));
}


vec3 rayTraceSpeculars(vec3 dir, vec3 position, float dither, float quality, const bool hand, inout float reflectionLength, inout bool depthCheck){

	const float biasAmount = 0.0001;

	float _near = near; float _far = far;

	vec3 clipPosition = toClipSpace3_DH(position, false);
	float rayLength = ((position.z + dir.z * _far*sqrt(3.)) > -_near) ? (-_near -position.z) / dir.z : _far*sqrt(3.);

	vec3 direction = toClipSpace3_DH(position + dir*rayLength, false) - clipPosition;  //convert to clip space
	vec3 reflectedTC = vec3((direction.xy + clipPosition.xy) * RENDER_SCALE, 0.999999);

	#if FORWARD_SSR_QUALITY == 1
		return reflectedTC;
	#endif

	//get at which length the ray intersects with the edge of the screen
	vec3 maxLengths = (step(0.0, direction) - clipPosition) / direction;
	float mult = min(min(maxLengths.x, maxLengths.y), maxLengths.z);
	vec3 stepv = direction * mult / quality;

	clipPosition.xy *= RENDER_SCALE;
	stepv.xy *= RENDER_SCALE;

	vec3 spos = clipPosition + stepv*(dither*0.5+0.5);
	spos += vec3(0.5*texelSize,0.0); // small offsets to reduce artifacts from precision differences.
	
	#if defined DEFERRED_SPECULAR && defined TAA
		spos.xy += TAA_Offset*texelSize*0.5/RENDER_SCALE;
	#endif

	float minZ = spos.z - 0.00025 / linZ2(spos.z, _near, _far);
	float maxZ = spos.z;

	#if (defined VOXY && defined VOXY_REFLECTIONS) || (defined DISTANT_HORIZONS && defined DH_SCREENSPACE_REFLECTIONS)

		const float biasAmount2 = 0.00005;


		_near = dhVoxyNearPlane;
		_far = dhVoxyFarPlane;


		vec3 clipPosition2 = toClipSpace3_DH(position, true);
		float rayLength2 = ((position.z + dir.z * _far*sqrt(3.)) > -_near) ? (-_near -position.z) / dir.z : _far*sqrt(3.);

		vec3 direction2 = toClipSpace3_DH(position + dir*rayLength2, true) - clipPosition2;  //convert to clip space

		//get at which length the ray intersects with the edge of the screen
		vec3 maxLengths2 = (step(0.0, direction2) - clipPosition2) / direction2;
		float mult2 = min(min(maxLengths2.x, maxLengths2.y), maxLengths2.z);
		vec3 stepv2 = direction2 * mult2 / quality;

		clipPosition2.xy *= RENDER_SCALE;
		stepv2.xy *= RENDER_SCALE;

		vec3 spos2 = clipPosition2 + stepv2*(dither*0.5+0.5);
		spos2 += vec3(0.5*texelSize,0.0); // small offsets to reduce artifacts from precision differences.
		
		#if defined DEFERRED_SPECULAR && defined TAA
			spos2.xy += TAA_Offset*texelSize*0.5/RENDER_SCALE;
		#endif

		float minZ2 = spos2.z - 0.00025 / linZ2(spos2.z, _near, _far);
		float maxZ2 = spos2.z;
	#endif

	vec3 hitPos = vec3(1.1);
	
  	for (int i = 0; i <= int(quality); i++) {
		#if DEFERRED_SSR_QUALITY != 1
			#if (defined VOXY && defined VOXY_REFLECTIONS) || (defined DISTANT_HORIZONS && defined DH_SCREENSPACE_REFLECTIONS)
			if(!hand && (spos.x < 0 || spos.x > 1 || spos.y < 0 || spos.y > 1) && (spos2.x < 0 || spos2.x > 1 || spos2.y < 0 || spos2.y > 1)) return vec3(1.1);
#else
			if(!hand && (spos.x < 0 || spos.x > 1 || spos.y < 0 || spos.y > 1)) return vec3(1.1);
			#endif
		#endif

		#ifdef QUARTER_RES_SSR
			float sampleDepth = texelFetch(colortex4,clamp(ivec2(spos.xy/texelSize/4.0),ivec2(0),textureSize(colortex4,0)-1),0).a/65000.0;
			float sp = invLinZ(sqrt(sampleDepth));
#else
			#ifdef FULLRESDEPTH
				float sp = texelFetch(depthtex0, ivec2(spos.xy/texelSize),0).r;
#else
				float sp = texelFetch(depthtex1, ivec2(spos.xy/texelSize),0).r;
			#endif
		#endif
		
		#if (defined VOXY && defined VOXY_REFLECTIONS) || (defined DISTANT_HORIZONS && defined DH_SCREENSPACE_REFLECTIONS)
		if (sp > 0.9999999){

			#ifdef FULLRESDEPTH
				sp = eclipseReadLod(dhVoxyDepthTex,ivec2(spos2.xy/texelSize));
#else
				sp = eclipseReadLod(dhVoxyDepthTex1,ivec2(spos2.xy/texelSize));
			#endif

			if(sp < max(minZ2, maxZ2) && sp > min(minZ2, maxZ2)) {
				hitPos = vec3(spos2.xy/RENDER_SCALE, sp);
				depthCheck = true;
				break;
			}
		} else
		#endif
		{
			if(sp < max(minZ, maxZ) && sp > min(minZ, maxZ)) {
				hitPos = vec3(spos.xy/RENDER_SCALE, sp);
				break;
			}
		}

		minZ = maxZ - biasAmount / linZ2(spos.z, near, far);
		maxZ += stepv.z;

		spos += stepv;

		#if (defined VOXY && defined VOXY_REFLECTIONS) || (defined DISTANT_HORIZONS && defined DH_SCREENSPACE_REFLECTIONS)
		minZ2 = maxZ2 - biasAmount2 / linZ2(spos2.z, dhVoxyNearPlane, dhVoxyFarPlane);
		maxZ2 += stepv2.z;

		spos2 += stepv2;
		#endif

		reflectionLength += 1.0 / quality;
  	}

	#if DEFERRED_SSR_QUALITY == 1
		return reflectedTC;
	#endif

	if(hand) return reflectedTC;
	return hitPos;
}

vec3 toScreenSpace2(vec3 p, bool depthCheck) {
	#if (defined VOXY && defined VOXY_REFLECTIONS) || (defined DISTANT_HORIZONS && defined DH_SCREENSPACE_REFLECTIONS)
		mat4 matrix = gbufferProjectionInverse;
		if(depthCheck) matrix = dhVoxyProjectionInverse;
#else
		mat4 matrix = gbufferProjectionInverse;
	#endif
	vec4 iProjDiag = vec4(matrix[0].x, matrix[1].y, matrix[2].zw);
    vec3 p3 = p * 2. - 1.;
    vec4 fragposition = iProjDiag * p3.xyzz + matrix[3];
    return fragposition.xyz / fragposition.w;
}

uniform float skyLightLevelSmooth;

vec4 getEnvironmentReflections(vec3 reflectedVector, vec3 viewPos, float noise,
                               bool isHand, float roughness, inout float backgroundReflectMask) {
	vec4 reflection = vec4(0.0);
	float reflectionLength = 0.0;

	float quality = 1.0f;

	#ifdef FORWARD_SPECULAR
		quality = float(FORWARD_SSR_QUALITY);
	#endif

	#ifdef DEFERRED_SPECULAR
		quality = float(DEFERRED_SSR_QUALITY);
	#endif
	vec3 raytracePos = vec3(0.0);
	bool depthCheck = false;
	
	// if (raytracePos.z > 1.001 || distance(gl_FragCoord.xy*texelSize, raytracePos.xy) < 0.002) return reflection;

		raytracePos = rayTraceSpeculars(mat3(gbufferModelView) * reflectedVector, viewPos, noise, quality, isHand, reflectionLength, depthCheck);
		if (raytracePos.z > 1.00001) return reflection;
	
	// use higher LOD as the reflection goes on, to blur it. this helps denoise a little.

	reflectionLength = min(max(reflectionLength - 0.1, 0.0)/0.9, 1.0);

	float LOD = mix(0.0, 6.0*(1.0-exp(-15.0*sqrt(roughness))), 1.0-pow(1.0-reflectionLength,5.0));

	#if (defined VOXY && defined VOXY_REFLECTIONS) || (defined DISTANT_HORIZONS && defined DH_SCREENSPACE_REFLECTIONS)
		mat4 projMatrix = gbufferPreviousProjection;
		if(depthCheck) projMatrix = dhVoxyProjectionPrev;
#else
		mat4 projMatrix = gbufferPreviousProjection;
	#endif

	vec3 previousPosition = mat3(gbufferModelViewInverse) * toScreenSpace2(raytracePos, depthCheck) + gbufferModelViewInverse[3].xyz + (cameraPosition - previousCameraPosition);
	previousPosition = mat3(gbufferPreviousModelView) * previousPosition + gbufferPreviousModelView[3].xyz;
	previousPosition.xy = projMAD(projMatrix, previousPosition).xy / -previousPosition.z * 0.5 + 0.5;
	
	if (previousPosition.x > 0.0 && previousPosition.y > 0.0 && previousPosition.x < 1.0 && previousPosition.y < 1.0) {
		if(raytracePos.z > 0.9999999) backgroundReflectMask = 1.0;

		#if defined OVERWORLD_SHADER
			reflection.a = raytracePos.z > 0.9999999 ? (isHand || isEyeInWater == 1 ? 1.0 : 0.0) : 1.0;
#else
			reflection.a = 1.0;
		#endif
		
		#ifdef FORWARD_SPECULAR
			// vec2 clampedRes = max(vec2(viewWidth,viewHeight),vec2(1920.0,1080.));
			// vec2 resScale = vec2(1920.,1080.)/clampedRes;
			// vec2 bloomTileUV = (((previousPosition.xy/texelSize)*2.0 + 0.5)*texelSize/2.0) / clampedRes*vec2(1920.,1080.);
			// reflection.rgb = texture(colortex6, bloomTileUV / 4.0).rgb;
			reflection.rgb = textureLod(colortex5,previousPosition.xy,0.0).rgb;
#else
			reflection.rgb = textureLod(colortex5, previousPosition.xy, LOD).rgb;
		#endif
	}

	return reflection;
}

// Screen-space reflections for water, glass and rain. No dry terrain trace.
vec3 surfaceReflection(vec3 viewPos, vec3 ray, vec3 lightVec, float noise,
                       vec3 normal, float gloss, float base,
                       vec3 diffuse, vec3 lightColor, float lightmap, bool isHand
                       #ifdef FORWARD_SPECULAR
                       , bool isWater, out float reflectanceForAlpha
                       #endif
) {
    float sky = eclipseReflectionLight(lightmap);
    float eye = clamp(abs(dot(ray, normal)), 0.0, 1.0);
    float roughness = (1.0-gloss)*(1.0-gloss);
    float strength = mix(base, 1.0, shlickFresnelRoughness(-eye,roughness));
    #ifdef FORWARD_SPECULAR
        reflectanceForAlpha = strength;
        #ifdef SNELLS_WINDOW
            if (isEyeInWater == 1 && isWater) reflectanceForAlpha = eclipseSnellAlpha(eye, base);
        #endif
    #endif
    vec3 reflected = reflect(ray, normal);
    vec3 background = diffuse;
    #if defined DEFERRED_BACKGROUND_REFLECTION || defined FORWARD_BACKGROUND_REFLECTION
        #ifdef OVERWORLD_SHADER
            background = eclipseReflectedSky(colortex4,reflected,isEyeInWater);
        #else
            background = volumetricsFromTex(reflected,colortex4,roughness).rgb/1200.0;
        #endif
    #endif
    vec4 hit = vec4(0.0);
    #if DEFERRED_SSR_QUALITY > 0 || FORWARD_SSR_QUALITY > 0
        hit = getEnvironmentReflections(reflected,viewPos,noise,isHand,roughness,sky);
    #endif
    vec3 reflectedColor = mix(mix(diffuse,background,sky),hit.rgb,hit.a);
    float wet = smoothstep(0.30,0.70,gloss);
    vec3 color = mix(diffuse,reflectedColor,strength*wet);
    #if defined OVERWORLD_SHADER && SUN_SPECULAR_MULT > 0
        float shine = pow(max(0.0,min(1.0,dot(reflected,lightVec))),420.0);
        color += lightColor * (float(SUN_SPECULAR_MULT)*shine*sky*wet*(1.0-hit.a));
    #endif
    return color;
}
