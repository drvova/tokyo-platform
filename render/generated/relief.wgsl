fn stationMarch_0( uv_1 : vec2<f32>,  dx_1 : vec2<f32>,  dy_1 : vec2<f32>,  view_0 : vec2<f32>,  rise_0 : vec2<f32>,  nearView_1 : f32,  steps_0 : i32,  lightSteps_0 : i32,  selector_2 : vec3<f32>,  shifts_2 : vec4<f32>) -> vec3<f32>
{
    var hit_0 : f32;
    var above_0 : f32 = 1.0f - reliefRead_0(uv_1, dx_1, dy_1, selector_2, shifts_2);
    var i_0 : i32 = i32(1);
    loop
    {
        if((i_0 <= steps_0))
        {
        }
        else
        {
            hit_0 = 1.0f;
            break;
        }
        var _S5 : f32 = f32(steps_0);
        var t_0 : f32 = f32(i_0) / _S5;
        var below_0 : f32 = 1.0f - reliefRead_0(uv_1 + view_0 * vec2<f32>(t_0), dx_1, dy_1, selector_2, shifts_2) - t_0;
        if((below_0 <= 0.0f))
        {
            hit_0 = t_0 - below_0 / min(below_0 - above_0, -9.9999997473787516e-05f) / _S5;
            break;
        }
        var _S6 : i32 = i_0 + i32(1);
        above_0 = below_0;
        i_0 = _S6;
    }
    var _S7 : vec2<f32> = uv_1 + view_0 * vec2<f32>(hit_0);
    var most_0 : f32 = 0.0f;
    var j_0 : i32 = i32(0);
    loop
    {
        if((j_0 < lightSteps_0))
        {
        }
        else
        {
            break;
        }
        var climb_0 : f32 = hit_0 * (f32(j_0) + 0.5f) / f32(lightSteps_0);
        var _S8 : f32 = max(most_0, reliefRead_0(_S7 + rise_0 * vec2<f32>(climb_0), dx_1, dy_1, selector_2, shifts_2) - (1.0f - hit_0) - climb_0);
        var _S9 : i32 = j_0 + i32(1);
        most_0 = _S8;
        j_0 = _S9;
    }
    return vec3<f32>(_S7, 1.0f - nearView_1 * smoothstep(0.019999999552965164f, 0.11999999731779099f, most_0));
}

fn stationTileDepth_0( ground_0 : vec2<f32>,  tile_1 : vec2<f32>,  dx_2 : vec2<f32>,  dy_2 : vec2<f32>,  toEye_1 : vec3<f32>,  sun_1 : vec3<f32>,  reflected_1 : bool) -> vec3<f32>
{
    var _S10 : f32 = min(length(dx_2 * tile_1), length(dy_2 * tile_1));
    var nearView_2 : f32;
    if(reflected_1)
    {
        nearView_2 = 0.0f;
    }
    else
    {
        nearView_2 = 1.0f - smoothstep(0.0020000000949949026f, 0.008999999612569809f, _S10);
    }
    if((nearView_2 <= 0.0f))
    {
        return vec3<f32>(ground_0, 1.0f);
    }
    var _S11 : vec2<f32> = vec2<f32>(0.012000000104308128f);
    var hit_1 : vec3<f32> = stationMarch_0(ground_0 / tile_1, dx_2, dy_2, - toEye_1.xz / vec2<f32>(max(toEye_1.y, 0.25f)) * _S11 * vec2<f32>(nearView_2) / tile_1, sun_1.xz / vec2<f32>(max(sun_1.y, 0.10000000149011612f)) * _S11 / tile_1, nearView_2, i32(12), i32(8), vec3<f32>(-1.0f, 0.0f, 0.0f), vec4<f32>(vec4<i32>(i32(0))));
    return vec3<f32>(hit_1.xy * tile_1, hit_1.z);
}

fn stationScanDepth_0( uv_2 : vec2<f32>,  dx_3 : vec2<f32>,  dy_3 : vec2<f32>,  toEye_2 : vec3<f32>,  sun_2 : vec3<f32>,  depth_1 : f32,  nearView_3 : f32,  sculpted_1 : bool,  selector_3 : vec3<f32>,  shifts_3 : vec4<f32>) -> vec3<f32>
{
    if((depth_1 <= 0.00039999998989515007f))
    {
        return vec3<f32>(uv_2, 1.0f);
    }
    var _S12 : vec2<f32> = vec2<f32>(depth_1);
    var view_1 : vec2<f32> = - toEye_2.xy * _S12 / vec2<f32>((1.3999999761581421f * max(toEye_2.z, 0.30000001192092896f)));
    var rise_1 : vec2<f32> = sun_2.xy * _S12 / vec2<f32>((1.3999999761581421f * max(sun_2.z, 0.10000000149011612f)));
    var _S13 : i32;
    if(sculpted_1)
    {
        _S13 = i32(6);
    }
    else
    {
        _S13 = i32(0);
    }
    return stationMarch_0(uv_2, dx_3, dy_3, view_1, rise_1, nearView_3, i32(10), _S13, selector_3, shifts_3);
}
