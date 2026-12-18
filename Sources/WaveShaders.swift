/// Zarracha to'lqini shaderlari. Ilova ishga tushganda kompilyatsiya qilinadi.
/// Koordinatalar "virtual": pastki markazga nisbatan Z marta kattalashtirilgan (namunadagi 100% o'lcham).
let waveShaderSource = """
#include <metal_stdlib>
using namespace metal;

struct U {
    float2 size; float Z, ww;
    float cy, T, A, L;
    float done, alpha, waveA, scale;
    float dock, scrim, glow, edge;
};
struct P { float u, v, j, f, ph, s, k, edge, s0, n, late, rc, cu, cx, cy, ca, halo, pad; };
struct Q { float x, y, k, v, du, sw, d, s; };
struct W { float px, by, width, age, leave, la, texW, texH; float margin, solid, cool, pad; };
struct VOut { float4 pos [[position]]; float size [[point_size]]; float4 color [[flat]]; };

constant float INTRO = 1.3, FORM = 0.72;
static float cl(float x) { return clamp(x, 0.0, 1.0); }
static float io(float x) { x = cl(x); return x < .5 ? 4*x*x*x : 1 - pow(-2*x + 2, 3) / 2; }
static float2 toV(float2 p, constant U &q) { return float2((p.x - q.size.x/2)/q.Z + q.size.x/2, (p.y - q.size.y)/q.Z + q.size.y); }
static float2 toR(float2 v, constant U &q) { return float2((v.x - q.size.x/2)*q.Z + q.size.x/2, (v.y - q.size.y)*q.Z + q.size.y); }
static float4 ndc(float2 r, constant U &q) { return float4(r.x/q.size.x*2 - 1, 1 - r.y/q.size.y*2, 0, 1); }
static float waveX(float u, constant U &q) { return q.size.x/2 + (u - .5)*q.ww; }

static float edgeY(float k, float e, float u, float t, float A) {
    float x = (u - .5)/.2, p = k*2.1 + e*1.35;
    return exp(-x*x*.9)*A*(.62*sin(u*(9 + k*2.2) + t*(1.5 + k*.35) + p) + .42*sin(u*(17 - k*2) - t*(1.9 - k*.25) + p*1.7));
}
static float wave(float k, float u, float v, float t, float A) { return mix(edgeY(k, 0, u, t, A), edgeY(k, 1, u, t, A), v); }

/// Ekran cheti: s = 0 tepa markaz, 1 pastki markaz.
static float2 rim(float s, float side, float inset, constant U &q) {
    const float R = 26; float w = q.size.x/2 - inset, h = q.size.y - 2*inset, arc = R*M_PI_F/2, L1 = w - R, L2 = h - 2*R;
    float d = cl(s)*(2*L1 + 2*arc + L2); float2 p;
    if (d < L1) p = float2(d, 0);
    else if ((d -= L1) < arc) p = float2(L1 + sin(d/R)*R, R - cos(d/R)*R);
    else if ((d -= arc) < L2) p = float2(w, R + d);
    else if ((d -= L2) < arc) p = float2(L1 + cos(d/R)*R, h - R + sin(d/R)*R);
    else p = float2(L1 - (d - arc), h);
    return float2(q.size.x/2 + side*p.x, inset + p.y);
}
static float2 tick(float u) {
    const float a = .34;
    return u < a ? float2(-62 + u/a*44, 4 + u/a*42) : float2(-18 + (u - a)/(1 - a)*88, 46 - (u - a)/(1 - a)*98);
}

vertex VOut waveVertex(uint id [[vertex_id]], constant P *ps [[buffer(0)]], constant U &q [[buffer(1)]], constant float4 *pal [[buffer(3)]]) {
    P p = ps[id];
    VOut o; o.pos = float4(2, 2, 0, 1); o.size = 0; o.color = float4(0);
    float T = q.T, t = T - INTRO, A = q.A, u = p.u + sin(t*.25*p.f + p.ph)*.035;
    if (u < 0 || u > 1) return o;
    float c = abs(u - .5)*2, near = cl((1 - c)*3.2), side = u < .5 ? -1 : 1;

    // To'lqindagi o'rni
    float x = waveX(u, q), y = q.cy + wave(p.k, u, p.v, t, A) + p.j*(p.edge > 0 ? 1.8 : 5)*(1 + q.L);
    float spray = p.s > .95 ? pow(fract(t*.45*p.f + p.ph), 1.2) : 0;
    y -= spray*95*(.25 + q.L)*max(0.0, 1 - c*1.5); x += sin(p.ph + t)*16*spray;
    float a = (p.edge > 0 ? .9 : .52)*(.72 + .28*sin(t*3*p.f + p.ph))*(1 - spray)*near;
    float3 color = pal[p.edge > 0 ? (p.s > .86 ? 3 : p.s > .45 ? 2 : 1) : (p.s > .5 ? 1 : 0)].rgb;
    float size = p.edge > 0 ? 1.45 : 1.25;

    // Boshlanish: ekran chetidan burchakka, u yerdan pastdan o'z joyigacha oqib keladi
    float t0 = .62*pow(p.s0/4, 1.0/3)*1.35 + p.late*.3, m = io((T - t0)/(1.02 + p.late*.2));
    if (T < t0) return o;
    if (m < 1) {
        const float R = 26; float tot = 2*(q.size.x/2 - R) + M_PI_F*R + q.size.y - 2*R;
        float sc = (q.size.x/2 - R + M_PI_F*R*.75 + q.size.y - 2*R)/tot, cx0 = toV(rim(sc, side, 0, q), q).x;
        float l1 = (sc - p.s0)*tot/q.Z, d = m*(l1 + abs(x - cx0));
        a = cl(m*9)*(.5 + .5*abs(sin(T*6 + p.ph)))*(p.edge > 0 ? 1 : .8);
        if (d < l1) {
            float2 v = toV(rim(p.s0 + (sc - p.s0)*d/l1, side, 3 + p.n*(.55 + .45*sin(T*5 + p.ph)), q), q); x = v.x; y = v.y;
        } else {
            x = cx0 - side*(d - l1);
            float ux = (x - q.size.x/2)/q.ww + .5, e = io((d - l1)/max(1.0, abs(waveX(side < 0 ? .06 : .94, q) - cx0)));
            y = mix(q.size.y - (3 + p.n*.8)/q.Z, q.cy + wave(p.k, cl(ux), p.v, t, A), e) + p.j*(6 + 26*(1 - m));
            a *= 1 - e*(1 - near);
        }
        color = mix(pal[int(p.rc)].rgb, color, smoothstep(0.0, .12, cl((m - .62)/.36) - p.late*.88)); size = 1.75 - .3*m;
    }

    // Yakun: to'lqinning o'zi chap uchidan boshlab galochkaga egiladi
    float g = q.done > .3 ? io((q.done - .3 - p.cu*.4)/.8) : 0;
    if (g > 0) {
        float e = cl((q.done - 2.2)/.6); e *= e;
        float2 k = tick(p.cu)*1.3;
        x += (q.size.x/2 + k.x + p.cx - x)*g + cos(p.ca)*130*e*p.f;
        y += (q.cy - 84 + k.y + p.cy - y)*g + sin(p.ph)*9*sin(M_PI_F*g) + (sin(p.ca)*80 - 50)*e*p.f;
        float target = p.halo > 0 ? .2 + .1*sin(t*5 + p.ph) : .8 + .2*sin(t*6 + p.ph);
        a = mix(a, target, g)*(1 - cl((q.done - 2.2)/.6));
        color = mix(color, pal[p.halo > 0 ? 1 : p.s > .6 ? 3 : p.s > .2 ? 2 : 1].rgb, g); size = 1.45 + .15*g;
    }
    o.pos = ndc(toR(float2(x, y), q), q);
    o.size = max(1.0, size*pow(q.Z, .55)*q.scale);
    o.color = float4(color, 1)*a*q.alpha*q.waveA;
    return o;
}

vertex VOut dustVertex(uint id [[vertex_id]], constant Q *qs [[buffer(0)]], constant U &q [[buffer(1)]], constant W &w [[buffer(2)]], constant float4 *pal [[buffer(3)]]) {
    Q p = qs[id]; VOut o; float t = q.T - INTRO, m, al;
    if (w.leave > 0) { m = 1 - io((w.leave - p.d)/.62); al = (1 - cl((w.leave - p.d - .38)/.3))*cl(w.leave/.1); }
    else { m = io((w.age - p.d)/(FORM - .22)); al = cl(w.age/.12)*(1 - cl((w.age - FORM)/.5)); }
    float u = clamp((w.px + w.width/2 - q.size.x/2)/q.ww + .5 + p.du, .02, .98), b = sin(M_PI_F*m);
    float2 from = float2(waveX(u, q), q.cy + wave(p.k, u, p.v, t, q.A)), to = float2(w.px + p.x, w.by + p.y);
    float2 v = mix(from, to, m) + float2(p.sw*b*.5 + sin(t*5 + p.s*9)*5*b, cos(p.s*6.283 + t*3)*13*b);
    o.pos = ndc(toR(v, q), q); o.size = max(1.0, 1.5*pow(q.Z, .55)*q.scale);
    o.color = float4(pal[m > .9 ? 3 : p.s > .5 ? 2 : 1].rgb, 1)*al*w.la*(.5 + .5*m)*q.alpha*q.waveA;
    return o;
}
fragment float4 dotFragment(VOut i [[stage_in]]) { return i.color; }

struct TOut { float4 pos [[position]]; float2 uv; };
vertex TOut textVertex(uint id [[vertex_id]], constant U &q [[buffer(1)]], constant W &w [[buffer(2)]]) {
    float2 c = float2(id & 1, id >> 1), r = toR(float2(w.px, w.by), q);
    return { ndc(r + float2(-w.margin, -w.pad) + c*float2(w.texW, w.texH), q), c };
}
fragment float4 textFragment(TOut i [[stage_in]], texture2d<float> tex [[texture(0)]], constant U &q [[buffer(1)]], constant W &w [[buffer(2)]], constant float4 *pal [[buffer(3)]]) {
    float2 s = tex.sample(sampler(filter::linear), i.uv).rg;
    float glow = s.g*(1 - s.r)*(.95 - .7*w.cool);
    float3 c = mix(mix(pal[2].rgb, float3(1), .4), float3(1), w.cool)*s.r + pal[1].rgb*glow;
    return float4(c, s.r + glow)*w.solid*w.la*q.alpha;
}

/// Pastki yumshoq soya, to'lqin nuri va boshlanishdagi ekran chetidagi nur.
vertex TOut backVertex(uint id [[vertex_id]], constant U &q [[buffer(1)]], constant float &top [[buffer(2)]]) {
    float2 r = float2((id & 1)*q.size.x, mix(top, q.size.y, float(id >> 1)));
    return { ndc(r, q), r };
}
fragment float4 backFragment(TOut i [[stage_in]], constant U &q [[buffer(1)]], constant float4 *pal [[buffer(3)]]) {
    float2 r = i.uv; float4 o = float4(0);
    float grow = .6 + .4*(1 - pow(1 - q.scrim, 3));
    float e = cl(length(float2((r.x - q.size.x/2)/1000, (q.size.y - r.y)/(520 + q.dock))/grow));
    float sc = .86*(1 - e*e*e*(e*(6*e - 15) + 10))*q.scrim;
    o = float4(float3(.027, .02, .078)*sc, sc);

    float ok = io((q.done - .4)/1); float2 v = toV(r, q);
    float R = q.ww*(.37 - .217*ok), gl = cl(1 - length(float2(v.x - q.size.x/2, (v.y - q.cy + 78*ok)/(.26 + .5*ok)))/R)*q.glow*(.26 + .4*q.L + .15*ok)*q.waveA;
    o = float4(pal[0].rgb*gl, gl) + o*(1 - gl);

    if (q.T < 1.75 && q.edge > 0) {
        float2 half_ = q.size/2, p = float2(abs(r.x - half_.x), r.y - half_.y); float side = r.x < half_.x ? -1 : 1;
        // Chetgacha masofa (kichik burchak) va chet bo'ylab o'rin (katta burchak, silliq o'tish uchun)
        float2 a = abs(p) - half_ + 26; float dist = max(0.0, -(length(max(a, 0)) + min(max(a.x, a.y), 0.0) - 26));
        const float K = 130*q.edge; float2 k = abs(p) - half_ + K; float deep = max(0.0, K - length(max(k, 0)) - min(max(k.x, k.y), 0.0)); float l1 = half_.x - K, arc = K*M_PI_F/2, l2 = q.size.y - 2*K, tot = 2*l1 + 2*arc + l2, s;
        if (p.x > l1 && p.y < -half_.y + K) s = l1 + K*atan2(p.x - l1, -(p.y + half_.y - K));
        else if (p.x > l1 && p.y > half_.y - K) s = l1 + arc + l2 + K*atan2(p.y - half_.y + K, p.x - l1);
        else if (half_.x - p.x < half_.y - abs(p.y)) s = l1 + arc + p.y + half_.y - K;
        else s = p.y < 0 ? p.x : tot - p.x;
        s /= tot;
        float soft = cl((io(q.T/.85) - s)/.12)*cl((s + .01 - io((q.T - .55)/.95))/.16)*(1 - cl((q.T - 1.42)/.3));
        float wob = 1 + .35*sin(s*17 + q.T*6*side) + .2*sin(s*41 - q.T*9);
        float x = fract(s*.5*side + q.T*.28)*8; int n = int(x); float3 col = mix(pal[9 + n % 8].rgb, pal[9 + (n + 1) % 8].rgb, fract(x));
        float body = pow(1 - smoothstep(0.0, q.edge*min(128.0, 112*wob*(.6 + .4*soft)), deep), 1.4)*.92, core = exp(-pow(dist/(4.5*wob*q.edge), 2.0));
        float g = max(body, core)*soft; col = mix(col, float3(1), core*.8);
        o = float4(col*g, g) + o*(1 - g);
    }
    // Yo'l-yo'l bo'lib qolmasligi uchun mayda shovqin
    float noise = fract(sin(dot(i.pos.xy, float2(12.9898, 78.233)))*43758.5453) - .5;
    o += noise/255*(o.a > 0 ? 1 : 0);
    return clamp(o, 0.0, 1.0)*q.alpha;
}
"""
