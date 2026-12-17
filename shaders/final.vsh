#version 460 core

#include "/libs/Attributes.glsl"

void main() {
    gl_Position = vec4(vaPosition.xy * 2.0 - 1.0, vec2(0.0));
}
