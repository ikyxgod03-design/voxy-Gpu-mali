// Shared optical response of regular and distant geometry.
float shlickFresnelRoughness(float XdotN, float roughness){

	float shlickFresnel = clamp(1.0 + XdotN,0.0,1.0);

	float curves = exp(-4.0*pow(1.0-(roughness),2.5));
	float brightness = exp(-3.0*pow(1.0-sqrt(roughness),3.50));

	shlickFresnel = pow(1.0-pow(1.0-shlickFresnel, mix(1.0, 1.9, curves)),mix(5.0, 2.6, curves));
	shlickFresnel = mix(0.0, mix(1.0,0.065,  brightness) , clamp(shlickFresnel,0.0,1.0));
	
	return shlickFresnel;
}

float eclipseReflectionLight(float level) {
    float v = clamp((level-0.9)*10.0,0.0,1.0);
    float dark = 1.0-v*v;
    return 1.0-dark*dark;
}

float eclipseSnellAlpha(float cosine, float f0) {
    float edge = clamp((cosine-0.46)*10.0,0.0,1.0);
    float window = 1.0-edge*edge;
    return f0+(1.0-f0)*window*window*window;
}

vec3 eclipseReflectedSky(sampler2D atlas, vec3 dir, int medium) {
    // prepare4 writes the sky with clouds at 150 times its working value.
    // Divide by the atlas encoding AND the 8:1 lighting scale exactly once.
    float z = abs(dir.z)>1e-6 ? -dir.z : 1e-6;
    vec2 p = vec2(atan(-dir.x,z)*0.15915494309,asin(clamp(dir.y,-1.0,1.0))*0.31830988618)+0.5;
    vec2 uv = (clamp(p,0.0,1.0)*160.0+vec2(179.5,1.5))/vec2(textureSize(atlas,0));
    vec3 rgb = textureLod(atlas,uv,0.0).rgb*(1.0/1200.0);
    #ifdef SNELLS_WINDOW
        if (medium==1) rgb *= 2.0*exp(-vec3(Water_Absorb_R,Water_Absorb_G,Water_Absorb_B)*15.0);
    #endif
    return rgb;
}
