#version 440
// V10: Liquid Glass (Skin.qml): a clear pane that bends what lies behind it at its rim, with light on its edge. Nothing in it moves:
// it is worked out again only when the pane moves or the wallpaper changes.
// Build: qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o glass.frag.qsb glass.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float w;            // the pane, in pixels
    float h;
    float r;            // how round its corners are
    float sx;           // where it lies on the picture (0 .. 1)
    float sy;
    float sw;
    float sh;
    float pic;          // 1: the picture behind it is known (a widget on the wallpaper), 0: the window manager blurs there
    float lit;          // how strong the light on the rim is
    vec4 tint;
};
layout(binding = 1) uniform sampler2D source;

vec3 look(vec2 p) { return texture(source, clamp(vec2(sx + p.x / w * sw, sy + p.y / h * sh), 0.0, 1.0)).rgb; }

void main() {
    vec2 size = vec2(w, h), at = qt_TexCoord0 * size, p = at - size * 0.5;
    float rr = min(r, min(w, h) * 0.5);
    vec2 q = abs(p) - (size * 0.5 - rr);
    float d = -(length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - rr);      // how far inside the edge
    float m = clamp(d + 0.5, 0.0, 1.0);
    vec2 s = vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
    vec2 n = (q.x > 0.0 && q.y > 0.0) ? s * normalize(q + vec2(0.0001)) : (q.x > q.y ? vec2(s.x, 0.0) : vec2(0.0, s.y));
    float b = clamp(min(w, h) * 0.24, 6.0, 30.0);
    float t = clamp(1.0 - d / b, 0.0, 1.0);
    float bend = t * t * t * b * 1.25;
    vec3 c = vec3(0.0);
    if (pic > 0.5) {
        vec2 o = at - n * bend;
        float sp = 1.6 + 2.2 * t;
        c = look(o) * 0.36 + (look(o + vec2(sp, sp * 0.4)) + look(o + vec2(-sp * 0.4, sp)) + look(o - vec2(sp, sp * 0.4)) + look(o - vec2(-sp * 0.4, sp))) * 0.16;
        // the colors part a little where it bends most
        if (t > 0.02) { c.r = mix(c.r, look(o - n * bend * 0.16).r, 0.6); c.b = mix(c.b, look(o + n * bend * 0.16).b, 0.6); }
        c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 1.14);
    }
    float a = pic > 0.5 ? 1.0 : tint.a;
    c = pic > 0.5 ? mix(c, tint.rgb, tint.a) : tint.rgb * tint.a;
    float l = dot(n, vec2(-0.6, -0.8));
    float line = smoothstep(1.9, 0.4, d) * (0.20 + 0.72 * max(l, 0.0) + 0.42 * max(-l, 0.0));
    float glow = exp(-max(d, 0.0) / 7.0) * (0.05 + 0.13 * max(l, 0.0) + 0.06 * max(-l, 0.0)) + pow(1.0 - qt_TexCoord0.y, 3.0) * 0.045;
    float add = clamp((line + glow) * lit, 0.0, 1.0);
    c = c + (vec3(1.0) - c) * add;
    a = a + (1.0 - a) * add;
    fragColor = vec4(min(c, vec3(a)) * m, a * m) * qt_Opacity;
}
