#version 460 compatibility
out vec2 moonUV;
void main() {
    gl_Position = ftransform();
    moonUV = (gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
}
