#if AURORA_LOCATION > 0
    #include "/lib/reforged_aurora.glsl"
#endif
uniform float thunderStrength;
uniform int worldDay;
uniform int worldTime;
uniform float moonElevation;
uniform float worldTimeSmooth;
uniform float cloudTime;


#if CLOUD_MOVEMENT_TYPE == 0
	float cloud_movement = (worldTimeSmooth  + mod(worldDay,100)*24000.0) / 24.0 * Cloud_Speed;
#else
	float cloud_movement = cloudTime * Cloud_Speed;
#endif

float lightningFlashTimer = floor(frameTimeCounter * 11.0);
float randomSeed = fract(sin(dot(vec2(lightningFlashTimer), vec2(12.9898,78.233))) * 43758.5453);
float lightningFlash = mix(0.1, 2.5, randomSeed);

uniform sampler2D colortex4;

#ifdef CloudLayer3
// Cirrus code shamelessly "borrowed" from photon shader and edited

vec2 hash2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
	p3 += dot(p3, p3.yzx+33.33);
	return fract((p3.xx+p3.yz)*p3.zy);
}

vec2 normalize_hash(vec2 p) {
	return normalize(hash2(p) - 0.5);
}

vec2 perlin_gradient(vec2 coord) {
	vec2 i = floor(coord);
	vec2 f = fract(coord);

	vec2 u 	= f * f * (3.0 - 2.0 * f); 					// Photon uses quintic interpolation
	vec2 du = 30.0 * f * f * (f * (f - 2.0) + 1.0); 	// This ain't mathematically correct but it looks better ¯\_(ツ)_/¯

	vec2 g0 = normalize_hash(i);
	vec2 g1 = normalize_hash(i + vec2(1.0, 0.0));
	vec2 g2 = normalize_hash(i + vec2(0.0, 1.0));
	vec2 g3 = normalize_hash(i + vec2(1.0, 1.0));

	float v0 = dot(g0, f);
	float v1 = dot(g1, f - vec2(1.0, 0.0));
	float v2 = dot(g2, f - vec2(0.0, 1.0));
	float v3 = dot(g3, f - vec2(1.0, 1.0));

	vec2 omu = 1.0 - u;
	return vec2(
		((v1 - v0) * omu.y + (v3 - v2) * u.y) * du.x,
		((v2 - v0) * omu.x + (v3 - v1) * u.x) * du.y
	);
}

vec2 curl2D(vec2 coord) {
	vec2 gradient = perlin_gradient(coord);
	return vec2(gradient.y, -gradient.x);
}
#endif

// Sample explicit LOD 0 inside divergent loops. R and G store adjacent
// vertical slices, separated by 193 texels in the supplied noise atlas.
float cloudNoise(vec3 p) {
    float layer = floor(p.y);
    float t = fract(p.y);
    vec2 n = textureLod(noisetex, (p.xz + vec2(0.0,193.0*layer)) / 512.0, 0.0).gr;
    return mix(n.x,n.y,t*t*(3.0-2.0*t));
}

// Clip the viewing ray to the actual layer before picking any samples.
// This handles cameras below, inside, and above the cloud deck.
vec2 cloudSegment(vec3 ray, float base, float thickness, float limit) {
    float y = base-cameraPosition.y;
    if (abs(ray.y)<1e-6)
        return vec2(0.0, (y<=0.0 && y+thickness>=0.0) ? limit : 0.0);
    vec2 ends = vec2(y,y+thickness)/ray.y;
    return vec2(max(0.0,min(ends.x,ends.y)), min(limit,max(ends.x,ends.y)));
}

struct CloudLight {
    vec3 direction;
    vec3 diffuse;
    vec3 rim;
    vec3 ambient;
    vec3 haze;
    float footprint;
};

#if CLOUD_PHASE == 0
	// Henyey-Greenstein
	float phaseCloud(float x, float g){
		float gg = g * g;
		return (gg * -0.25 + 0.25) * pow(-2.0 * (g * x) + (gg + 1.0), -1.5) / 3.14;
	}
#elif CLOUD_PHASE == 1
	// Cornette-Shanks
	float phaseCloud(float x, float g){
		return (3.0 * (1.0 - g * g) * (1.0 + x * x)) / (25.133 * (2.0 + g * g) * pow(1.0 + g * g - 2.0 * g * x, 1.5));
	}
#else
	// HG-Draine
	float phaseCloud(in float x, in float g)
	{
		const float a = 0.9;
		float gg = g * g;
		return ((1 - gg)*(1 + a*x*x))/(4.*(1 + (a*(1 + 2*gg))/3.) * 3.1415926 * pow(1 + gg - 2*g*x,1.5));
	}
#endif

// Large-scale weather and vertical profile are also used for the sun probe.
float cumulusBody(vec3 p, float h, vec2 wind, float scale, float cover, bool upper) {
    if (h<=0.0 || h>=1.0) return 0.0;
    vec2 uv = (upper ? p.zx : p.xz) * 0.25;
    vec2 a = (uv+wind) * scale;
    vec2 b = (uv-wind) * scale;
    float broad = textureLod(noisetex,a*(upper ? 0.0001 : 0.0002),0.0).b;
    float cell;
    if (upper) {
        cell = broad*0.7 + textureLod(noisetex,b*0.0004,0.0).b;
    } else {
        float puff = 1.0-textureLod(noisetex,b*0.002,0.0).r;
        cell = abs(broad-0.6)+puff*puff;
    }
    float profile = (1.0-smoothstep(0.50,1.0,h))*(1.0-0.36*h);
    return max((cover-cell)*inversesqrt(max(cover,0.001)) + profile-1.0, 0.0);
}

vec4 cumulus(vec3 ray, float limit, CloudLight light, float seed, bool upper,
             float base, float thickness, float extent, float scale, float detail,
             vec2 weather, out float depth) {
    depth = limit;
    vec4 result = vec4(0.0,0.0,0.0,1.0);
    vec2 segment = cloudSegment(ray,base,thickness,min(extent,limit));
    if (segment.y<=segment.x || thickness<=0.0) return result;
    float cover = weather.x + rainStrength*Rain_coverage + thunderStrength*Thunder_coverage;
    float density = min(weather.y + 0.1*(rainStrength+thunderStrength),1.0);
    if (cover<=0.0 || density<=0.0) return result;

    // Limit the march at grazing angles. Fade the whole integrated column,
    // not individual samples, so an opaque horizon cannot end in a hard line.
    float grazing = 1.0-smoothstep(0.07,0.52,abs(ray.y));
    float span = min(segment.y-segment.x,thickness*mix(4.0,1.65,grazing));
    float reach = min(extent,upper ? 9000.0 : 5500.0);
    float fade = 1.0-smoothstep(0.38*reach,reach,segment.x);
    if (fade<=0.0) return result;
    #ifdef VL_CLOUDS_DEFERRED
        const int steps = min(CLOUD_SAMPLES,4);
    #else
        const int steps = CLOUD_SAMPLES;
    #endif
    float stride = span/float(steps);
    float invHeight = 1.0/thickness;
    vec2 wind = vec2(cloud_movement * (upper ? 3.0 : 1.0));
    // A fixed midpoint is stable on the reflection atlas. The main sky
    // uses short stratified offsets to hide banding on distant layers.
    #ifdef VL_CLOUDS_DEFERRED
        float start = segment.x+stride*0.5;
    #else
        float start = segment.x+stride*(0.5 + (0.07+0.25*grazing)*(seed-0.5));
    #endif
    vec3 origin = cameraPosition + ray*start;
    float depthSum = 0.0;
    float invReach = 1.0/reach;
    // Work in world space at fixed heights. Suppress frequencies smaller
    // than the ray footprint before they can alias into moving speckles.
    for (int i=0; i<steps; ++i) {
        float travel = start+float(i)*stride;
        vec3 p = origin + ray*(float(i)*stride);
        float h = (p.y-base)*invHeight;
        float body = cumulusBody(p,h,wind,scale,cover,upper);
        if (body<=0.001) continue;
        float footprint = travel*light.footprint;
        vec3 q = vec3(p.x-cloud_movement,p.y-base,p.z-cloud_movement);
        q.xz += 24.0*h*h;
        q *= scale*detail*vec3(0.00092,0.00024,0.00092);
        float coarse = cloudNoise(q);
        float fine = 0.0;
        #ifndef VL_CLOUDS_DEFERRED
            float weight = 1.0-smoothstep(1.3,5.0,footprint);
            if (weight>0.01) fine = (cloudNoise(q*3.25)-0.236)*weight;
        #endif
        float erosion = max(0.0,0.145 + (0.236-coarse)*0.59 - fine*0.28);
        float shape = max(0.0,body-erosion);
        if (shape<=0.001) continue;
        float bottom = smoothstep(0.0,0.28,h);
        float optical = shape*bottom*density*min(stride,42.0);
        float opacity = 1.0-exp2(-1.442695*optical);
        float contribution = result.a*opacity;

        // A single broad probe towards the light complements local density.
        // The reflection atlas only needs the low-frequency lighting.
        float blocker = shape;
        #ifndef VL_CLOUDS_DEFERRED
            vec3 probe = p + light.direction*(thickness*0.24);
            blocker = max(cumulusBody(probe,(probe.y-base)*invHeight,wind,scale,cover,upper)-0.115,0.0);
        #endif
        float sun = exp2(-density*(12.0*blocker+5.0*shape));
        float edge = 1.0-smoothstep(0.0,0.32,shape);
        vec3 lighting = light.ambient*(0.65+0.65*h-0.22*min(shape,1.0))
                      + (light.diffuse+light.rim*(edge*edge))*sun;
        if (lightningBoltPosition.w>0.0) {
            float dist = length(p.xz-cameraPosition.xz-lightningBoltPosition.xz);
            lighting += vec3(1.3,1.5,3.0)*(exp2(-0.00865*dist)*density*lightningFlash);
        }
        float haze = exp2(-3.6*travel*invReach);
        result.rgb += mix(light.haze,lighting,haze)*contribution;
        depthSum += travel*contribution;
        result.a -= contribution;
        if (result.a < 0.008) break;
    }
    depth = depthSum/max(1.0-result.a,1e-5);
    return vec4(result.rgb*fade,1.0-(1.0-result.a)*fade);
}

#if defined CloudLayer2 || defined CloudLayer3
vec4 highCloud(vec3 ray, float limit, CloudLight light, float height, float extent,
               vec2 weather, bool cirrus, out float depth) {
    const vec4 empty = vec4(0.0,0.0,0.0,1.0);
    vec2 seg = cloudSegment(ray,height,5.0,min(limit,extent));
    depth = max(0.0,0.5*(seg.x+seg.y));
    if (seg.y<=seg.x || weather.y<=0.0) return empty;
    vec3 position = cameraPosition+ray*depth;
    float coverage = weather.x;
    float largeCloud,smallCloud;
    float shape = 0.0;
    #ifdef CloudLayer3
    if (cirrus) {
			vec2 coord = position.zx + 6.0*cloud_movement;

			vec2 curl = curl2D(0.00002 * coord) * 0.5
					+ curl2D(0.00005 * coord) * 0.25
					+ curl2D(0.00018 * coord) * 0.125;

			largeCloud = textureLod(noisetex, (position.xz + cloud_movement*2.0)/80000. * CloudLayer3_scale,0.0).b;
			smallCloud = textureLod(noisetex, (0.000005 / max(CloudLayer3_scale,0.01)) * coord,0.0).r;

			float detail_amplitude = 0.3;
			float detail_frequency = 0.00002;
			float curl_strength    = 1.3;

			for (int i = 0; i < 3; ++i) {
				float detail = textureLod(noisetex, coord * detail_frequency + curl * curl_strength,0.0).r;

				smallCloud -= detail * detail_amplitude;

				detail_amplitude *= 0.5;
				detail_frequency *= 4.0;
				curl_strength 	 *= 2.7;
			}

			smallCloud = abs(largeCloud* -0.4) + smallCloud;

			float val = coverage;
			shape = min(max(val - smallCloud,0.0)/sqrt(max(val,0.0001)),1.0);

    }
    #endif
    #ifdef CloudLayer2
    if (!cirrus) {
			coverage += Rain_coverage * rainStrength;
			coverage += Thunder_coverage * thunderStrength;

			largeCloud = textureLod(noisetex, (position.xz + cloud_movement*20.0)/100000. * CloudLayer2_scale,0.0).b;
			smallCloud = 1.0 - textureLod(noisetex, ((position.xz + vec2(-cloud_movement,cloud_movement)*20.0)/7500. - vec2(1.0-largeCloud, -largeCloud)/5.0) * CloudLayer2_scale,0.0).b;

			smallCloud = largeCloud + smallCloud * 0.4 * clamp(0.9-largeCloud,0.0,1.0);

			float val = coverage;
			shape = min(max(val - smallCloud,0.0)/sqrt(max(val,0.0001)),1.0);
			shape *= shape;

    }
    #endif
    float opacity = (1.0-exp(-min(80.0,seg.y-seg.x)*shape*weather.y))
                  * (1.0-smoothstep(0.45*extent,extent,depth));
    vec3 lit = light.ambient+light.diffuse*(0.60-0.3*shape)+light.rim*0.18;
    lit = mix(light.haze,lit,exp2(-0.000026*depth));
    return vec4(lit*opacity,1.0-opacity);
}
#endif

// RGB is premultiplied radiance, alpha is transmittance. The depth moment
// keeps transparent edges from switching the fog cutoff between two planes.
void addCloud(inout vec4 stack, inout float moment, vec4 layer, float depth, bool up) {
    float d = depth*(1.0-layer.a);
    if (up) {
        stack.rgb += layer.rgb*stack.a;
        moment += d*stack.a;
    } else {
        stack.rgb = layer.rgb+layer.a*stack.rgb;
        moment = d+layer.a*moment;
    }
    stack.a *= layer.a;
}

vec4 GetVolumetricClouds(vec3 viewPos, vec2 dither, vec3 sunVector, vec3 moonVector,
                         vec3 directLightCol, vec3 directLightCol2, vec3 indirectLightCol,
                         inout float cloudPlaneDistance, bool skyRay) {
    vec4 stack = vec4(0.0,0.0,0.0,1.0);
    vec3 worldRay = mat3(gbufferModelViewInverse)*viewPos;
    float hit = max(length(worldRay),0.001);
    cloudPlaneDistance = hit;
    #ifdef VOLUMETRIC_CLOUDS
    float limit = skyRay ? 200000.0 : max(0.0,hit-0.05);
    vec3 ray = worldRay/hit;
    float base = CloudLayer0_height;
    #ifdef AETHER_FLAG
        base -= 350.0;
    #endif
    // Most rays terminate below the lowest enabled layer.
    float low = 1e8, high = -1e8;
    #ifdef CloudLayer0
        float thickness = CloudLayer0_tallness/max(0.01,CloudLayer0_scale);
        low = min(low,base);
        high = max(high,base+thickness);
    #endif
    #ifdef CloudLayer1
        low = min(low,CloudLayer1_height);
        high = max(high,CloudLayer1_height+CloudLayer1_tallness);
    #endif
    #ifdef CloudLayer2
        low = min(low,CloudLayer2_height);
        high = max(high,CloudLayer2_height+5.0);
    #endif
    #ifdef CloudLayer3
        low = min(low,CloudLayer3_height);
        high = max(high,CloudLayer3_height+5.0);
    #endif
    // Reject rays that point too close to the horizon to reach any
    // visible layer before fetching sky radiance and evaluating phase.
    float maxTravel = 0.0;
    #ifdef CloudLayer0
        maxTravel = 5500.0;
    #endif
    #ifdef CloudLayer1
        maxTravel = 9000.0;
    #endif
    #ifdef CloudLayer2
        maxTravel = max(maxTravel,CloudLayer2_distance);
    #endif
    #ifdef CloudLayer3
        maxTravel = max(maxTravel,CloudLayer3_distance);
    #endif
    float endY = cameraPosition.y+ray.y*min(limit,maxTravel);
    if (max(cameraPosition.y,endY)<low || min(cameraPosition.y,endY)>high) return stack;

    float sunVis = smoothstep(-0.06,0.1,sunElevation);
    float moonVis = smoothstep(0.0,0.2,moonVector.y);
	#if defined EXCLUDE_WRITE_TO_LUT && defined USE_CUSTOM_CLOUD_LIGHTING_COLORS
		directLightCol = dot(directLightCol,vec3(0.21, 0.72, 0.07)) * vec3(DIRECTLIGHT_CLOUDS_R,DIRECTLIGHT_CLOUDS_G,DIRECTLIGHT_CLOUDS_B);
		directLightCol2 = dot(directLightCol2,vec3(0.21, 0.72, 0.07)) * vec3(DIRECTLIGHT_CLOUDS_R,DIRECTLIGHT_CLOUDS_G,DIRECTLIGHT_CLOUDS_B);
		indirectLightCol = dot(indirectLightCol,vec3(0.21, 0.72, 0.07)) * vec3(INDIRECTLIGHT_CLOUDS_R,INDIRECTLIGHT_CLOUDS_G,INDIRECTLIGHT_CLOUDS_B);
	#endif

    CloudLight light;
    light.direction = sunVis>0.5 ? sunVector : moonVector;
    vec3 key = directLightCol*sunVis*sunVis + directLightCol2*moonVis*moonVis*(1.0-sunVis*sunVis);
    float cosine = clamp(dot(ray,light.direction),-1.0,1.0);
    float phase = phaseCloud(cosine,0.52);
    light.diffuse = key * (0.68+0.58*abs(cosine));
    light.rim = key * (0.26+2.6*phase/(1.0+phase));
    light.ambient = indirectLightCol*(1.0+sunVis);
    #if AURORA_LOCATION > 0
        #ifdef LUT
            const float mult = 0.20;
        #else
            const float mult = 0.008;
        #endif
        if (sunElevation<0.0)
            light.ambient += mult*erAuroraPalette(erAuroraPhase())*erAuroraAmount(sunVector.y);
    #endif
    light.haze = skyFromTex(ray,colortex4)*Sky_Brightness/1200.0;
    #ifdef VL_CLOUDS_DEFERRED
        light.footprint = 0.02;
        light.haze *= 40.0;
    #else
        light.footprint = abs(gbufferProjectionInverse[1].y)*2.0*texelSize.y/(VL_RENDER_SCALE*RENDER_SCALE.y);
    #endif
    bool up = ray.y>=0.0;
    float moment=0.0, depth=0.0;
    vec4 layer;
    #ifdef CloudLayer0
        layer = cumulus(ray,limit,light,dither.y,false,base,thickness,CloudLayer0_distance,
                        CloudLayer0_scale,CloudLayer0_detail,SC_smallCumulus,depth);
        addCloud(stack,moment,layer,depth,up);
    #endif
    #ifdef CloudLayer1
        if (!up || stack.a>0.008) {
            layer = cumulus(ray,limit,light,dither.y,true,CloudLayer1_height,CloudLayer1_tallness,
                            CloudLayer1_distance,CloudLayer1_scale,CloudLayer1_detail,SC_largeCumulus,depth);
            addCloud(stack,moment,layer,depth,up);
        }
    #endif
    #ifdef CloudLayer2
        if (!up || stack.a>0.008) {
            layer = highCloud(ray,limit,light,CloudLayer2_height,CloudLayer2_distance,SC_altostratus,false,depth);
            addCloud(stack,moment,layer,depth,up);
        }
    #endif
    #ifdef CloudLayer3
        if (!up || stack.a>0.008) {
            layer = highCloud(ray,limit,light,CloudLayer3_height,CloudLayer3_distance,SC_cirrus,true,depth);
            addCloud(stack,moment,layer,depth,up);
        }
    #endif
    cloudPlaneDistance = min(hit,moment+hit*stack.a);
    #endif
    return stack;
}
