#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uSeed;
uniform vec4 uColorA;
uniform vec4 uColorB;
uniform vec4 uColorC;

out vec4 fragColor;

void main() {
  vec2 uv = FlutterFragCoord().xy / max(uSize, vec2(1.0));
  vec3 base = vec3(0.051, 0.051, 0.086);
  float dA = distance(uv, vec2(0.12, 0.08));
  float dB = distance(uv, vec2(0.92, 0.18));
  float dC = distance(uv, vec2(0.50, 1.05));

  vec3 col = base;
  col += uColorA.rgb * smoothstep(0.62, 0.0, dA) * 0.92;
  col += uColorB.rgb * smoothstep(0.64, 0.0, dB) * 0.88;
  col += uColorC.rgb * smoothstep(0.72, 0.0, dC) * 0.85;
  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
