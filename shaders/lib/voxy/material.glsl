// Voxy gives world faces in paired Y, Z, X order.
vec3 eclipseFace(uint f) {
    vec3 axis = f < 2u ? vec3(0,1,0) : (f < 4u ? vec3(0,0,1) : vec3(1,0,0));
    return (f & 1u) == 0u ? -axis : axis;
}
float eclipsePack(float low, float high) {
    vec2 bytes = floor(clamp(vec2(low,high),0.0,1.0)*255.0);
    return dot(bytes,vec2(1.0,256.0))*(1.0/65535.0);
}
vec2 eclipseLight(vec2 texel) {
    return clamp((texel*16.0-0.5)/15.0,0.0,1.0);
}
