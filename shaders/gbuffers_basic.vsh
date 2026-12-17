#version 460 core
#include "/libs/Uniforms.glsl"
#include "/libs/Attributes.glsl"
#include "/libs/Settings.glsl"
#include "/libs/Utilities.glsl"
out vec2 lmcoord;
out vec4 tint;
out vec3 viewPos;
void main() {
    viewPos = (modelViewMatrix*vec4(vaPosition,1.0)).xyz;
    gl_Position = projectionMatrix*vec4(viewPos,1.0);
    lmcoord = lightmapUV(ivec2(vaUV2));
    tint = vaColor;
}
