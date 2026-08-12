#version 460 core
#include <flutter/runtime_effect.glsl>
precision mediump float;
layout(location = 0) uniform vec2  uSize;
layout(location = 1) uniform float uTime;      // seconds; held at 0.0 under reduce-motion
layout(location = 2) uniform float uGrain;     // 0.045
layout(location = 3) uniform float uVignette;  // 0.55
layout(location = 4) uniform float uVigStart;  // 0.35
layout(location = 5) uniform float uSeed;      // 15.0
layout(location = 6) uniform float uOpacity;   // 1.0
out vec4 fragColor;
const vec3 INK = vec3(0.043, 0.043, 0.043);    // #0B0B0B
void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv   = frag / uSize;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  float tq = floor(uTime * 12.0);        // quantised to 12 fps — 60 fps grain reads as TV static
  float n  = 0.0;
  for (int i = 0; i < 2; i++) {          // two static taps; the bound is a literal
    vec2 p = frag * (1.0 + float(i) * 0.61) + vec2(tq * 37.0, tq * 17.0) + uSeed;
    n += fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
  }
  float ga  = abs(n) * uGrain;
  vec3  gc  = vec3(step(0.0, n));        // white speck or black speck
  float asp = uSize.x / max(uSize.y, 1.0);
  float d   = length((uv - 0.5) * vec2(asp, 1.0)) * 1.4142;
  float va  = smoothstep(uVigStart, 1.0, d) * uVignette;
  vec3  rgb = gc * ga + INK * va * (1.0 - ga);                // both premultiplied
  float a   = ga + va * (1.0 - ga);
  fragColor = vec4(rgb, a) * clamp(uOpacity, 0.0, 1.0);
}
