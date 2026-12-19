#version 460 core

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform sampler2D uImage;

out vec4 fragColor;

vec2 mirrorUv(vec2 uv) {
  vec2 m = mod(uv, 2.0);
  return mix(m, 2.0 - m, step(1.0, m));
}

vec2 rotate2d(vec2 p, float angle) {
  float s = sin(angle);
  float c = cos(angle);
  return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

vec2 applyVortex(vec2 p, vec2 center, float strength, float falloff) {
  vec2 d = p - center;
  float angle = strength * exp(-dot(d, d) * falloff);
  return center + rotate2d(d, angle);
}

vec2 swirlWarp(vec2 p) {
  vec2 w = applyVortex(p, vec2(-0.22, -0.44), 3.0, 2.1);
  w = applyVortex(w, vec2(0.24, 0.46), -3.2, 1.9);
  w = applyVortex(w, vec2(0.0, 0.0), 1.45, 0.85);

  vec2 q = vec2(
    sin(w.y * 3.1 + 0.5) + 0.55 * cos(w.x * 2.7 - w.y * 2.1),
    cos(w.x * 3.0 - 0.4) + 0.55 * sin(w.y * 2.5 + w.x * 2.0)
  );
  w += 0.19 * q;

  vec2 r = vec2(
    sin(w.y * 4.6 + q.x * 1.4),
    cos(w.x * 4.4 + q.y * 1.4)
  );
  w += 0.075 * r;

  return w;
}

vec4 sampleBlurred(vec2 uv) {
  // 17-tap two-ring Gaussian-weighted UV-space blur (weights sum to 1.0).
  const float innerR = 0.065;
  const float innerD = 0.04596;
  const float outerA = 0.12472;
  const float outerB = 0.05166;

  vec4 sum = texture(uImage, mirrorUv(uv)) * 0.16;

  // Inner ring (8 taps, 0.06 each = 0.48).
  sum += texture(uImage, mirrorUv(uv + vec2(innerR, 0.0))) * 0.06;
  sum += texture(uImage, mirrorUv(uv + vec2(-innerR, 0.0))) * 0.06;
  sum += texture(uImage, mirrorUv(uv + vec2(0.0, innerR))) * 0.06;
  sum += texture(uImage, mirrorUv(uv + vec2(0.0, -innerR))) * 0.06;
  sum += texture(uImage, mirrorUv(uv + vec2(innerD, innerD))) * 0.06;
  sum += texture(uImage, mirrorUv(uv + vec2(-innerD, innerD))) * 0.06;
  sum += texture(uImage, mirrorUv(uv + vec2(innerD, -innerD))) * 0.06;
  sum += texture(uImage, mirrorUv(uv + vec2(-innerD, -innerD))) * 0.06;

  // Outer ring rotated 22.5° (8 taps, 0.045 each = 0.36).
  sum += texture(uImage, mirrorUv(uv + vec2(outerA, outerB))) * 0.045;
  sum += texture(uImage, mirrorUv(uv + vec2(-outerA, outerB))) * 0.045;
  sum += texture(uImage, mirrorUv(uv + vec2(outerA, -outerB))) * 0.045;
  sum += texture(uImage, mirrorUv(uv + vec2(-outerA, -outerB))) * 0.045;
  sum += texture(uImage, mirrorUv(uv + vec2(outerB, outerA))) * 0.045;
  sum += texture(uImage, mirrorUv(uv + vec2(-outerB, outerA))) * 0.045;
  sum += texture(uImage, mirrorUv(uv + vec2(outerB, -outerA))) * 0.045;
  sum += texture(uImage, mirrorUv(uv + vec2(-outerB, -outerA))) * 0.045;

  return sum;
}

void main() {
  vec2 safeSize = max(uSize, vec2(1.0));
  vec2 uv = FlutterFragCoord().xy / safeSize;
  vec2 p = (uv - 0.5) * vec2(1.0, safeSize.y / safeSize.x);

  vec2 w1 = swirlWarp(p);
  vec4 c1 = sampleBlurred(w1 * 0.58 + vec2(0.5, 0.5));

  vec2 p2 = rotate2d(p, 1.85) + vec2(0.18, -0.22);
  vec2 w2 = swirlWarp(p2 * 0.92);
  vec4 c2 = sampleBlurred(w2 * 0.54 + vec2(0.5, 0.5));

  float blendMask = 0.24 + 0.18 * sin(w1.x * 2.4 - w1.y * 2.0 + 0.7);
  fragColor = mix(c1, c2, blendMask);
}
