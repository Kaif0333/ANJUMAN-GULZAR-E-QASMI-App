#version 460 core
#include <flutter/runtime_effect.glsl>
precision mediump float;
layout(location = 0) uniform vec2  uSize;      // rect size, logical px
layout(location = 1) uniform float uSweep;     // sweep head, -0.30 .. 1.30 (parked at -0.30)
layout(location = 2) uniform float uAngle;     // radians; 1.9199 = 110 deg (1.2217 = 70 deg in RTL)
layout(location = 3) uniform float uMetalMix;  // 1.0; 0.0 = flat #E8E8EA on tier C
layout(location = 4) uniform float uMinLum;    // 0.0 graphics; 0.5412 (#8A8F94) whenever masking text
layout(location = 5) uniform float uOpacity;   // 1.0
out vec4 fragColor;
// named consts, never an array literal — array literals can crash at runtime on Impeller
const vec3 S0=vec3(0.431,0.451,0.471), S1=vec3(0.847,0.859,0.874), S2=vec3(0.949,0.957,0.965);
const vec3 S3=vec3(0.604,0.627,0.651), S4=vec3(0.357,0.376,0.396), FLAT=vec3(0.910,0.910,0.918);
void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  vec2  dir = vec2(cos(uAngle), sin(uAngle));
  float t   = clamp(dot(uv - 0.5, dir) + 0.5, 0.0, 1.0);
  vec3  m   = mix(S0, S1, smoothstep(0.00, 0.31, t));
  m = mix(m, S2, smoothstep(0.31, 0.44, t));
  m = mix(m, S3, smoothstep(0.44, 0.62, t));
  m = mix(m, S4, smoothstep(0.62, 1.00, t));
  m = max(mix(FLAT, m, uMetalMix), vec3(uMinLum));            // WCAG floor when masking text
  float band = 1.0 - smoothstep(0.0, 0.10, abs(t - uSweep));  // 40/50/60 band, half-width 0.10
  m = clamp(m + band * band * 0.55, 0.0, 1.0);                // this tightness reads as metal, not neon
  float a = clamp(uOpacity, 0.0, 1.0);
  fragColor = vec4(m * a, a);                                 // premultiplied
}
