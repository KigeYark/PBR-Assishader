#version 460 core

#define COMPOSITE_SHADER

#include "/libs/Uniforms.glsl"
#include "/libs/Settings.glsl"
#include "/libs/Utilities.glsl"

vec2 uv = gl_FragCoord.xy * pixelSize;


/* RENDERTARGETS: 2 */
layout(location=0) out vec4 horizontal;
void main() {
    horizontal = vec4(0);
    if (hideGUI)
        horizontal = boxBlurDirectionalColored(colortex1,uv,vec2(pixelSize.x,0),ATLAS_BLUR_RADIUS)
                   / float(ATLAS_BLUR_RADIUS);
}
