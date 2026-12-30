uniform float noPuddleAreas;

float densityAtPosFog(in vec3 pos){
	pos /= 18.;
	pos.xz *= 0.5;
	vec3 p = floor(pos);
	vec3 f = fract(pos);
	f = (f*f) * (3.-2.*f);
	vec2 uv =  p.xz + f.xz + p.y * vec2(0.0,193.0);
	vec2 coord =  uv / 512.0;
	vec2 xy = textureLod(noisetex, coord, 0.0).yx;
	return mix(xy.r,xy.g, f.y);
}


float cloudVol(in vec3 pos, vec2 density, float rayDistance, float dayLayer){
	
	float fogYstart = FOG_START_HEIGHT + 3.0;
	vec3 samplePos = pos*vec3(1.0,1./24.,1.0);
	vec3 samplePos2 = pos*vec3(1.0,1./48.,1.0);
	
	// A broad daylight layer persists above sea level. No mist on the hand or near grass.
    float aboveWater = max(pos.y - fogYstart,0.0);
    float uniformFog = dayLayer * (1.0-smoothstep(125.0,260.0,pos.y))
                     * (0.38 + 0.62*exp2(-0.024*aboveWater))
                     * smoothstep(1.25,9.0,rayDistance);

	float low_gradientFog = exp2(-0.15 * max(pos.y - fogYstart,0.0));
	float medium_gradientFog = exp2(-0.06 * max(pos.y - fogYstart,0.0));
	float high_gradientFog = exp2(-0.001 * max(pos.y - fogYstart,0.0));
	
	float fog_shape = 0.0;
	float fog_erosion = 0.0;
	if(density.y > 0.0001 && sandStorm < 1.0 && snowStorm < 1.0 && pos.y < fogYstart + 170.0){
		fog_shape = 1.0 - densityAtPosFog(samplePos * 24.0);
		if (fog_shape > 0.6) fog_erosion = 1.0 - densityAtPosFog(samplePos2 * 200.0 - vec3(min(max(fog_shape - 0.6 ,0.0) * 2.0 ,1.0)*200.0));
	}
	
	float cloudyFog = max(min(max(fog_shape - 0.6 ,0.0) * 2.0 ,1.0) - fog_erosion * 0.4	, 0.0)	*	exp(-0.05 * max(pos.y - (fogYstart+20),0.0));
	// Keep suspended moisture on high plateaus. Fall off above the weather layer.
    float rainLayer = (0.26 * high_gradientFog + 0.74 * medium_gradientFog)
                    * (1.0 - smoothstep(220.0, 420.0, pos.y))
                    * (1.0 - 0.82*smoothstep(40.0, 135.0, rayDistance));
    float rainyFog = rainLayer * rainStrength * noPuddleAreas * (1.0 + 0.55*thunderStrength) * RainFog_amount;

	#ifdef PER_BIOME_ENVIRONMENT
		rainyFog += high_gradientFog * isPaleGarden * PALE_GARDEN_UNIFORM_DENSITY;
	#endif
	
	if(sandStorm > 0.0 || snowStorm > 0.0){
		float IntenseFogs = pow(1.0 - densityAtPosFog( (samplePos2  - vec3(frameTimeCounter,0,frameTimeCounter)*15.0) * 100.0),2.0) * mix(1.0, medium_gradientFog, snowStorm);
		cloudyFog = mix(cloudyFog, IntenseFogs, sandStorm+snowStorm);

		low_gradientFog = mix(low_gradientFog, 1.0, sandStorm+snowStorm);
	}

	low_gradientFog *= density.x;
    cloudyFog *= density.y;

	return uniformFog + low_gradientFog + cloudyFog + rainyFog;
}

float phaseRayleigh(float cosTheta) {
	const float oneOverPi 	= 1.0 / acos(-1.0);
	const vec2 mul_add = vec2(0.1, 0.28) * oneOverPi;
	return cosTheta * mul_add.x + mul_add.y; // optimized version from [Elek09], divided by 4 pi for energy conservation
}
float fogPhase(float lightPoint){
	float linear = clamp(-lightPoint*0.5+0.5,0.001,1.0);
	

	float exponential = exp2(pow(linear,0.3) * -15.0 ) * 1.5;
	exponential += sqrt(exp2(sqrt(linear) * -12.5));

	// float exponential = 1.0 / (linear * 10.0 + 0.05);

	return exponential;
}

uniform ivec2 eyeBrightness;

// Use the same light-space projection and border fade for fog and terrain.
// Beyond the shadow map we know the average sky visibility, not the blockers.
vec3 eclipseFogVisibility(vec3 clip, float travel, float horizon) {
    float fade = eclipseShadowFade(travel);
    if (fade <= 0.0) return vec3(horizon);
    #ifdef DISTORT_SHADOWMAP
        clip.xy *= calcDistort(clip.xy);
    #endif
    vec3 uvz = clip*vec3(0.5,0.5,0.5/6.0)+0.5;
    fade *= eclipseShadowCoverage(uvz);
    if (fade <= 0.0) return vec3(horizon);
    vec3 lit = vec3(texture(shadowtex0HW,uvz));
    #ifdef TRANSLUCENT_COLORED_SHADOWS
        if(lit.x < 1.0 && texture(shadowtex1HW,uvz) > 0.5) {
            vec4 tint = textureLod(shadowcolor0,uvz.xy,0.0);
            if(tint.a < 0.9) lit = mix(normalize(tint.rgb+0.0001),vec3(1.0),lit.x);
        }
    #endif
    return mix(vec3(horizon),lit,fade);
}

vec4 GetVolumetricFog(
    in vec3 viewPosition, in vec3 sunVector, in vec2 dither,
    in vec3 LightColor, in vec3 AmbientColor, in vec3 AveragedAmbientColor,
    in float cloudPlaneDistance
){
    const vec4 clearAir = vec4(0.0,0.0,0.0,1.0);
    #ifndef TOGGLE_VL_FOG
        return clearAir;
    #else
    if (caveDetection >= 0.999) return clearAir;
    vec3 ray = mat3(gbufferModelViewInverse)*viewPosition;
    float rayLength = length(ray);
    float limit = far;
    #if defined DISTANT_HORIZONS || defined VOXY
        // A distant terrain draw range is not a physical weather distance.
        // Roll the tail into a bounded path so the first LOD ring stays continuous.
        limit = max(limit,float(dhVoxyRenderDistance));
    #endif
    float reach = min(rayLength,min(limit,cloudPlaneDistance));
    if (reach < 0.001) return clearAir;
    vec3 rayDir = ray/rayLength;
    // Retain a finite visible contrast at the horizon; keep the near field unchanged.
    float excess = max(reach-96.0,0.0);
    reach = min(reach,96.0) + excess/(1.0+excess/92.0);
    ray = rayDir*reach;
    vec3 origin = gbufferModelViewInverse[3].xyz;
    #ifdef CUSTOM_MOON_ROTATION
        mat4 lightMatrix = customShadowMatrixEclipse;
    #else
        mat4 lightMatrix = shadowModelView;
    #endif
    vec3 start = diagonal3(shadowProjection)*(mat3(lightMatrix)*origin+lightMatrix[3].xyz)+shadowProjection[3].xyz;
    vec3 delta = diagonal3(shadowProjection)*(mat3(lightMatrix)*ray);

    float sunDot = clamp(dot(sunVector,rayDir),-1.0,1.0);
    float clearSky = 1.0-clamp(caveDetection,0.0,1.0);
    float eyeSky = clamp(float(eyeBrightnessSmooth.y)/240.0,0.0,1.0);
    float outdoors = smoothstep(0.015,0.54,eyeSky);
    float daylight = smoothstep(0.0,0.080,sunElevation);
    float localRain = clamp(rainStrength*noPuddleAreas,0.0,1.0);
    float horizon = mix(0.18,0.88,outdoors);
    float towardSky = smoothstep(0.08,0.72,rayDir.y);
    float dayLayer = 0.024*DAY_MIST*TOD_Fog_mult*daylight*outdoors
                   * (1.0-0.85*localRain)*(1.0-0.86*towardSky);
    float skyLevel = eyeSky*eyeSky*eyeSky;
    float absorption = mix(skyLevel,outdoors,0.65*daylight);
    float rawPhase = fogPhase(sunDot)*5.0;
    // Compress the near-sun peak without flattening the direction of the light.
    float phase = rawPhase/(1.0+0.9*rawPhase);
    float skyPhase = 0.5+2.0*pow(1.0-pow(1.0-clamp(rayDir.y*0.5+0.5,0.0,1.0),2.0),5.0);
    #if defined EXCLUDE_WRITE_TO_LUT && defined USE_CUSTOM_FOG_LIGHTING_COLORS
        LightColor = dot(LightColor,vec3(0.21,0.72,0.07))*vec3(DIRECTLIGHT_FOG_R,DIRECTLIGHT_FOG_G,DIRECTLIGHT_FOG_B);
        AmbientColor = dot(AmbientColor,vec3(0.21,0.72,0.07))*vec3(INDIRECTLIGHT_FOG_R,INDIRECTLIGHT_FOG_G,INDIRECTLIGHT_FOG_B);
    #endif
    #ifdef AMBIENT_LIGHT_ONLY
        LightColor = vec3(0.0);
    #endif

    // Keep the shafts local to the shadow map. A uniform boost along the
    // entire ray would brighten the horizon even behind an occluder.
    float beamPower = 0.0;
    #if defined GODRAYS && !defined AMBIENT_LIGHT_ONLY
        float forward = smoothstep(-0.20,0.98,sunDot);
        float lowSun = 1.0-smoothstep(0.12,0.65,sunElevation);
        beamPower = daylight*outdoors*GODRAY_STRENGTH*mix(1.0,RAIN_GODRAYS,localRain)
                  * (0.11+0.41*forward*forward)*(1.0+0.28*lowSun);
        #ifdef VL_CLOUDS_DEFERRED
            beamPower *= 0.50;
        #endif
    #endif
    vec3 direct = LightColor * (phase*mix(1.0,VL_BRIGHTNESS,daylight));
    vec3 indirect = AmbientColor*skyPhase;
    vec3 biomeDirect = direct;
    vec3 biomeIndirect = indirect;
    float inBiome = 0.0;
    #ifdef PER_BIOME_ENVIRONMENT
        inBiome = BiomeVLFogColors(biomeDirect,biomeIndirect);
    #endif
    dayLayer *= 1.0-0.85*inBiome;

    // FogDensities is affine in biome coverage. Evaluate the schedule outside the march.
    vec2 regular = vec2(1.0);
    FogDensities(regular.x,regular.y,0.0,SC_fog.x,SC_fog.y);
    vec2 local = regular;
    #ifdef PER_BIOME_ENVIRONMENT
        if (inBiome > 0.001) {
            local = vec2(1.0);
            FogDensities(local.x,local.y,inBiome,SC_fog.x,SC_fog.y);
        }
    #endif

    int count = VL_SAMPLES;
    #ifdef VL_CLOUDS_DEFERRED
        count = min(count,3);
    #endif
    #if defined GODRAYS && !defined VL_CLOUDS_DEFERRED
        if (localRain > 0.05) count = max(count,6);
    #endif
    float ratio = exp2(log2(11.0)/float(count));
    float width = (ratio-1.0)*0.1;
    float edge = 0.0;
    float trans = 1.0;
    vec3 color = vec3(0.0);
    float airPath = 0.0;
    vec3 sunPath = vec3(0.0);
    float fogPath = 0.0;
    vec3 sunFogPath = vec3(0.0);
    float stepScale = reach*0.125;
    float horizontal = length(ray.xz);
    float jitter = dither.x;
    // Integrate only the portion of each interval covered by reliable shadows.
    float beamEnd = min(1.0,0.90*shadowDistance/reach);
    vec3 shaftLight = LightColor*(beamPower*clearSky*VL_BRIGHTNESS);
    float splitOffset = fract(dither.y+0.31);
    for (int i=0; i<count; ++i) {
        float mid = edge+0.5*width;
        float sampleAt = edge + width*(0.15+0.70*jitter);
        float distanceAlong = sampleAt*reach;
        float segment = width*stepScale;
        vec3 rel = origin+sampleAt*ray;
        float nearby = clamp(2.0-sampleAt*horizontal/128.0,0.0,1.0);
        float biome = nearby*inBiome;
        float rho = max(0.0,cloudVol(rel+cameraPosition,mix(regular,local,nearby),distanceAlong,dayLayer))*clearSky;
        vec3 sh;
        #if defined GODRAYS && !defined VL_CLOUDS_DEFERRED
            // Split only the long, sunlit intervals. Both lookups share one density sample.
            if (beamPower > 0.001 && count <= 6 && segment > 0.50 && edge*reach < shadowDistance) {
                float u = edge+width*(0.10+0.30*jitter);
                float v = mid+width*(0.10+0.30*splitOffset);
                sh = 0.5*(eclipseFogVisibility(start+u*delta,u*reach,horizon)
                        + eclipseFogVisibility(start+v*delta,v*reach,horizon));
            } else
        #endif
        {
            sh = eclipseFogVisibility(start+sampleAt*delta,distanceAlong,horizon);
        }
        float attenuation = exp(-rho*segment);
        float scattered = trans*(1.0-attenuation);
        vec3 lighting = mix(indirect,biomeIndirect,biome) + mix(direct,biomeDirect,biome)*sh;
        lighting += 0.0025*Iris_Lightningflash_VLfog(rel);
        color += lighting*scattered;
        #if defined GODRAYS && !defined AMBIENT_LIGHT_ONLY
            float covered = clamp((beamEnd-edge)/width,0.0,1.0);
            float beam = (scattered*(1.0-0.55*localRain)+trans*segment*0.012)*covered;
            color += shaftLight*sh*beam;
        #endif
        float path = trans*segment*(0.5+0.5*attenuation)*(1.0-smoothstep(450.0,510.0,rel.y));
        airPath += path;
        sunPath += sh*path;
        fogPath += rho*path;
        sunFogPath += sh*(rho*path);
        trans *= mix(1.0,attenuation,absorption);
        if (trans < 0.01) break;
        edge += width;
        width *= ratio;
        jitter = fract(jitter+0.618033989);
        splitOffset = fract(splitOffset+0.381966011);
    }
    // Smooth air changes slowly with altitude. Integrate the shadowed optical path
    // first, then apply spectral extinction once per ray instead of once per step.
    float h = max(cameraPosition.y+origin.y+ray.y*0.5-SEA_LEVEL,0.0);
    vec2 air = 192.0*Haze_amount*exp2(-h*vec2(6.0/8000.0,7.0/1200.0));
    vec3 rayleigh = vec3(sky_coefficientRayleighR*1e-6,sky_coefficientRayleighG*1e-5,sky_coefficientRayleighB*1e-5)*air.x;
    vec3 mie = vec3(fog_coefficientMieR,fog_coefficientMieG,fog_coefficientMieB)*1e-6;
    vec3 tau = rayleigh*airPath+mie*(air.y*airPath+300.0*fogPath);
    vec3 sunTau = rayleigh*sunPath*phaseRayleigh(sunDot)+mie*(air.y*sunPath+300.0*sunFogPath)*rawPhase;
    vec3 litAir = LightColor*(rawPhase*mix(1.0,VL_BRIGHTNESS,daylight))*sunTau + AveragedAmbientColor*tau*(0.99*skyLevel+0.01);
    color += litAir*clearSky*((1.0-exp(-tau))/max(tau,vec3(1e-6)));
    return vec4(max(color,vec3(0.0)),clamp(trans,0.0,1.0));
    #endif
}
