#version 460 core
#include <flutter/runtime_effect.glsl>
precision mediump float;
layout(location = 0) uniform vec2  uSize;
layout(location = 1) uniform float uTime;       // seconds — the ONLY continuous clock in the product
layout(location = 2) uniform vec2  uCenter;     // (0.5, 1.15) — the ember sits below the frame
layout(location = 3) uniform float uRadius;     // 0.62
layout(location = 4) uniform float uIntensity;  // 0.16 (0.08 in Muharram mode)
layout(location = 5) uniform vec3  uColorCore;  // #C8102E (#B9A7A9 in Muharram mode)
layout(location = 6) uniform vec3  uColorEdge;  // #E63946 (#B9A7A9 in Muharram mode)
out vec4 fragColor;
void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  float asp = uSize.x / max(uSize.y, 1.0);
  vec2  p   = (uv - uCenter) * vec2(asp, 1.0);
  float d   = length(p);
  float th  = atan(p.y, p.x);            // hoisted out of the loop — atan is not cheap
  float w   = 0.0;
  for (int i = 0; i < 3; i++) {          // three static lobes: not a perfect circle
    float fi = float(i);
    w += sin(th * (1.0 + fi) + uTime * (0.12 + fi * 0.05)) * (0.045 / (1.0 + fi));
  }
  float fall = 1.0 - smoothstep(0.0, max(uRadius + w, 0.001), d);
  fall = fall * fall;                                    // quadratic falloff reads as a real blur
  float breathe = 0.86 + 0.14 * sin(uTime * 1.0472);     // 2*pi/6 -> an exact 6.000 s cycle
  float a = fall * uIntensity * breathe;
  fragColor = vec4(mix(uColorEdge, uColorCore, fall) * a, a);   // premultiplied
}
