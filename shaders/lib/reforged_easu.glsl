// GLSL 3.30 adaptation of AMD FidelityFX FSR 1 EASU, see FSR-LICENSE.txt.
// Input is display-referred RGB in the lower left of the tonemapped target.
// Clamp every tap to that sub-rectangle, including the bilinear outer pairs.
vec3 erPixel(ivec2 q, ivec2 lastPixel) {
    return texelFetch(colortex7,clamp(q,ivec2(0),lastPixel),0).rgb;
}
float erLuma(vec3 v) { return dot(v,vec3(0.5,1.0,0.5)); }

void erSlope(inout vec2 axis, inout float coherence, float w, float mid,
             float left, float right, float below, float above) {
    vec2 l = vec2(left,below);
    vec2 h = vec2(right,above);
    vec2 delta = h-l;
    vec2 local = max(abs(h-mid),abs(l-mid));
    vec2 ratio = min(abs(delta)/max(local,vec2(1e-5)),vec2(1.0));
    axis += w*delta;
    coherence += w*dot(ratio,ratio);
}

// Rotated, anisotropic two-lobe filter with a bounded negative lobe.
vec4 erKernel(vec3 color, vec2 d, mat2 metric, float lobe, float cutoff) {
    vec2 t = metric*d;
    float r2 = min(dot(t,t),cutoff);
    float a = 1.0-lobe*r2;
    float b = 1.0-0.4*r2;
    return vec4(color,1.0)*(a*a*(1.5625*b*b-0.5625));
}
#ifdef ER_FSR_FAST
// Fuse each outer pair with the linear sampler. Stay half a texel inside the
// active image so stale pixels in the unused render target cannot bleed in.
vec3 erPair(vec2 q, vec2 lastPixel, vec2 invSize) {
    // A tiny inset covers normalized-coordinate roundoff at odd resolutions.
    vec2 inset = min(vec2(1.0/256.0),lastPixel*0.5);
    return textureLod(colortex7,(clamp(q,inset,lastPixel-inset)+0.5)*invSize,0.0).rgb;
}
#endif

vec3 erEasu(vec2 pixel, ivec2 sourceSize) {
    ivec2 outputSize = textureSize(colortex7,0);
    if (all(equal(sourceSize,outputSize))) {
        #ifdef ER_FSR_FAST
            return erRcas(ivec2(pixel));
        #else
            return texelFetch(colortex7,ivec2(pixel),0).rgb;
        #endif
    }
    vec2 invSize = 1.0/vec2(outputSize);
    vec2 scaleRatio = vec2(sourceSize)*invSize;
    vec2 src = pixel*scaleRatio-0.5;
    ivec2 p = ivec2(floor(src));
    ivec2 lim = sourceSize-1;
    vec2 f = fract(src);
    vec3 m00 = erPixel(p,lim);
    vec3 m10 = erPixel(p+ivec2(1,0),lim);
    vec3 m01 = erPixel(p+ivec2(0,1),lim);
    vec3 m11 = erPixel(p+ivec2(1,1),lim);
    vec3 lo = min(min(m00,m10),min(m01,m11));
    vec3 hi = max(max(m00,m10),max(m01,m11));
    vec2 axis = vec2(0.0);
    float strength = 0.0;
    #ifdef ER_FSR_FAST
        // Skip the directional filter on nearly constant sky, mist and UI.
        if (all(lessThanEqual(hi-lo,vec3(5.01/255.0))))
            return mix(mix(m00,m10,f.x),mix(m01,m11,f.x),f.y);

        vec3 l = erPair(vec2(float(p.x)-1.0,src.y),vec2(lim),invSize);
        vec3 r = erPair(vec2(float(p.x)+2.0,src.y),vec2(lim),invSize);
        vec3 u = erPair(vec2(src.x,float(p.y)-1.0),vec2(lim),invSize);
        vec3 d = erPair(vec2(src.x,float(p.y)+2.0),vec2(lim),invSize);

        // Reconstruct a cross one source texel from the output location.
        // Use the same RGB values for edge detection and the RCAS estimate.
        vec3 row0 = mix(m00,m10,f.x);
        vec3 row1 = mix(m01,m11,f.x);
        vec3 left  = mix(l,mix(m00,m01,f.y),f.x);
        vec3 right = mix(mix(m10,m11,f.y),r,f.x);
        vec3 below = mix(u,row0,f.y);
        vec3 above = mix(row1,d,f.y);
        erSlope(axis,strength,1.0,erLuma(mix(row0,row1,f.y)),
                erLuma(left),erLuma(right),erLuma(below),erLuma(above));
    #else
        if (all(equal(lo,hi))) return lo;
        vec4 y = vec4(erLuma(m00),erLuma(m10),erLuma(m01),erLuma(m11));
        vec3 u0 = erPixel(p+ivec2( 0,-1),lim);
        vec3 u1 = erPixel(p+ivec2( 1,-1),lim);
        vec3 l0 = erPixel(p+ivec2(-1, 0),lim);
        vec3 l1 = erPixel(p+ivec2(-1, 1),lim);
        vec3 r0 = erPixel(p+ivec2( 2, 0),lim);
        vec3 r1 = erPixel(p+ivec2( 2, 1),lim);
        vec3 d0 = erPixel(p+ivec2( 0, 2),lim);
        vec3 d1 = erPixel(p+ivec2( 1, 2),lim);
        vec2 a = 1.0-f;
        erSlope(axis,strength,a.x*a.y,y.x,erLuma(l0),y.y,erLuma(u0),y.z);
        erSlope(axis,strength,f.x*a.y,y.y,y.x,erLuma(r0),erLuma(u1),y.w);
        erSlope(axis,strength,a.x*f.y,y.z,erLuma(l1),y.w,y.x,erLuma(d0));
        erSlope(axis,strength,f.x*f.y,y.w,y.z,erLuma(r1),y.y,erLuma(d1));
    #endif
    float norm2 = dot(axis,axis);
    axis = norm2<0.000030517578125 ? vec2(1.0,0.0) : axis*inversesqrt(norm2);
    strength *= 0.25*strength;
    float stretch = 1.0/max(abs(axis.x),abs(axis.y));
    vec2 scale = mix(vec2(1.0),vec2(stretch,0.5),strength);
    mat2 metric = mat2(scale*vec2(axis.x,-axis.y),scale*axis.yx);
    float lobe = 0.5-0.29*strength;
    float limit = 1.0/lobe;
    vec4 s = erKernel(m00,vec2(0,0)-f,metric,lobe,limit)
           + erKernel(m10,vec2(1,0)-f,metric,lobe,limit)
           + erKernel(m01,vec2(0,1)-f,metric,lobe,limit)
           + erKernel(m11,vec2(1,1)-f,metric,lobe,limit);
    #ifdef ER_FSR_FAST
        s += erKernel(l,vec2(-1.0-f.x,0.0),metric,lobe,limit)
           + erKernel(r,vec2( 2.0-f.x,0.0),metric,lobe,limit)
           + erKernel(u,vec2(0.0,-1.0-f.y),metric,lobe,limit)
           + erKernel(d,vec2(0.0, 2.0-f.y),metric,lobe,limit);
    #else
        s += erKernel(u0,vec2( 0,-1)-f,metric,lobe,limit)
           + erKernel(u1,vec2( 1,-1)-f,metric,lobe,limit)
           + erKernel(l0,vec2(-1, 0)-f,metric,lobe,limit)
           + erKernel(r0,vec2( 2, 0)-f,metric,lobe,limit)
           + erKernel(l1,vec2(-1, 1)-f,metric,lobe,limit)
           + erKernel(r1,vec2( 2, 1)-f,metric,lobe,limit)
           + erKernel(d0,vec2( 0, 2)-f,metric,lobe,limit)
           + erKernel(d1,vec2( 1, 2)-f,metric,lobe,limit);
    #endif
    vec3 result = clamp(s.rgb/max(s.a,1e-5),lo,hi);
    #ifdef ER_FSR_FAST
        // These taps span more than one display pixel. Scale the lobe to
        // compensate, and preserve the EASU bounds to suppress halos.
        float amount = ER_RCAS*min(scaleRatio.x,scaleRatio.y);
        result = clamp(erSharpen(result,left,right,below,above,amount),lo,hi);
    #endif
    return result;
}
