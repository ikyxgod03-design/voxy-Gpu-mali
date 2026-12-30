#if defined FAST_FILTERS && defined ENABLE_PBR
    #include "/Lib/IndividualFounctions/Reflections/ReflectionFilter.glsl"
#endif

#ifdef DIMENSION_MAIN
	void CalculateSpecularReflections(inout vec3 color, vec3 viewPos, vec3 viewDir, vec3 normal, vec3 albedo, float waterAbsorption, Material material){
#else
	void CalculateSpecularReflections(inout vec3 color, vec3 viewPos, vec3 viewDir, vec3 normal, vec3 albedo, Material material){
#endif

	vec4 data = texelFetch(colortex3, texelCoord, 0);
    #if defined FAST_FILTERS && defined ENABLE_PBR
        if (data.a > 0.0001){
            #ifdef TAA
                vec2 noise = BlueNoiseTemproal() - 0.5;
            #else
                vec2 noise = BlueNoise() - 0.5;
            #endif
            AtrousWaveletFilter(data, viewPos, viewDir, normal, material.roughness, 20.0, noise);
        }
    #endif
    vec3 reflection = CurveToLinear(data.rgb);

	#ifndef DIMENSION_NETHER
		if (texelFetch(colortex1, texelCoord, 0).a < 0.5){
	#endif

		reflection *= mix(vec3(1.0), albedo, vec3(material.metalness));

		vec3 l = normalize(reflect(viewDir, normal) + normal * material.roughness);

		vec3 h = normalize(l - viewDir);
		float LdotH = saturate(dot(l, h));
		float NdotL = saturate(dot(normal, l));
		float NdotV = saturate(dot(normal, -viewDir));

		float specular = F_Schlick(LdotH, material.f0, 1.0);
		specular *= V_Schlick(NdotL, NdotV + 0.8, material.roughness);
		specular *= material.reflectionStrength;

		specular = mix(specular, 1.0, material.metalness);

		vec3 temp = color;

		float diff = (length(color) - length(reflection)) / max(length(color) + length(reflection), 1e-20);
		diff = sign(diff) * sqrt(abs(diff));
		specular += 0.75 * diff * (1.0 - specular) * specular;

	#ifdef DIMENSION_MAIN
		color = mix(color, reflection, saturate(specular * waterAbsorption));
		color += temp * (material.metalness * waterAbsorption);
	#else
		color = mix(color, reflection, saturate(specular));
		color += temp * material.metalness;
	#endif

	#ifndef DIMENSION_NETHER
		}else{
			color = reflection;
		}
	#endif
}
