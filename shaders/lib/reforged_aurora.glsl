// World-space auroral arcs shared by the sky, the cloud tint and reflected sky.
// The angular coordinates follow a circle, so turning through north has no seam.
vec3 erAuroraPalette(float phase) {
    const vec3 jade = vec3(0.075,1.0,0.41);
    const vec3 ice = vec3(0.045,0.67,1.0);
    const vec3 violet = vec3(0.46,0.20,1.0);
    const vec3 rose = vec3(0.98,0.18,0.53);
    #if ER_AURORA_COLOR == 1
        return jade;
    #elif ER_AURORA_COLOR == 2
        return ice;
    #elif ER_AURORA_COLOR == 3
        return violet;
    #elif ER_AURORA_COLOR == 4
        return rose;
    #else
        // Smooth derivatives at the boundaries and at the end of each cycle.
        float t = fract(phase) * 4.0;
        float k = smoothstep(0.0,1.0,fract(t));
        if (t < 1.0) return mix(jade,ice,k);
        if (t < 2.0) return mix(ice,violet,k);
        if (t < 3.0) return mix(violet,rose,k);
        return mix(rose,jade,k);
    #endif
}
float erAuroraPhase() {
    return frameTimeCounter * (ER_AURORA_SPEED / 60.0);
}
float erAuroraAmount(float solarY) {
    float night = smoothstep(0.035,0.23,-solarY);
    return AURORA_BRIGHTNESS * auroraAmount * night * (1.0-0.88*rainStrength);
}

vec3 erAurora(vec3 dir, float solarY) {
    float brightness = erAuroraAmount(solarY);
    if (dir.y < 0.01 || dir.y >= 0.985 || brightness <= 0.0001) return vec3(0.0);
    vec2 circle = dir.xz * inversesqrt(max(dot(dir.xz,dir.xz),0.0001));
    float t = frameTimeCounter * (6.28318530718 / 120.0);
    vec2 drift = vec2(cos(t),sin(t));
    // Vary both folds and elevation long before the noise texture repeats.
    vec3 broad = textureLod(noisetex,0.24*circle+0.041*drift,0.0).rgb;
    float fold = 0.5*sin(4.6*circle.x+2.7*circle.y+2.0*drift.y)
               + 0.28*sin(11.0*circle.y-7.0*circle.x+drift.x*3.0);
    float base = 0.355+0.145*fold+0.26*(broad.b-0.5);
    vec2 sweep = vec2(-circle.y,circle.x);
    vec2 uv = circle + sweep * (0.075*(broad.r-0.25)+0.045*(dir.y-base));
    vec3 detail = textureLod(noisetex,uv*1.13+0.062*drift.yx,0.0).rgb;
    float threads = textureLod(noisetex,uv*5.6+0.16*drift,0.0).b;
    float y = dir.y-base-0.068*(detail.b-0.5);
    // A bright folded lower rim trails upward into thin, fading rays.
    float height = 0.20 + 0.28*broad.g + 0.18*detail.r;
    float curtain = smoothstep(-0.037,0.024,y)*(1.0-smoothstep(0.0,height,y));
    float rim = 1.0-smoothstep(0.0,0.082,abs(y-0.018));
    float backY = dir.y-(0.56-0.075*fold+0.23*(broad.r-0.25)+0.06*detail.g);
    float upper = smoothstep(-0.035,0.04,backY)*(1.0-smoothstep(0.0,0.32,backY));
    float rays = (0.33+1.3*threads)*(0.42+1.75*detail.r);
    float veil = smoothstep(0.01,0.19,dir.y)*(1.0-smoothstep(0.80,0.985,dir.y));
    float strength = veil * brightness * (0.26+0.95*broad.b);
    float phase = erAuroraPhase() + 0.11*circle.x + 0.045*fold;
    vec3 belt = erAuroraPalette(phase);
    vec3 fringe = mix(belt.brg,vec3(0.51,0.23,1.0),0.49);
    vec3 glow = mix(belt,fringe,smoothstep(0.035,0.29,y));
    return strength * (glow*(0.056*curtain*rays+0.024*rim)
                      + fringe*0.024*upper*(0.48+detail.b));
}
