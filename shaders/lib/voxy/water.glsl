#include "/lib/voxy/material.glsl"
#include "/lib/eclipse_grid_options.glsl"
#ifdef OVERWORLD_SHADER
#include "/lib/eclipse_water_optics.glsl"
#include "/lib/eclipse_reflection.glsl"
#endif
layout(location=0) out vec4 eclipseForward;
layout(location=1) out vec4 eclipseMask;
layout(location=2) out vec4 eclipseGlass;
layout(location=3) out vec4 eclipseLightmap;

void voxy_emitFragment(VoxyFragmentParameters surface) {
    vec4 texel = surface.sampledColour*surface.tinting;
    if (texel.a <= 0.001) discard;
    bool water = surface.customId == 8u;
    vec3 n = eclipseFace(surface.face);
    vec3 base = pow(clamp(texel.rgb,0.0,1.0),vec3(2.2));
    vec2 lm = eclipseLight(surface.lightMap);
    vec3 lit = vec3(0.009) + vec3(3.6,1.97,0.9)*lm.x*lm.x*lm.x;
    float coverage = water ? 1.0/255.0 : clamp(texel.a,0.0,1.0);
    vec3 shine = vec3(0.0);
    float reflectance = 0.0;
    float surfaceAlpha = coverage;
    #ifdef OVERWORLD_SHADER
        vec3 sun = mat3(gbufferModelViewInverse)*sunPosition;
        vec3 light = sun.y > 0.0 ? sun : texelFetch(colortex15,ivec2(4,0),0).xyz;
        light *= inversesqrt(max(dot(light,light),1e-8));
        vec3 direct = texelFetch(colortex15,ivec2(11,0),0).rgb/2400.0;
        if (water) {
            // Water gets its body colour from the same depth and scattering passes
            // as local water. Do not add a second diffuse, biome-tinted surface.
            base = vec3(0.0);
            vec2 dims = vec2(viewWidth,viewHeight);
            #if defined TAA && defined TAA_UPSCALING
                dims = vec2(eclipseLodWidth,eclipseLodHeight);
            #endif
            vec2 ndc = 2.0*gl_FragCoord.xy/max(dims,vec2(1.0))-1.0;
            vec3 dir = normalize(mat3(gbufferModelViewInverse)*(gbufferProjectionInverse*vec4(ndc,0.0,1.0)).xyz);
            vec3 ref = reflect(dir,n);
            float angle = clamp(abs(dot(dir,n)),0.0,1.0);
            reflectance = 0.02+0.98*shlickFresnelRoughness(-angle,0.0);
            float opacity = reflectance;
            #ifdef SNELLS_WINDOW
                if (isEyeInWater == 1) opacity = eclipseSnellAlpha(angle,0.02);
            #endif
            surfaceAlpha = mix(coverage,1.0,opacity);
            float skyLight = eclipseReflectionLight(lm.y);
            shine = eclipseReflectedSky(colortex4,ref,isEyeInWater);
            #if SUN_SPECULAR_MULT > 0
                // One small lobe for direct sun/moon highlights, no distant SSR.
                float spec = pow(clamp(dot(light,ref),0.0,1.0),420.0);
                if (isEyeInWater != 1) shine += direct * (spec * float(SUN_SPECULAR_MULT));
            #endif
            shine *= skyLight;
        } else {
            vec3 ambient = texelFetch(colortex15,ivec2(13,0),0).rgb/900.0;
            lit += lm.y*lm.y*(ambient*(0.7+0.3*n.y)+direct*max(dot(light,n),0.0));
        }
    #elif defined END_SHADER
        lit += vec3(1.3,0.95,1.6);
    #else
        lit += vec3(0.56,0.19,0.10);
    #endif
    // The first target uses SRC_ALPHA. composite4 restores linear RGB by multiplying by ten.
    float alpha = surfaceAlpha;
    vec3 radiance = mix(base*lit*coverage,shine,reflectance);
    eclipseForward = vec4(radiance*(0.1/max(alpha,0.0001)),alpha);
    eclipseMask = vec4(base,water ? 1.0 : 0.7);
    eclipseGlass = vec4(eclipsePack(0.5,0.5),eclipsePack(texel.r,texel.g),
                         eclipsePack(texel.b,texel.a),0.0);
    eclipseLightmap = vec4(1.0,1.0,eclipsePack(lm.x,lm.y),1.0);
}
