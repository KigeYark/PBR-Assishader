#version 460 compatibility
uniform sampler2D gtexture;
uniform int renderStage;
in vec2 moonUV;
/* RENDERTARGETS: 1 */
layout(location=0) out vec4 moonColor;
void main() {
    if (renderStage!=MC_RENDER_STAGE_MOON) discard;
    moonColor = texture(gtexture,moonUV);
}
