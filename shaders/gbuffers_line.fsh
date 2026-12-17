#version 460 core
#define LINE_WRITE
#include "/libs/LineLayer.glsl"
in vec4 stroke;
void main() {
    storeStroke(stroke);
}
