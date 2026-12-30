#version 330 compatibility
#define OVERWORLD_SHADER
void main() {
    gl_Position = ftransform();
}
