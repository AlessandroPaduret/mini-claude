#version 440
// "static" del jumpscare: blocchi grigi casuali, calcolati interamente dalla GPU.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float seed;      // cambia a ogni frame
    vec2 cells;      // numero di blocchi in orizzontale e verticale
};
float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}
void main() {
    vec2 cell = floor(qt_TexCoord0 * cells);
    float g = hash(cell + vec2(seed * 17.0, seed * 31.0));
    fragColor = vec4(vec3(g), 1.0) * qt_Opacity;
}
