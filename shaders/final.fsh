#version 460 core

#define FINAL_SHADER

#include "/libs/Uniforms.glsl"
#include "/libs/Settings.glsl"
#include "/libs/Utilities.glsl"

vec2 uv = gl_FragCoord.xy * pixelSize;


#ifdef F1_SHOW_ATLAS
#if TXAO != 4
#define ATLAS_COMPOSITE
#endif
#endif
#ifdef ATLAS_COMPOSITE
#include "/libs/AtlasPreview.glsl"
#else
#include "/libs/FinishedScene.glsl"
#endif
out vec4 fragColor;
void main() {
#ifdef ATLAS_COMPOSITE
    fragColor = vec4(texelFetch(colortex1,ivec2(gl_FragCoord.xy),0).rgb,1.0);
    if (hideGUI) drawAtlasPreview(fragColor,showAlbedoPreview());
#else
    fragColor = vec4(finishedScene(),1.0);
#endif
}
