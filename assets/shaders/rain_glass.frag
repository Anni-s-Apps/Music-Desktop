#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform float uTime;
uniform float uIntensity;
uniform float uDim;
uniform sampler2D uTexture;

out vec4 fragColor;

float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

vec3 hash13(float p) {
  vec3 p3 = fract(vec3(p) * vec3(0.1031, 0.11369, 0.13787));
  p3 += dot(p3, p3.yzx + 19.19);
  return fract(vec3((p3.x + p3.y) * p3.z, (p3.x + p3.z) * p3.y, (p3.y + p3.z) * p3.x));
}

float saw(float b, float t) {
  return smoothstep(0.0, b, t) * smoothstep(1.0, b, t);
}

vec2 dropLayer(vec2 uv, float t) {
  vec2 UV = uv;
  uv.y += t * 0.75;
  vec2 a = vec2(6.0, 1.0);
  vec2 grid = a * 2.0;
  vec2 id = floor(uv * grid);

  float colShift = hash12(vec2(id.x, 1.0));
  uv.y += colShift;

  id = floor(uv * grid);
  vec3 n = hash13(id.x * 35.2 + id.y * 2376.1);
  vec2 st = fract(uv * grid) - vec2(0.5, 0.0);

  float x = n.x - 0.5;
  float y = UV.y * 20.0;
  float wiggle = sin(y + sin(y));
  x += wiggle * (0.5 - abs(x)) * (n.z - 0.5);
  x *= 0.7;

  float ti = fract(t + n.z);
  y = (saw(0.85, ti) - 0.5) * 0.9 + 0.5;
  vec2 p = vec2(x, y);

  float d = length((st - p) * a.yx);
  float mainDrop = smoothstep(0.4, 0.0, d);

  float r = sqrt(smoothstep(1.0, y, st.y));
  float cd = abs(st.x - x);
  float trail = smoothstep(0.23 * r, 0.15 * r * r, cd);
  float trailFront = smoothstep(-0.02, 0.02, st.y - y);
  trail *= trailFront * r * r;

  float y2 = fract(UV.y * 10.0) + (st.y - 0.5);
  float dd = length(st - vec2(x, y2));
  float droplets = smoothstep(0.3, 0.0, dd);
  float m = mainDrop + droplets * r * trailFront;

  return vec2(m, trail);
}

float staticDrops(vec2 uv, float t) {
  uv *= 38.0;
  vec2 id = floor(uv);
  vec2 st = fract(uv) - 0.5;
  vec3 n = hash13(id.x * 107.45 + id.y * 3543.654);
  vec2 p = (n.xy - 0.5) * 0.7;
  float d = length(st - p);
  float fade = saw(0.025, fract(t + n.z));
  return smoothstep(0.3, 0.0, d) * fract(n.z * 10.0) * fade;
}

vec2 drops(vec2 uv, float t, float l0, float l1, float l2) {
  float s = staticDrops(uv, t) * l0;
  vec2 m1 = dropLayer(uv, t) * l1;
  vec2 m2 = dropLayer(uv * 1.85, t * 0.92) * l2;
  float c = smoothstep(0.3, 1.0, s + m1.x + m2.x);
  return vec2(c, max(m1.y * l0, m2.y * l1));
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / uSize;
  // Flip Y so ShaderToy-style +Y-up rain falls cleanly from top to bottom
  vec2 UV = vec2(frag.x - 0.5 * uSize.x, 0.5 * uSize.y - frag.y) / max(uSize.y, 1.0);

  vec2 texUv = uv;
  #ifdef IMPELLER_TARGET_OPENGLES
  texUv.y = 1.0 - texUv.y;
  #endif

  if (uIntensity <= 0.01) {
    vec3 clean = texture(uTexture, clamp(texUv, 0.002, 0.998)).rgb;
    clean *= (1.0 - uDim * 0.7);
    fragColor = vec4(clamp(clean, 0.0, 1.0), 1.0);
    return;
  }

  float t = uTime * 0.22;
  float rainAmount = clamp(uIntensity, 0.0, 1.0);

  float staticAmt = smoothstep(-0.2, 0.9, rainAmount) * 1.6;
  float layer1Amt = smoothstep(0.15, 0.75, rainAmount);
  float layer2Amt = smoothstep(0.0, 0.5, rainAmount);

  vec2 c = drops(UV, t, staticAmt, layer1Amt, layer2Amt);
  vec2 e = vec2(0.0016, 0.0);
  float cx = drops(UV + e, t, staticAmt, layer1Amt, layer2Amt).x;
  float cy = drops(UV + e.yx, t, staticAmt, layer1Amt, layer2Amt).x;
  vec2 n = vec2(cx - c.x, cy - c.x);

  // Subtle refraction inside droplets + soft specular highlight
  vec2 refractedUv = clamp(texUv + n * 0.72, 0.003, 0.997);
  vec3 refracted = texture(uTexture, refractedUv).rgb;

  // Blurred condensation outside trails (5-tap lightweight box average)
  float fogMask = clamp(1.0 - max(c.x * 1.1, c.y * 1.35), 0.0, 1.0);
  vec2 blurStep = vec2(0.0075 * fogMask);
  vec3 foggy = texture(uTexture, clamp(texUv, 0.003, 0.997)).rgb * 0.36;
  foggy += texture(uTexture, clamp(texUv + vec2(blurStep.x, 0.0), 0.003, 0.997)).rgb * 0.16;
  foggy += texture(uTexture, clamp(texUv - vec2(blurStep.x, 0.0), 0.003, 0.997)).rgb * 0.16;
  foggy += texture(uTexture, clamp(texUv + vec2(0.0, blurStep.y), 0.003, 0.997)).rgb * 0.16;
  foggy += texture(uTexture, clamp(texUv - vec2(0.0, blurStep.y), 0.003, 0.997)).rgb * 0.16;

  vec3 col = mix(foggy, refracted, clamp(c.x + c.y * 0.85, 0.0, 1.0));

  // Add subtle cool mist + crisp droplet specular highlight
  col = mix(col, col * 0.88 + vec3(0.04, 0.055, 0.08), fogMask * 0.35 * rainAmount);
  float spec = pow(max(0.0, dot(normalize(vec3(n * 10.0, 1.0)), normalize(vec3(-0.35, -0.55, 0.75)))), 14.0);
  col += vec3(0.78, 0.88, 1.0) * spec * c.x * 0.28;

  // Apply studio backdrop dimming + gentle radial vignette
  float vignette = smoothstep(1.35, 0.35, length((uv - 0.5) * vec2(1.4, 1.0)));
  col *= mix(0.68, 1.0, vignette) * (1.0 - uDim * 0.62);

  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
