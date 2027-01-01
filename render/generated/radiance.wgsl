fn stationBall_0( view_0 : vec3<f32>,  normal_0 : vec3<f32>) -> vec2<f32>
{
    var across_0 : vec3<f32> = normalize(vec3<f32>(view_0.z, 0.0f, - view_0.x));
    return vec2<f32>(dot(across_0, normal_0), - dot(cross(view_0, across_0), normal_0)) * vec2<f32>(0.49500000476837158f) + vec2<f32>(0.5f);
}

fn stationScroll_0( uv_0 : vec2<f32>,  scroll_0 : vec2<f32>,  turn_0 : f32,  share_0 : f32) -> vec2<f32>
{
    var a_0 : f32 = turn_0 * share_0;
    var _S1 : vec2<f32> = vec2<f32>(0.5f);
    var p_0 : vec2<f32> = uv_0 - _S1;
    var _S2 : f32 = p_0.x;
    var _S3 : f32 = cos(a_0);
    var _S4 : f32 = p_0.y;
    var _S5 : f32 = sin(a_0);
    return vec2<f32>(_S2 * _S3 + _S4 * _S5, _S4 * _S3 - _S2 * _S5) + _S1 + scroll_0 * vec2<f32>(share_0);
}

fn stationSoften_0( p_1 : vec3<f32>,  eyes_0 : vec3<f32>,  neck_0 : vec3<f32>,  aroundEyes_0 : f32,  atThroat_0 : f32) -> f32
{
    return max((1.0f - smoothstep(0.054999999701976776f, 0.14499999582767487f, distance(p_1, eyes_0))) * aroundEyes_0, (1.0f - smoothstep(0.052000001072883606f, 0.089000001549720764f, distance(p_1, neck_0))) * atThroat_0);
}

fn stationToon_0( base_0 : vec3<f32>,  shade_0 : vec3<f32>,  n_0 : vec3<f32>,  toEye_0 : vec3<f32>,  sun_0 : vec3<f32>,  keyLight_0 : vec3<f32>,  fillLight_0 : f32,  inside_0 : f32,  lamps_0 : vec3<f32>,  edge_0 : f32,  toony_0 : f32,  sphere_0 : vec3<f32>,  rim_0 : vec3<f32>,  lift_0 : f32,  power_0 : f32,  rimLit_0 : f32,  rimMap_0 : vec3<f32>,  glow_0 : vec3<f32>) -> vec3<f32>
{
    var _S6 : f32 = max(9.9999997473787516e-06f, 1.0f - toony_0);
    var _S7 : vec3<f32> = vec3<f32>(3.1415927410125732f);
    var key_0 : vec3<f32> = keyLight_0 / _S7;
    return key_0 * mix(shade_0, base_0, vec3<f32>(saturate((dot(n_0, sun_0) + edge_0 + _S6) / (2.0f * _S6)))) + (mix(vec3<f32>(0.79129999876022339f, 0.59719997644424438f, 0.46208000183105469f), vec3<f32>(0.70837998390197754f, 0.81484997272491455f, 1.0f), vec3<f32>((n_0.y * 0.5f + 0.5f))) * vec3<f32>(fillLight_0) / _S7 * vec3<f32>((1.0f - 0.60000002384185791f * inside_0)) + lamps_0 * vec3<f32>(0.60000002384185791f)) * base_0 + (vec3<f32>(pow(saturate(1.0f - dot(n_0, toEye_0) + lift_0), power_0)) * rim_0 + sphere_0) * rimMap_0 * mix(vec3<f32>(vec3<i32>(i32(1))), key_0, vec3<f32>(rimLit_0)) + glow_0;
}

fn stationRough_0( rough_0 : f32,  curvature_0 : vec3<f32>,  dx_0 : vec3<f32>,  dy_0 : vec3<f32>) -> f32
{
    return sqrt(sqrt(min(pow(min(max(rough_0, 0.045000001788139343f) + max(curvature_0.x, max(curvature_0.y, curvature_0.z)), 1.0f), 4.0f) + min(0.5f * (dot(dx_0, dx_0) + dot(dy_0, dy_0)), 0.18000000715255737f), 1.0f)));
}

fn stationBounceRay_0( normal_1 : vec3<f32>,  seed_0 : vec2<f32>,  number_0 : f32) -> vec4<f32>
{
    var _S8 : vec3<f32>;
    if(((abs(normal_1.y)) > 0.69999998807907104f))
    {
        _S8 = vec3<f32>(1.0f, 0.0f, 0.0f);
    }
    else
    {
        _S8 = vec3<f32>(0.0f, 1.0f, 0.0f);
    }
    var across_1 : vec3<f32> = normalize(cross(normal_1, _S8));
    var sampleUV_0 : vec2<f32> = fract(seed_0 + vec2<f32>(number_0) * vec2<f32>(0.75487768650054932f, 0.56984031200408936f));
    var _S9 : f32 = sampleUV_0.y;
    var turn_1 : f32 = _S9 * 6.2831854820251465f;
    var _S10 : f32 = sampleUV_0.x;
    return vec4<f32>(vec3<f32>(sqrt(_S10)) * (across_1 * vec3<f32>(cos(turn_1)) + cross(normal_1, across_1) * vec3<f32>(sin(turn_1))) + normal_1 * vec3<f32>(sqrt(1.0f - _S10)), fract(_S10 * 7.130000114440918f + _S9));
}

fn stationEntered_0( direction_0 : vec3<f32>) -> vec3<f32>
{
    var size_0 : vec3<f32> = abs(direction_0);
    var _S11 : f32 = size_0.x;
    var _S12 : f32 = size_0.y;
    var _S13 : bool;
    if((_S11 > _S12))
    {
        _S13 = (_S11 > (size_0.z));
    }
    else
    {
        _S13 = false;
    }
    if(_S13)
    {
        return vec3<f32>(f32(- (i32(sign((direction_0.x))))), 0.0f, 0.0f);
    }
    var _S14 : vec3<f32>;
    if((_S12 > (size_0.z)))
    {
        _S14 = vec3<f32>(0.0f, f32(- (i32(sign((direction_0.y))))), 0.0f);
    }
    else
    {
        _S14 = vec3<f32>(0.0f, 0.0f, f32(- (i32(sign((direction_0.z))))));
    }
    return _S14;
}

fn stationGGX_0( n_1 : vec3<f32>,  x_0 : f32,  phi_0 : f32,  a2_0 : f32) -> vec4<f32>
{
    var up_0 : vec3<f32>;
    if(((abs(n_1.z)) < 0.99900001287460327f))
    {
        up_0 = vec3<f32>(0.0f, 0.0f, 1.0f);
    }
    else
    {
        up_0 = vec3<f32>(1.0f, 0.0f, 0.0f);
    }
    var tangent_0 : vec3<f32> = normalize(cross(up_0, n_1));
    var _S15 : f32 = 1.0f - x_0;
    var _S16 : f32 = a2_0 * x_0;
    var q_0 : f32 = 1.0f / (_S15 + _S16);
    var nl_0 : f32 = (_S15 - _S16) * q_0;
    return vec4<f32>(n_1 * vec3<f32>(nl_0) + (tangent_0 * vec3<f32>(cos(phi_0)) + cross(n_1, tangent_0) * vec3<f32>(sin(phi_0))) * vec3<f32>((2.0f * sqrt(_S16 * _S15) * q_0)), max(0.0f, nl_0));
}

fn stationFilterLevel_0( x_1 : f32,  a2_1 : f32,  size_1 : f32,  samples_0 : f32) -> f32
{
    return max(log2(a2_1 / (1.0f - x_1 + a2_1 * x_1)) + (log2(size_1) + 0.5f * log2(6.0f / (samples_0 * a2_1)) + 0.5f), 0.0f);
}

fn stationBlurWeight_0( gap_0 : f32,  offset_0 : vec2<f32>) -> f32
{
    return exp(- gap_0 * gap_0 - dot(offset_0, offset_0) * 0.2199999988079071f);
}

fn stationWeight_0( nl_1 : f32,  nearness_0 : f32,  a2_2 : f32) -> f32
{
    var d_0 : f32 = a2_2 + 1.0f + (a2_2 - 1.0f) * nl_1;
    return nl_1 * nearness_0 * nearness_0 * nearness_0 / (d_0 * d_0);
}

fn stationSpecularOpen_0( localLight_0 : vec3<f32>,  capturedLight_0 : vec3<f32>,  rough_1 : f32) -> f32
{
    const luma_0 : vec3<f32> = vec3<f32>(0.2125999927520752f, 0.71520000696182251f, 0.072200000286102295f);
    return mix(1.0f, clamp(dot(localLight_0, luma_0) / max(dot(capturedLight_0, luma_0), 0.0010000000474974513f), 0.15000000596046448f, 1.0f), smoothstep(0.11999999731779099f, 0.55000001192092896f, rough_1));
}

fn stationMultiple_0( f0_0 : vec3<f32>,  dfg_0 : vec2<f32>) -> vec3<f32>
{
    var _S17 : f32 = dfg_0.x;
    var _S18 : f32 = dfg_0.y;
    var _S19 : vec3<f32> = vec3<f32>(1.0f);
    var average_0 : vec3<f32> = f0_0 + (_S19 - f0_0) * vec3<f32>(0.04761900007724762f);
    var _S20 : vec3<f32> = vec3<f32>((1.0f - (_S17 + _S18)));
    return (f0_0 * vec3<f32>(_S17) + vec3<f32>(_S18)) * average_0 / (_S19 - _S20 * average_0) * _S20;
}

fn stationIndirect_0( color_0 : vec3<f32>,  metal_0 : f32,  dfg_1 : vec2<f32>,  irradiance_0 : vec3<f32>,  reflection_0 : vec3<f32>,  above_0 : f32,  inside_1 : f32,  visibility_0 : f32) -> vec3<f32>
{
    var dielectric_0 : vec3<f32> = vec3<f32>(0.039999999105930328f);
    var multiple_0 : vec3<f32> = stationMultiple_0(dielectric_0, dfg_1);
    var _S21 : vec3<f32> = vec3<f32>(metal_0);
    var _S22 : vec3<f32> = vec3<f32>(dfg_1.x);
    var _S23 : vec3<f32> = vec3<f32>(dfg_1.y);
    var _S24 : vec3<f32> = vec3<f32>(saturate(1.0f + 1.2999999523162842f * above_0));
    return irradiance_0 * (color_0 * vec3<f32>((1.0f - metal_0)) * (vec3<f32>(1.0f) - (dielectric_0 * _S22 + _S23) - multiple_0) + mix(multiple_0, stationMultiple_0(color_0, dfg_1), _S21)) + reflection_0 * (mix(dielectric_0, color_0, _S21) * _S22 + _S23) * _S24 * _S24 * vec3<f32>((1.0f - 0.80000001192092896f * inside_1)) * vec3<f32>(visibility_0);
}

fn stationPixelNoise_0( pixel_0 : vec2<f32>) -> f32
{
    return fract(52.982917785644531f * fract(dot(pixel_0, vec2<f32>(0.067110560834407806f, 0.0058371499180793762f))));
}

fn stationPackDiffuse_0( color_1 : vec3<f32>,  pixel_1 : vec2<f32>,  seconds_0 : f32) -> f32
{
    const steps_0 : vec3<f32> = vec3<f32>(15.0f, 15.0f, 7.0f);
    return dot(min(floor(sqrt(saturate(color_1)) * steps_0 + vec3<f32>(stationPixelNoise_0(pixel_1 + vec2<f32>((5.5882377624511719f * floor(fract(seconds_0) * 60.0f)))))), steps_0), vec3<f32>(128.0f, 8.0f, 1.0f));
}

fn stationUnpackDiffuse_0( code_0 : f32) -> vec3<f32>
{
    if((code_0 <= 1.0f))
    {
        return vec3<f32>(vec3<i32>(i32(0)));
    }
    var bits_0 : u32 = u32(code_0 + 0.5f);
    var c_0 : vec3<f32> = vec3<f32>(f32((bits_0 >> (u32(7)))), f32((((bits_0 >> (u32(3)))) & (u32(15)))), f32((bits_0 & (u32(7))))) / vec3<f32>(15.0f, 15.0f, 7.0f);
    return c_0 * c_0;
}

fn stationRelight_0( here_0 : vec3<f32>,  albedo_0 : vec3<f32>,  bounce_0 : vec3<f32>,  clear_0 : vec3<f32>,  night_0 : f32) -> vec3<f32>
{
    return max(here_0 + albedo_0 * bounce_0 * clear_0 * vec3<f32>((1.0f - 0.89999997615814209f * night_0)), here_0 * vec3<f32>(0.20000000298023224f));
}
