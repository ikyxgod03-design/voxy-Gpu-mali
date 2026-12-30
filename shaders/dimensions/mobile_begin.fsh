#include "/lib/settings.glsl"
// 21 pixels of persistent scene state, updated once per frame by begin.
uniform sampler2D colortex15;
vec4 eclipseState(int key) { return texelFetch(colortex15,ivec2(key,0),0); }
#include "/lib/scene_controller.glsl"

uniform int worldDay;
uniform bool worldTimeChangeCheck;
uniform float frameTime;
uniform int frameCounter;
uniform sampler2D colortex1;
uniform sampler2D colortex4;
uniform float rainStrength;
uniform float thunderStrength;
uniform vec2 texelSize;
uniform float moonElevation;
uniform float sunElevation;
uniform float noPuddleAreas;
uniform float eyeAltitude;

uniform mat4 gbufferModelViewInverse;
uniform vec3 moonPosition;
uniform vec3 sunPosition;

uniform vec3 cameraPosition;

float hash11(float p)
{
    p = fract(p * .1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

float luma(vec3 color) {
	return dot(color,vec3(0.21, 0.72, 0.07));
}
vec3 rodSample(vec2 Xi)
{
	float r = sqrt(1.0 - Xi.x*Xi.y);
    float phi = 2.0 * 3.14159265359 * Xi.y;

    return normalize(vec3(cos(phi) * r, sin(phi) * r, Xi.x)).xzy;
}
//Low discrepancy 2D sequence, integration error is as low as sobol but easier to compute : http://extremelearning.com.au/unreasonable-effectiveness-of-quasirandom-sequences/
vec2 R2_samples(int n){
	vec2 alpha = vec2(0.75487765, 0.56984026);
	return fract(alpha * float(n));
}

#define interpolateValue(old_value, new_value, mixhistory) clamp(mix(old_value, new_value, clamp(mixhistory,0.0,1.0)),0.0,65000.)

vec2 decodeVec2(float a){
    const vec2 constant1 = 65535. / vec2( 256., 65536.);
    const float constant2 = 256. / 255.;
    return fract( a * constant1 ) * constant2 ;
}
vec3 toLinear(vec3 sRGB){
	return sRGB * (sRGB * (sRGB * 0.305306011 + 0.682171111) + 0.012522878);
}

#include "/lib/util.glsl"

#ifdef CUSTOM_MOON_ROTATION
    uniform mat4 shadowModelView;
    uniform int worldTime;
    uniform float worldTimeSmooth;
    // uniform float frameTimeCounter;
    uniform vec4 lightningBoltPosition;

    vec3 moonDirection(float worldTime, float latitude, float pathRotation) {
        float phi = radians(-latitude);
        float del = radians(pathRotation);
        
        float t = worldTime / 24000.0;

        t *= 1.0 + 1.0 / float(MONTH_LENGTH);

        float H = t * 2.0 * PI - PI; // hour angle
        
        float sin_h = sin(phi)*sin(del) + cos(phi)*cos(del)*cos(H);
        float h     = asin(sin_h); // height
        float cos_h = cos(h);
        
        float cosA = (sin(del) - sin(phi)*sin_h) / (cos(phi)*cos_h);

        cosA = clamp(cosA, -1.0, 1.0); // otherwise it bugs out...

        float A = acos(clamp(cosA,-1.0,1.0));  // Azimuth
        if (sin(H) > 0.0) A = 2.0 * PI - A; // mirror onto other hemisphere

        return vec3(cos_h * sin(A), sin_h, cos_h * cos(A));
    }
#endif

#if (defined CUSTOM_MOON_ROTATION && defined OVERWORLD_SHADER) || (defined END_ISLAND_LIGHT && defined END_SHADER)
    #if defined END_ISLAND_LIGHT && defined END_SHADER
        const float NEAR = 15.0;
        const float FAR = 256.0;

        mat4 createPerspectiveMatrix() {
            float yScale = 1.0 / tan(radians(END_LIGHT_FOV) * 0.5);

            return mat4(
                    yScale, 0.0, 0.0, 0.0,
                    0.0, yScale, 0.0, 0.0,
                    0.0, 0.0, (FAR + NEAR) / (NEAR - FAR), -1.0,
                    0.0, 0.0, 2.0 * FAR * NEAR / (NEAR - FAR), 1.0
                );

        }
    #endif

    // these matrices are from old experiments with custom light directions from Xonk
    // thanks to Null for providing these to him

    mat4 BuildTranslationMatrix(vec3 delta) {
        return mat4(
            vec4(1.0, 0.0, 0.0, 0.0),
            vec4(0.0, 1.0, 0.0, 0.0),
            vec4(0.0, 0.0, 1.0, 0.0),
            vec4(delta,         1.0));
    }

    mat4 BuildShadowViewMatrix(vec3 localLightDir) {
        #if !defined CAELUM_SUPPORT && (!defined SMOOTH_SUN_ROTATION || (1 && defined SMOOTH_SUN_ROTATION))
            #ifdef OVERWORLD_SHADER
                #if LIGHTNING_SHADOWS > 1
                    if (sunElevation > 0.0 && lightningBoltPosition.w == 0.0) return shadowModelView;
#else
                    if (sunElevation > 0.0) return shadowModelView;
                #endif
            #endif
        #endif

        vec3 worldUp = vec3(0.0, 1.0, 0.0);
        if (abs(localLightDir.y)>0.99999) worldUp = normalize(vec3(1.0, 0.0, 0.0));

        vec3 zaxis = localLightDir;

        vec3 xaxis = normalize(cross(worldUp, zaxis));
        vec3 yaxis = normalize(cross(zaxis, xaxis));

        mat4 shadowModelViewEx = mat4(1.0);
        shadowModelViewEx[0].xyz = vec3(xaxis.x, yaxis.x, zaxis.x);
        shadowModelViewEx[1].xyz = vec3(xaxis.y, yaxis.y, zaxis.y);
        shadowModelViewEx[2].xyz = vec3(xaxis.z, yaxis.z, zaxis.z);

        #ifdef OVERWORLD_SHADER
            vec3 intervalOffset = -100.0 * localLightDir;
#else
            vec3 intervalOffset = (-vec3(END_LIGHT_POS) + cameraPosition);
        #endif
        mat4 translation = BuildTranslationMatrix(intervalOffset);
        
        return shadowModelViewEx * translation;
    }
#endif

#include "/lib/sky_gradient.glsl"
#include "/lib/ROBOBO_sky.glsl"

uniform sampler2D colortex6;
#include "/lib/res_params.glsl"

/* RENDERTARGETS:15 */
void main() {
    int key = int(gl_FragCoord.x);
    vec4 result = vec4(0.0);
    mat4 customShadowMatrixEclipse = frameCounter < 2 ? mat4(0.0) : mat4(eclipseState(0),eclipseState(1),eclipseState(2),eclipseState(3));
    vec3 customMoonVecEclipse = frameCounter < 2 ? vec3(0.0) : eclipseState(4).xyz;
    vec3 customMoonVec2Eclipse = frameCounter < 2 ? vec3(0.0) : eclipseState(5).xyz;
    vec2 SC_smallCumulus = frameCounter < 2 ? vec2(0.0) : eclipseState(6).xy;
    vec2 SC_largeCumulus = frameCounter < 2 ? vec2(0.0) : eclipseState(6).zw;
    vec2 SC_altostratus = frameCounter < 2 ? vec2(0.0) : eclipseState(7).xy;
    vec2 SC_cirrus = frameCounter < 2 ? vec2(0.0) : eclipseState(7).zw;
    vec2 SC_fog = frameCounter < 2 ? vec2(0.0) : eclipseState(8).xy;
    vec3 sunColorEclipse = frameCounter < 2 ? vec3(0.0) : eclipseState(9).rgb;
    vec3 moonColorEclipse = frameCounter < 2 ? vec3(0.0) : eclipseState(10).rgb;
    vec3 lightSourceColorEclipse = frameCounter < 2 ? vec3(0.0) : eclipseState(11).rgb;
    vec3 averageSkyColEclipse = frameCounter < 2 ? vec3(0.0) : eclipseState(12).rgb;
    vec3 averageSkyCol_CloudsEclipse = frameCounter < 2 ? vec3(0.0) : eclipseState(13).rgb;
    vec3 skyGroundColEclipse = frameCounter < 2 ? vec3(0.0) : eclipseState(14).rgb;
    float exposureEclipse = frameCounter < 2 ? float(0.0) : eclipseState(15).x;
    vec2 rodExposureDepthEclipse = frameCounter < 2 ? vec2(0.0) : eclipseState(15).yz;
    float avgBrightnessEclipse = frameCounter < 2 ? float(0.0) : eclipseState(15).w;
    float avgL2Eclipse = frameCounter < 2 ? float(0.0) : eclipseState(16).x;
    vec3 albedoSmoothEclipse = frameCounter < 2 ? vec3(0.0) : eclipseState(16).yzw;
    mat4 customShadowPerspectiveEclipse = frameCounter < 2 ? mat4(0.0) : mat4(eclipseState(17),eclipseState(18),eclipseState(19),eclipseState(20));

        vec3 WsunVec = normalize(mat3(gbufferModelViewInverse) * sunPosition);

    #if defined CUSTOM_MOON_ROTATION && defined OVERWORLD_SHADER

        #ifdef CAELUM_SUPPORT
            customMoonVecEclipse = -normalize(mat3(gbufferModelViewInverse) * moonPosition); //idk why it's negative
#else
            // ensure the world time gets reset at a multiple of the month length
            #ifdef SMOOTH_MOON_ROTATION
                float time = worldTimeSmooth;
#else
                float time = worldTime;
            #endif

            float absWorldTime = time  + mod(worldDay, 100 - mod(100, MONTH_LENGTH))*24000.0 - 48000.0; // offset by two days to align to vanilla moon phases by default

            float yearLengthTicks = float(MONTH_LENGTH) * 12.0 * 24000.0;
            float timeInYear = mod(absWorldTime, yearLengthTicks)/(yearLengthTicks);

            float moon_offset = 2.0 * EARTH_ROTATION_TILT * smoothstep(0.0, 0.5, timeInYear) * smoothstep(1.0, 0.5, timeInYear) - EARTH_ROTATION_TILT;

            customMoonVecEclipse = normalize(moonDirection(absWorldTime - MOON_TIME_OFFSET, MOON_LATITUDE, moon_offset));
        #endif

        #if LIGHTNING_SHADOWS > 0
            customMoonVec2Eclipse = customMoonVecEclipse;

            if (lightningBoltPosition.w > 0.0) {
                vec4 lightningBoltPosition= lightningBoltPosition;
                lightningBoltPosition.y = max(lightningBoltPosition.y, cameraPosition.y);
                customMoonVecEclipse = normalize(lightningBoltPosition.xyz);
            }
        #endif

        #if defined CAELUM_SUPPORT || (defined SMOOTH_SUN_ROTATION && (0))
            #if LIGHTNING_SHADOWS > 1
            if (sunElevation > 0.0 && lightningBoltPosition.w == 0.0) 
#else
            if (sunElevation > 0.0)
            #endif
            {
                customShadowMatrixEclipse = BuildShadowViewMatrix(WsunVec); //replace only the matrix
            } else {
                customShadowMatrixEclipse = BuildShadowViewMatrix(customMoonVecEclipse);
            }
#else
            customShadowMatrixEclipse = BuildShadowViewMatrix(customMoonVecEclipse);
        #endif
    #endif

    #if defined END_ISLAND_LIGHT && defined END_SHADER
        customShadowMatrixEclipse = BuildShadowViewMatrix(normalize(END_LIGHT_POS));
        customShadowPerspectiveEclipse = createPerspectiveMatrix();
    #endif

    
    #ifdef OVERWORLD_SHADER
        ////////////////////////////////
        /// --- SCENE CONTROLLER --- ///
        ////////////////////////////////
        float mixhistory = 0.06;
        if(worldTimeChangeCheck || frameCounter < 3) mixhistory = 1.0;

        vec2 smallCumulus = vec2(CloudLayer0_coverage, CloudLayer0_density);
        vec2 largeCumulus = vec2(CloudLayer1_coverage, CloudLayer1_density);
        vec2 altostratus = vec2(CloudLayer2_coverage, CloudLayer2_density);
        vec2 cirrus = vec2(CloudLayer3_coverage, CloudLayer3_density);
        vec2 fog = vec2(1.0);

        #ifdef Daily_Weather
            #ifdef CHOOSE_RANDOM_WEATHER_PROFILE
                int dayCounter = int(clamp(hash11(float(mod(worldDay, 1000))) * 10.0, 0,10));
#else
                int dayCounter = int(mod(worldDay, 10));
            #endif
            
            //----------- cloud coverage
            vec4 weatherProfile_cloudCoverage[10] = vec4[](
                vec4(DAY0_l0_coverage, DAY0_l1_coverage, DAY0_l2_coverage, DAY0_l3_coverage),
                vec4(DAY1_l0_coverage, DAY1_l1_coverage, DAY1_l2_coverage, DAY1_l3_coverage),
                vec4(DAY2_l0_coverage, DAY2_l1_coverage, DAY2_l2_coverage, DAY2_l3_coverage),
                vec4(DAY3_l0_coverage, DAY3_l1_coverage, DAY3_l2_coverage, DAY3_l3_coverage),
                vec4(DAY4_l0_coverage, DAY4_l1_coverage, DAY4_l2_coverage, DAY4_l3_coverage),
                vec4(DAY5_l0_coverage, DAY5_l1_coverage, DAY5_l2_coverage, DAY5_l3_coverage),
                vec4(DAY6_l0_coverage, DAY6_l1_coverage, DAY6_l2_coverage, DAY6_l3_coverage),
                vec4(DAY7_l0_coverage, DAY7_l1_coverage, DAY7_l2_coverage, DAY7_l3_coverage),
                vec4(DAY8_l0_coverage, DAY8_l1_coverage, DAY8_l2_coverage, DAY8_l3_coverage),
                vec4(DAY9_l0_coverage, DAY9_l1_coverage, DAY9_l2_coverage, DAY9_l3_coverage)
            );

            //----------- cloud density
            vec4 weatherProfile_cloudDensity[10] = vec4[](
                vec4(DAY0_l0_density, DAY0_l1_density, DAY0_l2_density, DAY0_l3_density),
                vec4(DAY1_l0_density, DAY1_l1_density, DAY1_l2_density, DAY1_l3_density),
                vec4(DAY2_l0_density, DAY2_l1_density, DAY2_l2_density, DAY2_l3_density),
                vec4(DAY3_l0_density, DAY3_l1_density, DAY3_l2_density, DAY3_l3_density),
                vec4(DAY4_l0_density, DAY4_l1_density, DAY4_l2_density, DAY4_l3_density),
                vec4(DAY5_l0_density, DAY5_l1_density, DAY5_l2_density, DAY5_l3_density),
                vec4(DAY6_l0_density, DAY6_l1_density, DAY6_l2_density, DAY6_l3_density),
                vec4(DAY7_l0_density, DAY7_l1_density, DAY7_l2_density, DAY7_l3_density),
                vec4(DAY8_l0_density, DAY8_l1_density, DAY8_l2_density, DAY8_l3_density),
                vec4(DAY9_l0_density, DAY9_l1_density, DAY9_l2_density, DAY9_l3_density)
            );

            vec4 getWeatherProfile_coverage = weatherProfile_cloudCoverage[dayCounter];
            vec4 getWeatherProfile_density = weatherProfile_cloudDensity[dayCounter];
            
            smallCumulus = vec2(getWeatherProfile_coverage.r, getWeatherProfile_density.r);
            largeCumulus = vec2(getWeatherProfile_coverage.g, getWeatherProfile_density.g);
            altostratus =  vec2(getWeatherProfile_coverage.b, getWeatherProfile_density.b);
            cirrus =  vec2(getWeatherProfile_coverage.a, getWeatherProfile_density.a);

            //----------- fog density
            vec2 weatherProfile_fogDensity[10] = vec2[](
                vec2(DAY0_ufog_density, DAY0_cfog_density),
                vec2(DAY1_ufog_density, DAY1_cfog_density),
                vec2(DAY2_ufog_density, DAY2_cfog_density),
                vec2(DAY3_ufog_density, DAY3_cfog_density),
                vec2(DAY4_ufog_density, DAY4_cfog_density),
                vec2(DAY5_ufog_density, DAY5_cfog_density),
                vec2(DAY6_ufog_density, DAY6_cfog_density),
                vec2(DAY7_ufog_density, DAY7_cfog_density),
                vec2(DAY8_ufog_density, DAY8_cfog_density),
                vec2(DAY9_ufog_density, DAY9_cfog_density)
            );

            fog = weatherProfile_fogDensity[dayCounter];
        #endif

        float SCmixhistory = 0.1*frameTime;
        if(frameCounter < 4) SCmixhistory = 1.0;
        SC_smallCumulus = interpolateValue(SC_smallCumulus, smallCumulus, SCmixhistory);
        SC_largeCumulus = interpolateValue(SC_largeCumulus, largeCumulus, SCmixhistory);
        SC_altostratus = interpolateValue(SC_altostratus, altostratus, SCmixhistory);
        SC_cirrus = interpolateValue(SC_cirrus, cirrus, SCmixhistory);
        SC_fog = interpolateValue(SC_fog, fog, SCmixhistory);

        ///////////////////////////////////
        /// --- AMBIENT LIGHT STUFF --- ///
        ///////////////////////////////////

        vec3 averageSkyCol_Clouds = vec3(0.0);
        vec3 averageSkyCol = vec3(0.0);

        vec2 sample3x3[9] = vec2[](

            vec2(-1.0, -0.3),
            vec2( 0.0,  0.0),
            vec2( 1.0, -0.3),

            vec2(-1.0, -0.5),
            vec2( 0.0, -0.5),
            vec2( 1.0, -0.5),

            vec2(-1.0, -1.0),
            vec2( 0.0, -1.0),
            vec2( 1.0, -1.0)
        );

        // sample in a 3x3 pattern to get a good area for average color
        
        // int maxIT = 9;
        // for (int i = 0; i < maxIT; i++) {
        // 	vec3 pos = vec3(0.0,1.0,0.0);
        // 	pos.xy += normalize(sample3x3[i]) * vec2(0.3183,0.9000);

        // 	averageSkyCol_Clouds += skyCloudsFromTex(pos,colortex4).rgb/maxIT/150.0;
        // 	averageSkyCol += skyFromTex(pos,colortex4).rgb/maxIT/150.0;
        // }
        float maxIT = 12.0;
        for (int i = 0; i < int(maxIT); i++) {
            vec2 ij = R2_samples(((i*50+1)%1000)*int(maxIT)+i) * vec2(1.0,0.9000);
            vec3 pos = normalize(rodSample(ij)) * vec3(1.0,0.5,1.0) + vec3(0.0,0.5,0.0);

            averageSkyCol_Clouds += skyCloudsFromTex(pos,colortex4).rgb/maxIT/150.0;
            averageSkyCol += 1.5 * skyFromTex(pos,colortex4).rgb/maxIT/150.0;
        }


        // vec3 minimumlight =  vec3(1.0) * 0.01 * MIN_LIGHT_AMOUNT + nightVision * 0.05;

        // luminance based reinhard is useful ouside of tonemapping too.
        averageSkyCol_Clouds = averageSkyCol_Clouds / (1.0+luma(averageSkyCol_Clouds)*0.2);

        averageSkyCol = max(averageSkyCol, 0.0); // + minimumlight;

        #ifdef USE_CUSTOM_SKY_GROUND_LIGHTING_COLORS
            averageSkyCol = luma(averageSkyCol) * vec3(SKY_GROUND_R,SKY_GROUND_G,SKY_GROUND_B);
        #endif

        averageSkyColEclipse = averageSkyCol;

        ////////////////////////////////////////
        /// --- SUNLIGHT/MOONLIGHT STUFF --- ///
        ////////////////////////////////////////

        vec2 planetSphere = vec2(0.0);

        float sunVis = clamp(sunElevation,0.0,0.04)/0.04*clamp(sunElevation,0.0,0.04)/0.04;
        float moonVis = clamp(-moonElevation,0.0,0.04)/0.04*clamp(-moonElevation,0.0,0.04)/0.04;

        vec3 skyAbsorb = vec3(0.0);
        vec3 sunColor = calculateAtmosphere(vec3(0.0), WsunVec, vec3(0.0,1.0,0.0), WsunVec, -WsunVec, planetSphere, skyAbsorb, 25,0.0);
        sunColor = sunColorBase/4000.0 * skyAbsorb;
        vec3 moonColor = moonColorBase/4000.0;

        #ifdef CUSTOM_MOON_ROTATION
            #if LIGHTNING_SHADOWS > 0
                vec3 WmoonVec = customMoonVec2Eclipse;
#else
                vec3 WmoonVec = customMoonVecEclipse;
            #endif

            float moonPhase = 1.0 - 0.5 * (dot(WsunVec, WmoonVec) + 1.0);
            moonVis = smoothstep(0.08, -0.03, -WmoonVec.y);
            moonColor *= moonPhase;
            
        #endif

        // lightSourceColor = sunVis >= 1e-5 ? sunColor * sunVis : moonColor * moonVis;
        vec3 lightSourceColor = sunColor * sunVis + moonColor * moonVis;
        #ifdef CUSTOM_MOON_ROTATION
            lightSourceColor *= smoothstep(0.005, 0.09, length(WmoonVec - WsunVec));
        #endif

        #if defined TWILIGHT_FOREST_FLAG
            vec3 lightSourceColor = vec3(0.0);
            vec3 moonColor = vec3(0.0);
        #endif

        /////////////////////////////////
        ///// --- STORE COLOR LUT --- ///
        /////////////////////////////////

        #ifdef SeparateAmbientColorRain
            vec3 AmbientLightTint = mix(vec3(AmbientLight_R, AmbientLight_G, AmbientLight_B), mix(vec3(AmbientLightRain_R, AmbientLightRain_G, AmbientLightRain_B), vec3(AmbientLightThunder_R, AmbientLightThunder_G, AmbientLightThunder_B), thunderStrength), rainStrength*noPuddleAreas);
#else
            vec3 AmbientLightTint = vec3(AmbientLight_R, AmbientLight_G, AmbientLight_B);
        #endif
        // --- the color of the atmosphere + the average color of the atmosphere.
        vec3 skyGroundCol = skyFromTex(vec3(0, -1 ,0), colortex4).rgb * AmbientLightTint;


        // The ambient probe is sampled by both local and distant shading. Its
        // contribution is attenuated by each surface's existing skylight curve.
        // Do this here once per frame, outside the per-fragment lighting work.
        float outsideNight = ER_NIGHT_LIGHT * smoothstep(0.035,0.25,-sunElevation);
        averageSkyCol_Clouds += outsideNight *
            (vec3(0.115,0.148,0.202) + 0.32*min(averageSkyCol_Clouds,vec3(0.35)));

        /// --- Save light values
        averageSkyCol_CloudsEclipse = interpolateValue(averageSkyCol_CloudsEclipse, averageSkyCol_Clouds * AmbientLightTint * 150.0, mixhistory);

        skyGroundColEclipse = interpolateValue(skyGroundColEclipse, skyGroundCol, mixhistory);

        #ifdef AMBIENT_LIGHT_ONLY
            lightSourceColorEclipse = vec3(0.0);

            sunColorEclipse = vec3(0.0);

            moonColorEclipse = vec3(0.0);
#else
            lightSourceColorEclipse = interpolateValue(lightSourceColorEclipse, lightSourceColor*150.0, mixhistory);

            sunColorEclipse = interpolateValue(sunColorEclipse, sunColor*150.0, mixhistory);

            moonColorEclipse = interpolateValue(moonColorEclipse, moonColor*150.0, mixhistory);
        #endif
#else
            lightSourceColorEclipse = vec3(0.0);

            sunColorEclipse = vec3(0.0);

            moonColorEclipse = vec3(0.0);
    #endif


    // Adapt the original exposure curve from the previous bloom pyramid.
    if (key==15 || key==16) {
    vec2 clampedRes = max(1.0/texelSize,vec2(1920.0,1080.));
	float avgExp = 0.0;
	float avgB = 0.0;
	vec2 resScale = vec2(1920.,1080.)/clampedRes;
	const int maxITexp = 24;
	for (int i = 0; i < maxITexp; i++){
			vec2 ij = R2_samples((frameCounter%2000)*maxITexp+i);
			vec2 tc = 0.5 + (ij-0.5) * 0.7;
			vec3 sp = texture(colortex6, tc/16. * resScale+vec2(0.375*resScale.x+4.5*texelSize.x,.0)).rgb;
			avgExp += log(sqrt(max(luma(sp),1e-8)));
			avgB += log(clamp(dot(sp,vec3(0.07,0.22,0.71)),1e-8,8e-2));
	}

	avgExp = exp(avgExp/maxITexp);
	avgB = exp(avgB/maxITexp);

	if (frameCounter<3) { avgBrightnessEclipse=0.2; avgL2Eclipse=0.04; }
    float avgBrightness = clamp(mix(avgExp,avgBrightnessEclipse,0.95),0.00003051757,65000.0);

	float L = max(avgBrightness,1e-8);
	// float keyVal = 1.03-2.0/(log(L*4000/150.*8./3.0+1.0)/log(10.0)+2.0);
	// float expFunc = 0.5+0.5*tanh(log(L));
	
	// float targetExposure = 1.0/log(L+1.05);
	float targetExposure = (EXPOSURE_DARKENING * 0.35)/log(L+1.0 + EXPOSURE_BRIGHTENING * 0.05);
	// float targetExposure = 0.18/log2(L*2.5+1.045)*0.62; // choc original

	float avgL2 = clamp(mix(avgB,avgL2Eclipse,0.985),0.00003051757,65000.0);
	float targetrodExposure = max(0.012/log2(avgL2+1.002)-0.1,0.0)*1.2;


	float exposure = max(targetExposure*EXPOSURE_MULTIPLIER, 0.0);

	float centerDepth = 0.0;
    float rodExposure = targetrodExposure;

	#ifndef AUTO_EXPOSURE
	 exposure = Manual_exposure_value;
	 rodExposure = clamp(log(Manual_exposure_value*2.0+1.0)-0.1,0.0,2.0);
	#endif

    //Exposure values
    exposureEclipse = exposure;
    avgBrightnessEclipse = avgBrightness;
    avgL2Eclipse = avgL2;
    rodExposureDepthEclipse = vec2(rodExposure, centerDepth);

    }
    if (key >= 0 && key < 4) result = customShadowMatrixEclipse[key-0];
    if (key == 4) result.xyz = customMoonVecEclipse;
    if (key == 5) result.xyz = customMoonVec2Eclipse;
    if (key == 6) result.xy = SC_smallCumulus;
    if (key == 6) result.zw = SC_largeCumulus;
    if (key == 7) result.xy = SC_altostratus;
    if (key == 7) result.zw = SC_cirrus;
    if (key == 8) result.xy = SC_fog;
    if (key == 9) result.rgb = sunColorEclipse;
    if (key == 10) result.rgb = moonColorEclipse;
    if (key == 11) result.rgb = lightSourceColorEclipse;
    if (key == 12) result.rgb = averageSkyColEclipse;
    if (key == 13) result.rgb = averageSkyCol_CloudsEclipse;
    if (key == 14) result.rgb = skyGroundColEclipse;
    if (key == 15) result.x = exposureEclipse;
    if (key == 15) result.yz = rodExposureDepthEclipse;
    if (key == 15) result.w = avgBrightnessEclipse;
    if (key == 16) result.x = avgL2Eclipse;
    if (key == 16) result.yzw = albedoSmoothEclipse;
    if (key >= 17 && key < 21) result = customShadowPerspectiveEclipse[key-17];

    gl_FragData[0] = result;
}
