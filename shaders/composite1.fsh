#version 460 core

#define COMPOSITE_SHADER

#include "/libs/Uniforms.glsl"
#include "/libs/Settings.glsl"
#include "/libs/Utilities.glsl"

vec2 uv = gl_FragCoord.xy * pixelSize;

/* RENDERTARGETS: 5 */
layout(location = 0) out vec4 glow;
void main() {
    vec2 dy = vec2(0.0, pixelSize.y);
    glow = (showAlbedoPreview() || SHOW_SPECULAR == 1) ? vec4(0) : boxBlurDirectionalColored(colortex5, uv, dy, GLOWING_BLUR_RADIUS);
}
