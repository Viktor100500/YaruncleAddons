// All lengths in units of the viewport height, unless explicitly in UV.
// No renderer constants used as storage. See zzzz_ya_visor.script.
#ifndef YAV11_GLASS
#define YAV11_GLASS
uniform float4 bus_yav11_load;  // free water, trapped water, dirt, peripheral mist
uniform float4 bus_yav11_air;   // arriving rain, wind, crosswind, headlamp
uniform float4 bus_yav11_time;  // rain, drain and play clocks, pane seed
uniform float4 bus_yav11_hand;  // phase, contact, residue, seconds without new drops
uniform float4 bus_yav11_drag;  // time after a complete wipe, textile residue, time after partial wipe, spare
uniform float4 bus_yav11_opt;   // texel step, aspect, airborne debris strength

float yaRand(float2 cell)
{
    float3 h = frac(cell.xyx * float3(.12717, .09331, .11391));
    h += dot(h, h.zxy + 27.37);
    return frac((h.x + h.z) * h.y);
}
float3 yaSeeds(float2 cell)
{
    float3 n=frac(cell.xyy*float3(.1183,.1421,.17249)+cell.yxx*float3(.0812,.07657,.1933));
    n += dot(n,n.yzx+17.87);
    return frac((n+ n.zxy)*n.yzx);
}
float yaNoise(float2 p)
{
    float2 k=floor(p),u=frac(p);
    u=u*u*(3.-2.*u);
    float a=lerp(yaRand(k),yaRand(k+float2(1,0)),u.x);
    float b=lerp(yaRand(k+float2(0,1)),yaRand(k+1.),u.x);
    return lerp(a,b,u.y);
}
float2 yaRotate(float2 p,float2 axis)
{
    return float2(dot(p,axis),dot(p,float2(-axis.y,axis.x)));
}
float yaSq(float x) { return x*x; }
#endif
