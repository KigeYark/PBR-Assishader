#version 460 core
in vec3 vaPosition;
in vec3 vaNormal;
in vec4 vaColor;
layout(location=3) in float lineWidth;
uniform mat4 modelViewMatrix;
uniform mat4 projectionMatrix;
uniform float viewWidth;
uniform float viewHeight;
out vec4 stroke;
void main() {
    // The line format stores the segment direction in the normal attribute.
    vec2 size = vec2(viewWidth,viewHeight);
    vec4 start = modelViewMatrix * vec4(vaPosition,1.0);
    vec4 delta = modelViewMatrix * vec4(vaNormal,0.0);
    start.xyz *= 255.0/256.0;
    delta.xyz *= 255.0/256.0;
    vec4 a = projectionMatrix * start;
    vec4 d = projectionMatrix * delta;
    vec2 axis = (d.xy*a.w-a.xy*d.w)*size;
    vec2 offset = vec2(-axis.y,axis.x)/max(length(axis),1e-8);
    if (offset.x<0.0) offset = -offset;
    float side = (gl_VertexID & 1)==0 ? 1.0 : -1.0;
    gl_Position = a;
    gl_Position.xy += side*offset*lineWidth*a.w/size;
    stroke = vaColor;
}
