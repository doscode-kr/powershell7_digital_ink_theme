// E-Ink 셰이더 — 흑백 변환 + 종이 색 + 고정된 미세 입자 (깜빡이지 않음)
Texture2D shaderTexture;
SamplerState samplerState;

cbuffer PixelShaderSettings {
    float  Time;
    float  Scale;
    float2 Resolution;
    float4 Background;
};

float hash(float2 p)
{
    p = frac(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return frac(p.x * p.y);
}

float4 main(float4 pos : SV_POSITION, float2 tex : TEXCOORD) : SV_TARGET
{
    float4 c = shaderTexture.Sample(samplerState, tex);

    // 터미널은 바탕을 투명(rgb 0 · a 0)으로 넘기고 Background 값도 0 으로 준다 (Windows Terminal 1.24 에서 진단 셰이더로 확인)
    // 그래서 빈 곳은 흰 종이 위에 겹쳐 칠한다
    c.rgb = c.rgb + (1.0 - c.a);

    // 색을 버리고 밝기만 남긴다 (전자잉크는 회색 단계뿐)
    float l = dot(c.rgb, float3(0.299, 0.587, 0.114));

    // 밝기를 먹색 ~ 종이색 사이로 다시 칠한다
    float3 ink   = float3(0.0, 0.0, 0.0);
    float3 paper = float3(0.97, 0.97, 0.96);
    float3 col = lerp(ink, paper, l);

    // 종이 입자: 고운 결 + 조금 굵은 결, 시간에 따라 변하지 않는다
    float2 p = floor(pos.xy / max(Scale, 1.0));
    float fine   = hash(p) - 0.5;
    float coarse = hash(floor(p / 3.0) + 17.0) - 0.5;
    // 완전한 종이에만 입자를 얹는다 — 글자 가장자리(연한 회색)에 묻으면 테두리가 지글거려 흐려 보인다
    float onPaper = smoothstep(0.93, 0.99, l);
    col += (fine * 0.025 + coarse * 0.015) * onPaper;

    return float4(saturate(col), 1.0);
}
