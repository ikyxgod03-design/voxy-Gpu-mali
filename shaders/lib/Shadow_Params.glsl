uniform float far;
uniform int dhVoxyRenderDistance;

const float k = 1.8;
const float d0 = 0.04 + (1.0-clamp(shadowDistance-64.0, 0.0,1.0)) * 0.1;
const float d1 = 0.61;
const float d0k = d0*k/shadowMapResolution;
float a = exp(d0);
float b = (exp(d1)-a)*150./128.0;

// thank you Espen
// #ifdef DISTANT_HORIZONS_SHADOWMAP
//   float b = (exp(d1)-a)*min(dhVoxyRenderDistance, shadowDistance)/shadowDistance;
// #else
//   float b = (exp(d1)-a)*min(far+16.0*3.5, shadowDistance)/shadowDistance;
// #endif

vec4 BiasShadowProjection(in vec4 projectedShadowSpacePosition) {
  
  float distortFactor = log(length(projectedShadowSpacePosition.xy)*b+a)*k;
  projectedShadowSpacePosition.xy /= distortFactor;
  return projectedShadowSpacePosition;
}

float calcDistort(vec2 worldpos){
  return 1.0/(log(length(worldpos)*b+a)*k);
}

// The last part of the caster range and the texture border have no reliable blockers.
float eclipseShadowCoverage(vec3 p) {
    vec2 edge = abs(2.0*p.xy - 1.0);
    float cover = 1.0 - smoothstep(0.92, 0.985, max(edge.x,edge.y));
    return p.z > 0.0 && p.z < 1.0 ? cover : 0.0;
}
float eclipseShadowFade(float distanceToEye) {
    return 1.0 - smoothstep(0.76*shadowDistance, 0.99*shadowDistance, distanceToEye);
}
float eclipseSkyVisibility(float sky) {
    return smoothstep(0.66, 0.985, sky);
}
