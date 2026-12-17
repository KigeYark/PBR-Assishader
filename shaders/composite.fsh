#version 460 core

#define COMPOSITE_SHADER

#include "/libs/Uniforms.glsl"
#include "/libs/Settings.glsl"
#include "/libs/Utilities.glsl"

/* RENDERTARGETS: 2,5 */
layout(location=0) out vec4 backdrop;
layout(location=1) out vec4 glow;
void main() {
    vec2 uv = gl_FragCoord.xy * pixelSize;
    vec2 dx = vec2(pixelSize.x,0);
    backdrop = vec4(0,0,0,texelFetch(colortex5,ivec2(gl_FragCoord.xy),0).r);
    glow = (showAlbedoPreview() || SHOW_SPECULAR == 1) ? vec4(0) : boxBlurDirectionalColored(colortex5,uv,dx,GLOWING_BLUR_RADIUS);
}
