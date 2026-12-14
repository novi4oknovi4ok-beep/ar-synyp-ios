#include <metal_stdlib>
#include <RealityKit/RealityKit.h>
using namespace metal;

// Ортақ: түсті шығару (unlit)
#define EMIT(COL, A) { float3 _c = (COL); float _a = clamp((A), 0.0, 1.0); \
    params.surface().set_base_color(half3(_c)); \
    params.surface().set_opacity(half(_a)); }

// Голограммалық панель: текстура + сканерлеу сызықтары + жарқыраған жиек
// custom: rgb = түс, w = hover (0..1)
[[visible]]
void holoPanel(realitykit::surface_parameters params)
{
    float2 uv = params.geometry().uv0();
    uv.y = 1.0 - uv.y;
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float4 t = float4(params.textures().custom().sample(s, uv));
    float4 cv = params.uniforms().custom_parameter();
    float3 c = cv.rgb;
    float hover = cv.w;
    float time = params.uniforms().time();
    float scan = 0.85 + 0.15 * sin(uv.y * 220.0 - time * 6.0);
    float sweep = smoothstep(0.0, 0.08, 0.04 - abs(fract(uv.y * 0.5 - time * 0.25) - 0.5)) * 0.6;
    float2 d = min(uv, 1.0 - uv);
    float edge = 1.0 - smoothstep(0.0, 0.025, min(d.x, d.y));
    float3 base = c * (0.10 + 0.25 * hover);
    float3 col = base + t.rgb + c * edge * (0.9 + hover) + c * sweep * 0.3;
    float a = (0.35 + 0.25 * hover) * scan + t.a * 0.9 + edge;
    EMIT(col * scan, a);
}

// Мәтін/сурет текстурасы (мөлдірлігімен), custom.w = жалпы мөлдірлік
[[visible]]
void texAlpha(realitykit::surface_parameters params)
{
    float2 uv = params.geometry().uv0();
    uv.y = 1.0 - uv.y;
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float4 t = float4(params.textures().custom().sample(s, uv));
    float4 cv = params.uniforms().custom_parameter();
    float a = t.a * cv.w;
    float3 col = a > 0.001 ? t.rgb / max(t.a, 0.001) : float3(0.0);
    EMIT(col * cv.rgb, a);
}

// Тұғырдың жарық бағанасы: жоғары қарай сөнетін толқындар
[[visible]]
void holoBeam(realitykit::surface_parameters params)
{
    float2 uv = params.geometry().uv0();
    float4 cv = params.uniforms().custom_parameter();
    float time = params.uniforms().time();
    float v = uv.y;   // 1 — төменгі жиек
    float k = v;
    float a = k * 0.25 + 0.1 * sin((1.0 - v) * 40.0 - time * 4.0) * k;
    EMIT(cv.rgb, max(a, 0.0) * cv.w);
}

// Еденнегі неон тор және сканерлеу толқыны (жазықтық 8×8 м, ортасы — белгі)
// Тор сызықтары әлемдік координатада тұрады, толқын жазықтықтың ортасынан тарайды
[[visible]]
void holoGrid(realitykit::surface_parameters params)
{
    float2 uv = params.geometry().uv0();
    float4 cv = params.uniforms().custom_parameter();
    float time = params.uniforms().time();
    float3 wp = params.geometry().world_position();
    float dist = length(uv - 0.5) * 8.0;
    float2 g = abs(fract(wp.xz * 5.0) - 0.5);
    float line = 1.0 - smoothstep(0.0, 0.04, min(g.x, g.y));
    float fade = smoothstep(2.6, 0.3, dist);
    float wave = smoothstep(0.12, 0.0, abs(fract(dist * 0.6 - time * 0.5) - 0.5) * 1.6);
    float a = (line * 0.35 + wave * 0.35) * fade;
    EMIT(cv.rgb * (0.6 + wave), a * cv.w);
}

// Жұмсақ жарқыл (бөлшектер, тәж): радиалды
[[visible]]
void glowSprite(realitykit::surface_parameters params)
{
    float2 uv = params.geometry().uv0();
    float4 cv = params.uniforms().custom_parameter();
    float d = length(uv - 0.5) * 2.0;
    float a = pow(clamp(1.0 - d, 0.0, 1.0), 2.0);
    EMIT(cv.rgb * (0.6 + a), a * cv.w);
}

// Қима: әлем координатасындағы y деңгейінен жоғары бөлік көрінбейді
// custom: rgb = түс, w = кесу деңгейі (әлемдік y)
[[visible]]
void clipSurface(realitykit::surface_parameters params)
{
    float4 cv = params.uniforms().custom_parameter();
    float3 wp = params.geometry().world_position();
    float3 n = normalize(float3(params.geometry().normal()));
    float rim = 1.0 - abs(n.y) * 0.5;
    float a = wp.y > cv.w ? 0.0 : 0.3;
    EMIT(cv.rgb * (0.55 + 0.35 * rim), a);
}

// Қимамен кесілетін сызық (фигура қырлары): w = кесу деңгейі
[[visible]]
void clipLine(realitykit::surface_parameters params)
{
    float4 cv = params.uniforms().custom_parameter();
    float3 wp = params.geometry().world_position();
    EMIT(cv.rgb, wp.y > cv.w ? 0.0 : 1.0);
}

// Биіктік бойынша түсті бет (3D график): uv.y — биіктік (0 — төмен/көк, 1 — жоғары/қызыл)
[[visible]]
void heightColor(realitykit::surface_parameters params)
{
    float2 uv = params.geometry().uv0();
    float4 cv = params.uniforms().custom_parameter();
    float h = clamp(uv.y, 0.0, 1.0);
    float hue = 0.66 - h * 0.66;
    float3 k = float3(1.0, 2.0 / 3.0, 1.0 / 3.0);
    float3 p = abs(fract(hue + k) * 6.0 - 3.0);
    float3 rgb = clamp(p - 1.0, 0.0, 1.0);
    rgb = mix(float3(1.0), rgb, 0.9) * 0.85;
    float3 n = normalize(float3(params.geometry().normal()));
    float shade = 0.55 + 0.45 * abs(n.y);
    EMIT(rgb * shade, cv.w);
}
