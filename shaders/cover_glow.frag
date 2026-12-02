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
  vec4 base = vec4(0.051, 0.051, 0.086, 1.0);
  float dA = distance(uv, vec2(0.18 + fract(uSeed * 0.13) * 0.25, 0.16));
  float dB = distance(uv, vec2(0.84, 0.80 - fract(uSeed * 0.29) * 0.22));
  float dC = distance(uv, vec2(0.55, 0.36));

  vec3 col = base.rgb;
  col += uColorA.rgb * smoothstep(0.85, 0.0, dA) * 0.65;
  col += uColorB.rgb * smoothstep(0.90, 0.0, dB) * 0.50;
  col += uColorC.rgb * smoothstep(0.65, 0.0, dC) * 0.32;
  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
