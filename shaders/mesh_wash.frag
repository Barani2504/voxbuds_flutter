#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uPhase;
uniform vec4 uColor0;
uniform vec4 uColor1;
uniform vec4 uColor2;
uniform vec4 uScrim;

out vec4 fragColor;

void main() {
  vec2 uv = FlutterFragCoord().xy / max(uSize, vec2(1.0));
  vec2 c0 = vec2(0.15 + sin(uPhase) * 0.14, 0.14 + cos(uPhase * 0.8) * 0.08);
  vec2 c1 = vec2(0.86 + cos(uPhase * 0.9) * 0.14, 0.42 + sin(uPhase * 1.1) * 0.10);
  vec2 c2 = vec2(0.28 + sin(uPhase * 0.7 + 1.2) * 0.12, 0.86 + cos(uPhase * 0.85) * 0.09);

  vec3 col = vec3(0.0);
  col += uColor0.rgb * smoothstep(0.75, 0.0, distance(uv, c0)) * 0.45;
  col += uColor1.rgb * smoothstep(0.75, 0.0, distance(uv, c1)) * 0.45;
  col += uColor2.rgb * smoothstep(0.75, 0.0, distance(uv, c2)) * 0.45;
  col = mix(col, uScrim.rgb, uScrim.a);
  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
