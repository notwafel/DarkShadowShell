#version 440
// V9.1.2: how you come back to the desktop after the lock screen (Arrive.qml): your wallpaper opens like a flower from the
// middle, a soft ring of your color runs along its edge, and the desktop is behind it.
// Build: qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o arrive.frag.qsb arrive.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;            // 0 .. 1
    float asp;          // width / height
    vec2 sc;            // the picture cropped to fill the screen
    vec4 glow;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 d = vec2((uv.x - 0.5) * asp, uv.y - 0.5);
    float r = length(d), a = atan(d.y, d.x), far = length(vec2(asp, 1.0)) * 0.5;
    float k = t * t * (3.0 - 2.0 * t); k = mix(k, 1.0 - pow(1.0 - t, 2.4), 0.55);
    // nine petals that turn a little while they open, and get calm
    float petal = 1.0 + 0.075 * cos(9.0 * a + t * 2.6) * (1.0 - 0.6 * t);
    float e = k * far * 1.22 * petal;
    float dist = r - e;
    float px = 0.0025;
    float m = smoothstep(-px, px, dist) * step(0.0001, 1.0 - t);
    // glass at the edge: the picture bends there, and it comes a little closer all over
    vec2 dir = r > 0.0001 ? d / r : vec2(0.0);
    float near = exp(-max(dist, 0.0) * 13.0) * smoothstep(0.0, 0.08, t);
    vec2 q = 0.5 + (uv - 0.5) * (1.0 - 0.05 * k) - dir * near * 0.045 / vec2(asp, 1.0);
    vec3 col = texture(source, 0.5 + (clamp(q, 0.0, 1.0) - 0.5) * sc).rgb;
    float live = smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.72, 1.0, t));
    // V10: what opens is a pane of frosted glass: brighter than the blur around it, bent at its rim, with light on its upper left.
    // The desktop gets clear from the middle of it, a little later
    float u = clamp((t - 0.24) / 0.76, 0.0, 1.0); u = mix(u * u * (3.0 - 2.0 * u), 1.0 - pow(1.0 - u, 2.4), 0.35);
    float frost = smoothstep(-0.30, 0.02, r - u * far * 1.5 * petal) * (1.0 - m);
    float lip = exp(-max(-dist, 0.0) * 16.0);
    vec2 w = 0.5 + (uv - 0.5) * 0.86 + dir * lip * 0.07 / vec2(asp, 1.0);
    vec3 pane = texture(source, 0.5 + (clamp(w, 0.0, 1.0) - 0.5) * sc).rgb;
    pane = mix(min(pane * 1.55 + 0.03, vec3(1.0)), vec3(1.0), 0.10 + 0.10 * lip);
    pane += glow.rgb * 0.05 + vec3(0.16) * lip * max(0.0, dot(dir, vec2(-0.6, -0.8)));
    float rim = exp(-abs(dist) * 110.0) * 0.85 + exp(-abs(dist + 0.03) * 60.0) * 0.18;
    vec3 gl = mix(vec3(1.0), glow.rgb, 0.45);
    float al = clamp(rim * live, 0.0, 1.0) * (1.0 - m);
    vec3 o = mix(col, gl, clamp(exp(-max(dist, 0.0) * 26.0) * 0.35 * live, 0.0, 1.0)) * m + min(pane, vec3(1.0)) * frost * (1.0 - al) + gl * al;
    fragColor = vec4(o, clamp(m + frost * (1.0 - al) + al, 0.0, 1.0)) * qt_Opacity;
}
