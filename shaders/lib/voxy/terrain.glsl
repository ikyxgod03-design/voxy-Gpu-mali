#include "/lib/voxy/material.glsl"
layout(location=0) out vec4 eclipseColorData;
layout(location=1) out vec4 eclipseMaterialData;
layout(location=2) out vec4 eclipseMaskData;

void voxy_emitFragment(VoxyFragmentParameters surface) {
    // Eclipse's normal and flat normal are both world-space, unlike view-space packs.
    vec3 n = eclipseFace(surface.face);
    vec2 oct = n.xy;
    if (n.z < 0.0) oct = vec2(1.0);
    oct = oct*0.5+0.5;
    vec3 c = clamp(surface.sampledColour.rgb*surface.tinting.rgb,0.0,1.0);
    vec2 lm = eclipseLight(surface.lightMap);
    int block = int(surface.customId);
    bool leaf = block == 56;
    bool plant = block == 12 || block == 13 || block == 14 || block == 54 || block == 55;
    float mask = leaf ? 0.55 : (plant ? 0.60 : 0.65);
    bool lamp = (block >= 191 && block <= 199) || (block >= 242 && block <= 247)
                || block == 188 || block == 189;
    float emission = lamp ? 0.52 : 0.0;
    vec3 normalBytes = n*0.5+0.5;
    eclipseColorData = vec4(eclipsePack(c.r,oct.x),eclipsePack(c.g,oct.y),
                            eclipsePack(c.b,lm.x),eclipsePack(lm.y,mask));
    eclipseMaterialData = vec4(eclipsePack(0.0,normalBytes.x),eclipsePack(0.0,normalBytes.y),
                               eclipsePack(0.0,normalBytes.z),eclipsePack(emission,0.0));
    eclipseMaskData = vec4(0.0);
}
