#version 460 core

#define COMPOSITE_SHADER

#include "/libs/Uniforms.glsl"
#include "/libs/Settings.glsl"
#include "/libs/Utilities.glsl"

vec2 uv = gl_FragCoord.xy * pixelSize;


#include "/libs/FinishedScene.glsl"
/* RENDERTARGETS: 1 */
layout(location=0) out vec4 scene;
void main() {
    scene = vec4(finishedScene(),1.0);
}
