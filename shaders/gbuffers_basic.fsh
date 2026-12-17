#version 460 core
#include "/libs/Uniforms.glsl"
#include "/libs/Settings.glsl"
#include "/libs/Utilities.glsl"
#define LINE_WRITE
#include "/libs/LineLayer.glsl"
in vec4 tint;
in vec3 viewPos;
/* RENDERTARGETS: 0,1,2,3,4,5,9 */
in vec2 lmcoord;
layout(location=6) out vec2 lightUV;
layout(location=0) out vec4 normalsOut;
layout(location=1) out vec4 albedoOut;
layout(location=2) out vec4 specOut;
layout(location=3) out vec2 uvOut;
layout(location=4) out vec4 boundsOut;
layout(location=5) out vec4 warningOut;
void main() {
    if (renderStage==MC_RENDER_STAGE_DEBUG || renderStage==MC_RENDER_STAGE_OUTLINE)
        storeStroke(tint);
    // Untextured world geometry (leashes) has color but no tangent frame.
    if (tint.a<=0.0) discard;
    vec3 n = normalize(cross(dFdx(viewPos),dFdy(viewPos)));
    lightUV = lmcoord;
    normalsOut = encodeNormal(n).xyxy;
    albedoOut = vec4(srgbToLinear(tint.rgb),1.0);
    specOut = vec4(0.0,0.04,0.0,0.0);
    uvOut = vec2(-1.0,1.0);
    boundsOut = vec4(0);
    warningOut = vec4(0);
}
