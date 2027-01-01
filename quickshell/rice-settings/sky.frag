#version 440
// What moves over your wallpaper (Sky.qml: Settings > Wallpaper > Over your wallpaper, and the stars of Settings itself): shooting
// stars, rain, a storm, snow, petals, fireflies, fireworks. Everything is one picture that the graphics card works out from the time: no
// items, no pictures, no memory. Clear where nothing is, so the wallpaper shows.
// Build: qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o sky.frag.qsb sky.frag   (then copy both to rice-settings)
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;            // seconds
    float style;        // 0 stars, 1 rain, 2 storm, 3 snow, 4 petals, 5 fireflies, 6 fireworks
    float asp;          // width / height
    float px;           // one pixel, as a part of the height
    float amount;       // 0 .. 1: how much
    float low;          // stars: 1 = also at the bottom, 0 = they fade above the ground
    vec2 look;          // where the pointer is, -1 .. 1: near things move a little more than far ones
    vec4 glow;          // your theme's color
    float fall;         // stars: how strong the shooting ones are (0: only the sky)
    float near;         // 1: a whole screen; less: a piece of it, larger (the small previews)
    // the shooting stars and the rockets in the air: three numbers of chance and the seconds since each began (less than 0: none).
    // Sky.qml works them out once for a picture; here it was done again for every pixel
    vec4 a0; vec4 a1; vec4 a2; vec4 a3; vec4 a4; vec4 a5;
};
vec4 lane(int i) { return i == 0 ? a0 : i == 1 ? a1 : i == 2 ? a2 : i == 3 ? a3 : i == 4 ? a4 : a5; }

const float TAU = 6.2831853;
float h1(float n) { return fract(sin(n * 127.1 + 11.7) * 43758.5453); }
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec2 h22(vec2 p) { float n = h2(p); return vec2(n, h2(p + n + 17.3)); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }

// light (added to what is below) and matter (covers it), kept apart
vec3 light = vec3(0.0);
vec4 solid = vec4(0.0);
void put(vec3 c, float a) { a = clamp(a, 0.0, 1.0); solid = vec4(c * a, a) + solid * (1.0 - a); }

// ---------- stars ----------
void stars(vec2 p, vec2 uv) {
    float sky = mix(smoothstep(0.98, 0.35, uv.y), 1.0, low);
    // a band of dust across the sky, very faint, in your color
    vec2 b = rot(-0.5) * (p - vec2(asp * 0.5, 0.42));
    float band = exp(-b.y * b.y * 9.0); if (band > 0.02) band *= 0.25 + 0.75 * noise(b * 4.0 + vec2(t * 0.006, 0.0));
    light += mix(glow.rgb, vec3(0.75, 0.8, 1.0), 0.35) * band * 0.085 * sky;
    for (int l = 0; l < 3; l++) {
        float fl = float(l);
        float n = mix(34.0, 11.0, fl * 0.5);                               // small and many, then few and bright
        vec2 q = (p + look * 0.004 * (fl + 1.0) + vec2(t * 0.0006 * (fl + 1.0), 0.0)) * n;
        vec2 id = floor(q), f = fract(q) - 0.5;
        float pick = h2(id * 1.9 + fl * 3.0);
        if (pick > 0.19 + 0.48 * amount) continue;                         // no star here, however many there may be
        vec2 r = h22(id + fl * 31.0), d = (f - (r - 0.5) * 0.7) / n;       // from the star, in parts of the height
        float dist = length(d);
        if (dist > (l == 2 ? 0.034 : l == 1 ? 0.012 : 0.004) + px * 2.0) continue;      // too far away to be seen
        // they gather in groups and in the band, and leave dark places
        float many = (0.10 + 0.26 * amount) * (0.15 + 1.7 * pow(noise(id * (0.11 + 0.10 * fl) + fl * 9.0), 1.5)) + band * 0.16;
        if (pick > many) continue;
        float s = h2(id + 7.7 + fl); s *= s; float tw = 0.62 + 0.38 * sin(t * (0.7 + 2.2 * s) + s * 40.0);
        float rad = max(px * 0.75, (0.0007 + 0.0011 * s) * (0.7 + fl * 0.45));
        float core = smoothstep(rad + px * 0.8, rad - px * 0.3, dist);
        float halo = rad * rad / (dist * dist + rad * rad * 1.5) * 0.35 * step(1.0, fl) * (l == 2 ? fall : 1.0);
        // The bright rays and their glow fade before the sky clock stops.
        float ray = 0.0;
        if (l == 2 && fall > 0.004) { vec2 a = abs(d); ray = (exp(-a.x * 900.0) * exp(-a.y * 130.0) + exp(-a.y * 900.0) * exp(-a.x * 130.0)) * 0.55 * s * tw * fall; }
        vec3 col = mix(vec3(0.72, 0.82, 1.0), vec3(1.0, 0.88, 0.72), step(0.66, r.y));
        light += mix(col, glow.rgb, 0.16) * (core * (0.28 + 0.72 * s) + halo * (0.4 + s) + ray) * tw * sky;
    }
    if (fall < 0.004) return;
    // the shooting stars: each lane sends one now and then, all from about the same part of the sky
    for (int i = 0; i < 4; i++) {
        vec4 la = lane(i);
        bool sample_ = near < 0.9 && i == 3;                               // a preview: always the same one, every four seconds
        if (la.w < 0.0 && !sample_) continue;
        float r0 = la.x, r1 = la.y, r2 = la.z, k = la.w, n = r0 * 97.0 + r1 * 31.0;
        if (sample_) { k = mod(t, 4.0); r0 = 0.7; r1 = 0.5; r2 = 0.9; }
        bool big = r2 > 0.78;                                             // a bright one, now and then
        float life = big ? 1.9 : 0.75 + 0.55 * r1;
        if (k > life + 0.9) continue;
        float ang = 2.55 + (r1 - 0.5) * 0.34;                             // down to the left
        vec2 dir = vec2(cos(ang), sin(ang));
        vec2 from = vec2(asp * (0.22 + 0.92 * fract(r0 * 13.7 + r2 * 5.3)), -0.04 + 0.40 * r1 * fract(r2 * 11.9 + r0));
        float reach = (big ? 1.05 : 0.45 + 0.4 * r0);
        if (sample_) { from = vec2(asp * near * 0.86, -0.01); reach = asp * near * 0.72; }
        float u = clamp(k / life, 0.0, 1.0), go = 1.0 - pow(1.0 - u, 1.35);
        vec2 head = from + dir * reach * go;
        float len = reach * (big ? 0.62 : 0.5) * smoothstep(0.0, 0.35, u) * (1.0 - 0.55 * smoothstep(0.55, 1.0, u)) + 0.001;
        float on = smoothstep(0.0, 0.10, u) * (1.0 - smoothstep(0.72, 1.0, u)) * fall;
        vec2 d = p - head;
        float a = dot(d, -dir), side = dot(d, vec2(-dir.y, dir.x));
        float w = big ? 0.0034 : 0.0019;
        // the trail: a thin hot line that widens a little and cools down into your color
        if (a > -0.02 && a < reach) {
            float x = clamp(a / len, 0.0, 1.0);
            float ww = max(px * 0.8, w * pow(1.0 - x, 0.8));
            float line = exp(-side * side / (ww * ww)) * pow(1.0 - x, 1.7) * step(0.0, a) * step(a, len);
            float soft = exp(-abs(side) / (w * 5.0)) * pow(1.0 - x, 2.2) * step(0.0, a) * step(a, len) * 0.26;
            vec3 cool = mix(vec3(1.0), mix(glow.rgb * glow.rgb, vec3(0.45, 0.72, 1.0), 0.25) * 1.15, smoothstep(0.0, 0.34, x));
            light += cool * (line * 1.15 + soft) * on;
            // dust that stays behind for a moment and drifts
            if (big || r0 > 0.55) {
                float cell = floor(a * 95.0), rr = h1(cell + n * 3.0);
                vec2 sp = vec2((cell + 0.5) / 95.0, (rr - 0.5) * 0.014 * (0.3 + x * 1.6));
                float sd = length(vec2(a, side) - sp);
                light += cool * smoothstep(px * 1.9, 0.0, sd) * step(0.45, rr) * step(a, len) * step(0.0, a) * (1.0 - x) * (0.55 + 0.45 * sin(t * 24.0 + rr * 50.0)) * on;
            }
        }
        // the head
        float hd = length(d * vec2(1.0));
        float hr = w * 1.25;
        light += (vec3(1.0) * hr * hr / (hd * hd + hr * hr * 0.6) * 0.9 + mix(glow.rgb, vec3(1.0), 0.4) * exp(-hd * (big ? 42.0 : 90.0)) * (big ? 0.42 : 0.24)) * on;
        // a big one breaks up at the end: a soft flash and a few pieces that go on
        if (big) {
            float e = clamp((k - life * 0.74) / 0.9, 0.0, 1.0);
            if (e > 0.0 && e < 1.0) {
                vec2 at = from + dir * reach * (1.0 - pow(0.26, 1.35));
                light += mix(vec3(1.0, 0.95, 0.85), glow.rgb, 0.45) * exp(-length(p - at) * mix(16.0, 7.0, e)) * 0.55 * pow(1.0 - e, 3.0) * fall;
                for (int j = 0; j < 6; j++) {
                    float r = h1(float(j) * 9.1 + n);
                    vec2 v = rot((r - 0.5) * 0.9) * dir * (0.10 + 0.22 * r);
                    vec2 q = p - (at + v * (1.0 - pow(1.0 - e, 2.0)) + vec2(0.0, 0.05 * e * e));
                    light += mix(vec3(1.0, 0.9, 0.75), glow.rgb, e) * exp(-dot(q, q) / (px * px * 3.2)) * pow(1.0 - e, 1.4) * fall;
                }
            }
        }
    }
}

// ---------- rain ----------
void rain(vec2 p, vec2 uv, float hard) {
    float slant = 0.10 + 0.07 * hard + 0.02 * sin(t * 0.21);
    for (int l = 0; l < 5; l++) {
        float fl = float(l) / 4.0;                                       // 0 far, 1 near
        float n = mix(120.0, 26.0, fl) * mix(0.75, 1.2, amount);
        vec2 q = p + look * 0.01 * fl; q.x += q.y * slant + 7.0 * fl;
        float col = floor(q.x * n), r = h1(col + fl * 91.0), r2 = h1(col * 1.7 + fl * 13.0);
        float sp = mix(1.15, 2.7, fl) * (0.85 + 0.3 * r2) * (1.0 + 0.25 * hard);
        float per = mix(0.55, 1.25, r2);                                  // one drop every so much height
        float y = (q.y - t * sp) / per + r * 13.0, id = floor(y);
        float have = step(h2(vec2(col, id + fl * 7.0)), 0.30 + 0.5 * amount + 0.15 * hard);
        float len = mix(0.07, 0.20, fl) * (0.8 + 0.5 * hard) / per;
        float f = fract(y);
        float s = smoothstep(1.0 - len, 1.0, f) * smoothstep(1.0, 0.994, f);           // thin at the top, bright at the drop
        float x = (fract(q.x * n) - 0.5 - (r - 0.5) * 0.5) / n;
        float w = mix(0.00075, 0.0016, fl); w = max(w, px * 0.6);
        float a = s * exp(-x * x / (w * w)) * have * mix(0.20, 0.50, fl);
        light += mix(vec3(0.78, 0.86, 0.95), glow.rgb, 0.10) * a;
    }
    // where it lands: small rings low on the screen
    float ground = 0.84;
    if (uv.y > ground - 0.02) {
        for (int l = 0; l < 2; l++) {
            float n = l == 0 ? 15.0 : 24.0;
            vec2 q = vec2(p.x * n, (uv.y - ground) * n * 3.2);
            vec2 id = floor(q); float r = h2(id + float(l) * 5.0);
            float k = fract(t * (0.9 + 0.6 * r) + r * 9.0), n2 = floor(t * (0.9 + 0.6 * r) + r * 9.0);
            vec2 c = 0.5 + (h22(id + n2) - 0.5) * 0.35;
            float d = length((fract(q) - c) * vec2(1.0, 1.0)), ring = k * 0.34;
            float a = smoothstep(0.035, 0.0, abs(d - ring)) * (1.0 - k) * (1.0 - k) * step(h2(id + n2 * 1.3), 0.25 + 0.6 * amount);
            light += vec3(0.8, 0.88, 0.96) * a * 0.32 * smoothstep(ground, ground + 0.05, uv.y);
        }
    }
    // the air is a little wet
    put(vec3(0.55, 0.62, 0.70), 0.05 * (0.5 + amount) * (0.6 + 0.4 * noise(p * 2.0 + vec2(t * 0.05, 0.0))) * (0.6 + hard));
}

// far lightning behind the clouds: slow and soft, never a flicker
void storm(vec2 p, vec2 uv) {
    float every = 13.0, n = floor(t / every), k = fract(t / every) * every - 2.0 - 7.0 * h1(n);
    if (k > 0.0 && k < 2.6) {
        float f = smoothstep(0.0, 0.16, k) * exp(-k * 1.9);
        vec2 c = vec2(asp * (0.15 + 0.7 * h1(n + 3.0)), -0.05);
        float cloud = 0.45 + 0.75 * noise(p * 2.6 + n) * noise(p * 6.0 - n);
        light += vec3(0.74, 0.80, 1.0) * f * cloud * exp(-length((p - c) * vec2(0.8, 1.35)) * 1.7) * 0.62;
        // the bolt itself, for a moment
        float y = uv.y, end = 0.35 + 0.35 * h1(n + 8.0);
        if (y < end) {
            float path = c.x + (noise(vec2(y * 7.0, n * 3.1)) - 0.5) * 0.30 + (noise(vec2(y * 31.0, n)) - 0.5) * 0.045;
            float d = abs(p.x - path), b = smoothstep(0.0, 0.10, k) * exp(-k * 4.2) * smoothstep(end, end * 0.6, y);
            light += vec3(0.86, 0.90, 1.0) * (exp(-d / (px * 1.3)) * 0.95 + exp(-d * 55.0) * 0.28) * b;
        }
    }
}

// ---------- snow ----------
void snow(vec2 p) {
    float wind = 0.05 * sin(t * 0.13) + 0.03;
    for (int l = 0; l < 7; l++) {
        float fl = float(l) / 6.0;
        float n = mix(24.0, 3.6, pow(fl, 0.75));
        vec2 q = p + look * 0.018 * fl;
        q.y -= t * mix(0.035, 0.115, fl); q.x -= t * wind * mix(0.4, 1.2, fl) + 0.6 * fl;
        q *= n;
        float col = floor(q.x); q.y += h1(col + fl * 40.0) * 9.0;
        vec2 id = vec2(col, floor(q.y)), f = fract(q) - 0.5;
        if (h2(id * 1.3 + fl) > 0.28 + 0.62 * amount) continue;
        vec2 r = h22(id + fl * 57.0);
        vec2 c = (r - 0.5) * 0.45; c.x += 0.16 * sin(t * (0.5 + r.y) + r.x * 40.0);
        float d = length(f - c) / n;
        float rad = mix(0.0011, 0.0062, pow(fl, 1.6)) * (0.65 + 0.7 * r.y);
        // near ones are out of focus: big, soft, see-through
        float blur = mix(px * 0.9, rad * 1.15, smoothstep(0.55, 1.0, fl));
        float a = smoothstep(rad + blur, max(0.0, rad - blur), d) * mix(0.92, 0.42, smoothstep(0.55, 1.0, fl)) * (0.7 + 0.3 * r.x);
        put(vec3(1.0), a);
    }
}

// ---------- petals ----------
void petals(vec2 p) {
    for (int l = 0; l < 5; l++) {
        float fl = float(l) / 4.0, n = mix(9.0, 3.2, fl);
        vec2 q = p + look * 0.018 * fl;
        q.y -= t * mix(0.045, 0.105, fl); q.x += t * mix(0.03, 0.07, fl) + 0.35 * sin(t * 0.17 + fl * 3.0) * 0.2;
        q *= n;
        float col = floor(q.x); q.y += h1(col + fl * 23.0) * 7.0;
        vec2 id = vec2(col, floor(q.y)), f = fract(q) - 0.5;
        if (h2(id * 1.7 + fl * 3.0) > 0.22 + 0.5 * amount) continue;
        vec2 r = h22(id + fl * 77.0);
        vec2 c = (r - 0.5) * 0.4; c.x += 0.17 * sin(t * (0.6 + 0.6 * r.y) + r.x * 30.0);
        float turn = t * (0.5 + r.x) * (r.y > 0.5 ? 1.0 : -1.0) + r.x * 20.0;
        vec2 d = rot(turn) * (f - c) / n;
        float flip = cos(t * (0.9 + 1.1 * r.y) + r.y * 30.0);                       // it tumbles: seen from the side it is thin
        float size = mix(0.0085, 0.0185, fl) * (0.75 + 0.5 * r.x);
        d /= size; d.y /= max(0.22, abs(flip));
        // a petal: narrow where it grew, wide with a small notch at the other end
        float along = clamp((d.x + 1.0) * 0.5, 0.0, 1.0);
        float half_ = 0.72 * pow(along, 0.62) * sqrt(max(0.0, 1.0 - pow(along, 5.0)));
        float notch = smoothstep(0.0, 0.34, abs(d.y) + (1.0 - along) * 2.6);
        float soft = (mix(1.4, 3.4, fl * fl) * px) / size;
        float a = smoothstep(soft, -soft, abs(d.y) - half_) * step(-1.0, d.x) * step(d.x, 1.02) * smoothstep(0.35, 0.75, notch);
        vec3 pink = mix(vec3(1.0, 0.80, 0.87), vec3(0.98, 0.62, 0.75), (1.0 - along) * 0.9);
        pink *= flip > 0.0 ? 1.0 : 0.88;
        pink += 0.10 * exp(-abs(d.y) * 9.0) * along;
        put(pink, a * mix(0.95, 0.82, fl));
    }
}

// ---------- fireflies ----------
void flies(vec2 p) {
    // each lives in a room of its own and wanders about in it, in three depths: a pixel only looks at the ones in its rooms
    for (int l = 0; l < 3; l++) {
        float fl = float(l), n = mix(7.0, 3.4, fl * 0.5);
        vec2 q = p * n + vec2(t * 0.03 * (fl - 1.0) + fl * 3.7, fl * 1.9);
        vec2 id = floor(q), f = fract(q) - 0.5;
        float pick = h2(id + fl * 21.0);
        if (pick > 0.16 + 0.62 * amount) continue;
        vec2 r = h22(id + fl * 57.0);
        float a = t * (0.17 + 0.22 * r.x) + r.y * 40.0;
        vec2 c = vec2(0.21 * sin(a) + 0.05 * sin(a * 2.7 + 1.0), 0.17 * cos(a * 0.83 + r.x * 9.0) + 0.05 * sin(a * 3.1));
        float dq = length(f - c), d = dq / n, on = 0.5 + 0.5 * sin(t * (0.55 + 0.75 * r.x) + r.y * 31.0); on *= on;
        float rad = mix(0.0013, 0.0030, fl * 0.5) * (0.8 + 0.4 * r.y), room = smoothstep(0.30, 0.05, dq);
        float low_ = smoothstep(0.12 * near, 0.45 * near, p.y);                       // near the ground, not in the sky
        vec3 col = mix(vec3(0.86, 1.0, 0.42), mix(vec3(1.0, 0.82, 0.38), glow.rgb, 0.25), r.y);
        light += col * (smoothstep(rad + px, rad * 0.3, d) * 1.1 + (exp(-d * mix(95.0, 52.0, fl * 0.5)) * 0.42 + exp(-d * 22.0) * 0.07) * room) * on * low_;
    }
}

// ---------- fireworks ----------
vec3 tint(float h) {                                                      // mostly your color, and gold, white and its neighbours
    vec3 c = glow.rgb;
    if (h < 0.38) return mix(c, vec3(1.0), 0.12);
    if (h < 0.56) return vec3(1.0, 0.80, 0.42);
    if (h < 0.70) return mix(c.gbr, vec3(1.0), 0.15);
    if (h < 0.86) return mix(c.brg, vec3(1.0), 0.15);
    return vec3(0.96, 0.97, 1.0);
}
void works(vec2 p, vec2 uv) {
    for (int i = 0; i < 6; i++) {
        vec4 la = lane(i);
        if (la.w < 0.0) continue;
        float r0 = la.x, r1 = la.y, r2 = la.z, k = la.w, r3 = fract(r0 * 7.13 + r1 * 3.71 + r2 * 5.37), n = r0 * 97.0 + r1 * 31.0;
        vec2 at = vec2(asp * near * (0.10 + 0.80 * r0), near * (0.13 + 0.33 * r1));
        float rise = 0.85, big = (0.21 + 0.20 * r2) * mix(1.0, near, 0.75);
        vec3 col = tint(r3), col2 = tint(fract(r3 * 9.7 + 0.31));
        if (k < rise) {                                                   // the rocket goes up, slower and slower
            float u = k / rise, up = 1.0 - (1.0 - u) * (1.0 - u);
            float y = mix(near * 1.04, at.y, up), sway = at.x + 0.012 * near * sin(u * 9.0 + r0 * 20.0) * (1.0 - u);
            vec2 d = p - vec2(sway, y);
            float tail = step(0.0, d.y) * exp(-d.y / (0.085 * near * (1.1 - u))) * exp(-abs(d.x) / max(px * 1.1, 0.0016 * near));
            light += (vec3(1.0, 0.85, 0.6) * tail * 0.75 + vec3(1.0) * exp(-dot(d, d) / (px * px * 3.5))) * (1.0 - smoothstep(0.9, 1.0, u) * 0.6);
            continue;
        }
        float v = k - rise, life = 2.0 + 0.4 * r2, u = v / life;
        if (u >= 1.0) continue;
        vec2 d = p - at; d.y -= 0.055 * near * v * v;                    // all of it sinks
        float R = big * (1.0 - exp(-v * 2.7)), r = length(d);
        // the flash lights up the sky around it
        light += mix(vec3(1.0), col, 0.6) * exp(-r / (0.22 * near)) * 0.50 * exp(-v * 7.0);
        light += col * exp(-r / (0.30 * near)) * 0.11 * (1.0 - u);
        if (r > big * 1.12) continue;
        float a = atan(d.y, d.x) / TAU + 0.5, fade = pow(1.0 - u, 1.25);
        bool willow = r1 > 0.72, two = r2 > 0.5;
        // three shells of sparks: each point only looks at the spark next to it, so a hundred cost as much as one
        for (int s = 0; s < 3; s++) {
            float fs = float(s), count = floor(mix(46.0, 20.0, fs * 0.5)), shell = 1.0 - 0.30 * fs;
            float g = a * count + fs * 0.37 + r0, id = floor(g), j = h2(vec2(id, n + fs * 3.0));
            float ang = (id + 0.5 + (j - 0.5) * 0.55 - fs * 0.37 - r0) / count;
            float far_ = R * shell * (0.86 + 0.24 * h1(j * 17.0));
            float side = (a - ang) * TAU * r;                              // across the way it flies
            float back = far_ - r;                                         // behind the spark
            float w = max(px * 0.95, 0.0023 * near);
            float len = big * (willow ? 0.75 : 0.42) * (1.0 - exp(-v * 3.2)) * (1.0 - 0.55 * u) + 0.002;
            float trail = exp(-side * side / (w * w)) * step(0.0, back) * exp(-back / len * 2.4) * (willow ? 0.80 : 0.62);
            float head = exp(-(side * side + back * back) / (w * w * 5.5)) * 1.5 + exp(-sqrt(side * side + back * back) / (0.011 * near)) * 0.35;
            // at the end they crackle
            float tw = mix(1.0, step(0.35, h2(vec2(id + fs * 40.0, floor(t * 17.0) + j * 9.0))) * 1.5, smoothstep(0.45, 0.8, u) * step(0.3, r3));
            vec3 cc = two && s == 1 ? col2 : (willow ? mix(vec3(1.0, 0.78, 0.42), col, 0.25) : col);
            cc = mix(vec3(1.0), cc, smoothstep(0.0, 0.22, v));
            light += cc * (head * tw + trail) * fade * (1.0 - 0.12 * fs);
        }
    }
    // the smoke that hangs there, faint, in the color of the light
    light += glow.rgb * 0.018 * (1.0 - smoothstep(0.1, 0.75, uv.y)) * noise(p * 2.4 + vec2(t * 0.05, 0.0));
}

void main() {
    vec2 uv = qt_TexCoord0, p = vec2(uv.x * asp, uv.y) * near;
    int s = int(style + 0.5);
    if (s == 0) stars(p, uv);
    else if (s == 1) rain(p, uv, 0.0);
    else if (s == 2) { rain(p, uv, 1.0); storm(p, uv); }
    else if (s == 3) snow(p);
    else if (s == 4) petals(p);
    else if (s == 5) flies(p);
    else works(p, uv);
    // no steps in the soft lights
    float g = (h2(uv * 911.0 + fract(t)) - 0.5) / 255.0;
    vec3 c = solid.rgb + min(light, vec3(1.6)) * (1.0 - solid.a * 0.4) + g * step(0.004, light.r + light.g + light.b);
    float al = clamp(max(solid.a, max(c.r, max(c.g, c.b)) * 0.55), 0.0, 1.0);
    fragColor = vec4(clamp(c, 0.0, 1.0), al) * qt_Opacity;
}
