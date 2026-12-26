#version 330 core
// SPDX-License-Identifier: GPL-3.0-only
in vec2 uv;
out vec4 result;
uniform sampler2D voxels;
uniform sampler2D worldDepth;
uniform mat4 invPV;
uniform vec3 eye;
uniform vec4 sun;
uniform vec4 lamps[4];
uniform int maxLights;
const ivec3 SIZE = ivec3(20, 16, 20);
const int SOLID = 16;
const int MIRROR = 32;

vec4 readCell(ivec3 cell) {
    return texelFetch(voxels, ivec2(cell.x, cell.y + SIZE.y * cell.z), 0);
}

int flags(vec4 block) {
    return int(block.a * 255.0 + 0.5);
}

bool outside(ivec3 cell) {
    return any(lessThan(cell, ivec3(0))) || any(greaterThanEqual(cell, SIZE));
}

// Amanatides-Woo DDA. Advance to the exact next grid plane, one cell
// at a time. A ray to a luminous solid must not occlude itself.
bool trace(vec3 o, vec3 d, float limit, ivec3 emitter,
           out vec4 material, out vec3 normal, out float t) {
    ivec3 cell = ivec3(floor(o));
    ivec3 stepDir = ivec3(sign(d));
    vec3 dt = 1.0 / max(abs(d), vec3(1e-7));
    vec3 side = (vec3(cell) + step(vec3(0.0), d) - o) * vec3(stepDir) * dt;
    side = mix(side, vec3(1e7), lessThan(abs(d), vec3(1e-7)));
    t = 0.0;
    normal = vec3(0.0);
    material = vec4(0.0);
    if (outside(cell)) return false;
    for (int i = 0; i < 32; ++i) {
        if (side.x <= side.y && side.x <= side.z) {
            t = side.x;
            side.x += dt.x;
            cell.x += stepDir.x;
            normal = vec3(-stepDir.x, 0, 0);
        } else if (side.y <= side.z) {
            t = side.y;
            side.y += dt.y;
            cell.y += stepDir.y;
            normal = vec3(0, -stepDir.y, 0);
        } else {
            t = side.z;
            side.z += dt.z;
            cell.z += stepDir.z;
            normal = vec3(0, 0, -stepDir.z);
        }
        if (t > limit || outside(cell) || all(equal(cell, emitter))) return false;
        material = readCell(cell);
        if ((flags(material) & SOLID) != 0) return true;
    }
    return false;
}

bool blocked(vec3 o, vec3 d, float limit, ivec3 emitter) {
    vec4 m;
    vec3 n;
    float t;
    // A neighboring block can touch the surface where the shadow ray starts.
    ivec3 cell = ivec3(floor(o));
    if (outside(cell) || all(equal(cell, emitter))) return false;
    if ((flags(readCell(cell)) & SOLID) != 0) return true;
    return trace(o, d, limit, emitter, m, n, t);
}

vec3 unproject(vec2 xy, float z) {
    vec4 p = invPV * vec4(xy, z, 1.0);
    return eye + p.xyz / p.w;
}

void main() {
    result = vec4(0.0);
    ivec2 dims = textureSize(worldDepth, 0);
    ivec2 pixel = clamp(ivec2(uv * vec2(dims)), ivec2(0), dims - 1);
    float depth = texelFetch(worldDepth, pixel, 0).r;
    if (depth >= 1.0) return;

    vec2 ndc = (vec2(pixel) + 0.5) / vec2(dims) * 2.0 - 1.0;
    vec3 origin = unproject(ndc, -1.0);
    vec3 point = unproject(ndc, depth * 2.0 - 1.0);
    float distanceToScene = length(point - origin);
    if (distanceToScene < 0.01 || distanceToScene > 9.0) return;
    vec3 dir = (point - origin) / distanceToScene;
    vec4 surface;
    vec3 n;
    float t;
    if (!trace(origin, dir, distanceToScene + 0.07, ivec3(-1), surface, n, t)) return;
    // Keep sky, entities and thin geometry that do not match our cube model untouched.
    if (abs(t - distanceToScene) > 0.07 || (flags(surface) & 15) != 0) return;

    vec3 p = origin + t * dir + 0.004 * n;
    vec3 light = vec3(0.0);
    float dim = 0.0;
    float diffuse = max(dot(n, sun.xyz), 0.0);
    if (sun.w * diffuse > 0.005) {
        if (blocked(p, sun.xyz, 10.0, ivec3(-1))) {
            dim = sun.w * (0.18 + 0.27 * diffuse);
        } else {
            light = vec3(0.065, 0.049, 0.025) * sun.w * diffuse;
        }
    }

    // Trace to the most influential nearby emitters. Low uses one, balanced two.
    int used = -1;
    for (int j = 0; j < 2; ++j) {
        if (j >= maxLights) break;
        float best = 0.0;
        int selected = -1;
        for (int i = 0; i < 4; ++i) {
            if (i == used || lamps[i].w <= 0.0) continue;
            vec3 toLight = lamps[i].xyz - p;
            float d2 = dot(toLight, toLight);
            float weight = lamps[i].w * max(dot(n, toLight), 0.0) * inversesqrt(max(d2, 0.01));
            weight *= max(0.0, 1.0 - d2 / 64.0) / (1.0 + 0.31 * d2);
            if (weight > best) { best = weight; selected = i; }
        }
        if (selected < 0 || best < 0.01) break;
        used = selected;
        vec3 delta = lamps[selected].xyz - p;
        ivec3 endCell = ivec3(floor(lamps[selected].xyz));
        if (!blocked(p, normalize(delta), length(delta), endCell)) {
            light += 0.43 * readCell(endCell).rgb * best;
        } else {
            dim += 0.31 * best;
        }
    }

    // One reflected ray. Read the hit voxel's map color even outside the camera frustum.
    if ((flags(surface) & MIRROR) != 0) {
        vec3 r = reflect(dir, n);
        vec4 hit;
        vec3 rn;
        float rt;
        vec3 reflection;
        if (trace(p, r, 9.0, ivec3(-1), hit, rn, rt)) {
            float emissive = float(flags(hit) & 15) / 15.0;
            reflection = hit.rgb * (0.36 + 0.58 * sun.w * max(dot(sun.xyz, rn), 0.0) + emissive);
        } else {
            reflection = vec3(0.33, 0.52, 0.8) * sun.w * max(r.y, 0.0);
        }
        float fresnel = pow(clamp(1.0 + dot(dir, n), 0.0, 1.0), 4.0);
        float mirror = 0.33 + 0.26 * fresnel;
        light = light * (1.0 - mirror) + reflection * mirror;
        dim = mix(dim, 1.0, mirror);
    }
    float fade = 1.0 - smoothstep(6.5, 9.0, t);
    result = vec4(light, min(dim, 0.85)) * fade;
}
