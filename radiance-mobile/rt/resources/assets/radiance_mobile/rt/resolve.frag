#version 330 core
// SPDX-License-Identifier: GPL-3.0-only
in vec2 uv;
out vec4 result;
uniform sampler2D lightBuffer;
uniform sampler2D worldDepth;
// Add incident light and attenuate the destination. Never sample the
// framebuffer's color attachment while rendering into it.
void main() {
    float d = texture(worldDepth, uv).r;
    if (d >= 1.0) discard;
    vec2 size = vec2(textureSize(lightBuffer, 0));
    vec2 center = (floor(uv * size) + 0.5) / size;
    float ds = texture(worldDepth, center).r;
    float diff = abs(ds - d) / max(1.0 - d, 0.0001);
    result = texture(lightBuffer, uv) * (1.0 - smoothstep(0.04, 0.20, diff));
}
