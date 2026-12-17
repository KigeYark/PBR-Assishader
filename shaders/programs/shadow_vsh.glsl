#define GBUFFER_SHADER
#include "/libs/Uniforms.glsl"
#include "/libs/Attributes.glsl"
#include "/libs/Settings.glsl"
#include "/libs/Dome.glsl"
out vec3 shadowNdc;
out vec2 uv;
out float opacity;
void main() {
    uv = (textureMatrix * vec4(vaUV0,0.0,1.0)).xy;
    opacity = vaColor.a;
    gl_Position = projectionMatrix * modelViewMatrix * vec4(vaPosition + chunkOffset,1.0);
    shadowNdc = gl_Position.xyz / gl_Position.w;
    gl_Position.xy = shadowSquareWarp(shadowNdc.xy, float(SHADOW_CENTRAL_WEIGHT) * 1e-2) * gl_Position.w;
}
