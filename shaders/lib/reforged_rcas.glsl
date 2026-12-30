// GLSL 3.30 adaptation of AMD FidelityFX FSR 1 RCAS, see FSR-LICENSE.txt.
// ER_RCAS controls the linear sharpness multiplier. Use a common lobe for RGB.
vec3 erSharpen(vec3 c, vec3 l, vec3 r, vec3 u, vec3 d, float amount) {
    if (amount<=0.0) return c;
    vec3 lo = min(min(l,r),min(u,d));
    vec3 hi = max(max(l,r),max(u,d));
    // Do not amplify the 8-bit dither in flat areas. Reduce overshoot on
    // strong silhouettes, keeping full contrast enhancement in mid-tones.
    vec3 span = max(hi,c)-min(lo,c);
    float contrast = max(span.r,max(span.g,span.b));
    float gain = clamp(contrast*64.0-0.75,0.0,1.0);
    gain *= 1.0-0.65*smoothstep(0.22,0.65,contrast);
    vec3 dark = -min(lo,c)/max(4.0*hi,vec3(1e-5));
    vec3 bright = (max(hi,c)-1.0)/max(4.0*(1.0-lo),vec3(1e-5));
    vec3 bound = max(dark,bright);
    float k = amount*gain*clamp(max(bound.x,max(bound.y,bound.z)),-0.1875,0.0);
    return clamp((c+k*(l+r+u+d))/(1.0+4.0*k),0.0,1.0);
}

// Full filter and 1:1 mode use the output grid.
vec3 erRcas(ivec2 p) {
    vec3 c = texelFetch(colortex7,p,0).rgb;
    if(ER_RCAS<=0.0) return c;
    ivec2 edge = textureSize(colortex7,0)-1;
    vec3 l = texelFetch(colortex7,max(p-ivec2(1,0),ivec2(0)),0).rgb;
    vec3 r = texelFetch(colortex7,min(p+ivec2(1,0),edge),0).rgb;
    vec3 u = texelFetch(colortex7,max(p-ivec2(0,1),ivec2(0)),0).rgb;
    vec3 d = texelFetch(colortex7,min(p+ivec2(0,1),edge),0).rgb;
    return erSharpen(c,l,r,u,d,ER_RCAS);
}
