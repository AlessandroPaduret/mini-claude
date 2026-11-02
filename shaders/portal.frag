#version 440
// Portale: sfondo a gradiente radiale + 4 anelli tratteggiati che ruotano.
// Tutto calcolato per pixel dalla GPU; da QML arriva solo l'angolo.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float angle;
    vec2 size;       // larghezza e altezza in pixel logici
};
const float TAU = 6.2831853;
vec4 over(vec4 dst, vec4 src) { return src + dst * (1.0 - src.a); }   // premoltiplicati
void main() {
    vec2 P = (qt_TexCoord0 - 0.5) * size;           // pixel dal centro
    vec2 c = vec2(P.x, P.y * size.x / size.y);      // spazio "circolare" degli anelli
    float R = size.x * 0.5;
    float d = length(c) / R;                        // 0 al centro, 1 sul bordo dell'ellisse
    // gradiente: #0D0221 -> #2A0A5E (0.6) -> rgba(124,77,255,0) (1.0)
    vec4 col;
    vec3 c0 = vec3(13.0, 2.0, 33.0) / 255.0, c1 = vec3(42.0, 10.0, 94.0) / 255.0, c2 = vec3(124.0, 77.0, 255.0) / 255.0;
    if (d < 0.6) col = vec4(mix(c0, c1, d / 0.6), 1.0);
    else { float t = clamp((d - 0.6) / 0.4, 0.0, 1.0); col = vec4(mix(c1, c2, t), 1.0 - t); }
    col.rgb *= col.a;
    if (d > 1.0) col = vec4(0.0);
    vec3 ring[4] = vec3[4](vec3(179.0, 136.0, 255.0), vec3(124.0, 77.0, 255.0), vec3(127.0, 219.0, 255.0), vec3(224.0, 64.0, 251.0));
    float aa = fwidth(length(c));
    for (int i = 0; i < 4; i++) {
        float r = R - 6.0 - float(i) * 12.0;
        float rot = angle * ((i % 2) == 1 ? -1.0 : 1.0) + float(i);
        float th = mod(atan(c.y, c.x) - rot, TAU);
        if (th > 5.2) continue;                      // arco aperto, come nel disegno originale
        if (mod(th * r, 28.0) > 18.0) continue;      // tratteggio 18 px pieno, 10 vuoto
        float cover = 1.0 - smoothstep(1.5 - aa, 1.5 + aa, abs(length(c) - r));
        col = over(col, vec4(ring[i] / 255.0, 1.0) * cover);
    }
    fragColor = col * qt_Opacity;
}
