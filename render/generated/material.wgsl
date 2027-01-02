fn stationMaterialPlace_0( uv_1 : vec2<f32>,  dx_1 : vec2<f32>,  dy_1 : vec2<f32>,  cells_1 : vec2<f32>,  shifts_1 : vec4<f32>,  share_0 : f32,  height_0 : ptr<function, f32>) -> vec4<f32>
{
    var _S3 : f32 = cells_1.x;
    if((_S3 > 0.0f))
    {
        var grid_0 : vec2<f32> = uv_1 * cells_1;
        var cell_2 : vec2<f32> = floor(grid_0);
        var random_0 : vec4<f32> = stationSeeded_0(cell_2);
        var _S4 : vec2<f32> = vec2<f32>(0.5f);
        var _S5 : vec2<f32> = vec2<f32>((vec2<i32>(sign((random_0.yz - _S4)))));
        var own_0 : vec2<f32> = (vec2<f32>(floor(random_0.x * _S3), cell_2.y) + (grid_0 - cell_2 - _S4) * _S5 + _S4) / cells_1;
        (*height_0) = materialRead_0(own_0, dx_1 * _S5, dy_1 * _S5) * mix(0.86000001430511475f, 1.0f, random_0.w);
        return vec4<f32>(own_0, _S5);
    }
    var first_0 : f32;
    if((share_0 < 1.0f))
    {
        first_0 = materialRead_0(uv_1 + shifts_1.xy, dx_1, dy_1);
    }
    else
    {
        first_0 = -1.0f;
    }
    var second_0 : f32;
    if((share_0 > 0.0f))
    {
        second_0 = materialRead_0(uv_1 + shifts_1.zw, dx_1, dy_1);
    }
    else
    {
        second_0 = -1.0f;
    }
    var pick_0 : bool = ((first_0 + 1.0f - share_0) >= (second_0 + share_0));
    if(pick_0)
    {
    }
    else
    {
        first_0 = second_0;
    }
    (*height_0) = first_0;
    var _S6 : vec2<f32>;
    if(pick_0)
    {
        _S6 = shifts_1.xy;
    }
    else
    {
        _S6 = shifts_1.zw;
    }
    return vec4<f32>(uv_1 + _S6, 1.0f, 1.0f);
}

fn stationMaterialTrace_0( uv_2 : vec2<f32>,  dx_2 : vec2<f32>,  dy_2 : vec2<f32>,  across_0 : vec3<f32>,  down_0 : vec3<f32>,  normal_0 : vec3<f32>,  toEye_0 : vec3<f32>,  sun_1 : vec3<f32>,  depth_1 : f32,  cells_2 : vec2<f32>,  shifts_2 : vec4<f32>,  variation_1 : vec2<f32>,  mirror_1 : bool,  light_0 : ptr<function, f32>) -> vec4<f32>
{
    var share_1 : f32;
    (*light_0) = 1.0f;
    var _S7 : f32 = min(length(across_0), length(down_0));
    var nearView_0 : f32;
    if(mirror_1)
    {
        nearView_0 = 0.0f;
    }
    else
    {
        nearView_0 = 1.0f - smoothstep(depth_1 * 0.30000001192092896f, depth_1 * 0.89999997615814209f, _S7);
    }
    var n_0 : vec3<f32>;
    if(((dot(normal_0, toEye_0)) > 0.0f))
    {
        n_0 = normal_0;
    }
    else
    {
        n_0 = - normal_0;
    }
    var a_0 : vec3<f32> = cross(down_0, n_0);
    var b_0 : vec3<f32> = cross(n_0, across_0);
    var area_0 : f32 = dot(across_0, a_0);
    var _S8 : f32 = variation_1.x;
    var h_1 : f32;
    var start_0 : vec4<f32> = stationMaterialPlace_0(uv_2, dx_2, dy_2, cells_2, shifts_2, _S8, &(h_1));
    var _S9 : bool;
    if(nearView_0 == 0.0f)
    {
        _S9 = true;
    }
    else
    {
        _S9 = ((abs(area_0)) < 9.999999960041972e-13f);
    }
    if(_S9)
    {
        return start_0;
    }
    var _S10 : vec3<f32> = vec3<f32>(area_0);
    var u_0 : vec3<f32> = (a_0 * vec3<f32>(dx_2.x) + b_0 * vec3<f32>(dy_2.x)) / _S10;
    var v_0 : vec3<f32> = (a_0 * vec3<f32>(dx_2.y) + b_0 * vec3<f32>(dy_2.y)) / _S10;
    var _S11 : vec3<f32> = vec3<f32>((depth_1 * variation_1.y * nearView_0));
    var ray_0 : vec3<f32> = - toEye_0 / vec3<f32>(max(dot(toEye_0, n_0), 0.25f)) * _S11;
    var whole_0 : vec2<f32> = vec2<f32>(dot(u_0, ray_0), dot(v_0, ray_0));
    var _S12 : f32 = clamp(ceil(length(cross(ray_0, n_0)) / _S7), 2.0f, 14.0f);
    var above_0 : f32 = 1.0f - h_1;
    var k_0 : f32 = 1.0f;
    loop
    {
        if((k_0 <= _S12))
        {
        }
        else
        {
            share_1 = 1.0f;
            break;
        }
        var next_0 : f32 = k_0 / _S12;
        var _S13 : vec4<f32> = stationMaterialPlace_0(uv_2 + whole_0 * vec2<f32>(next_0), dx_2, dy_2, cells_2, shifts_2, _S8, &(h_1));
        var below_0 : f32 = 1.0f - h_1 - next_0;
        if((below_0 <= 0.0f))
        {
            share_1 = next_0 - 1.0f / _S12 * below_0 / min(below_0 - above_0, -9.9999997473787516e-05f);
            break;
        }
        var k_1 : f32 = k_0 + 1.0f;
        above_0 = below_0;
        k_0 = k_1;
    }
    var _S14 : vec2<f32> = uv_2 + whole_0 * vec2<f32>(share_1);
    var facing_0 : f32 = dot(sun_1, n_0);
    if((facing_0 > 0.0f))
    {
        _S9 = (share_1 > 0.019999999552965164f);
    }
    else
    {
        _S9 = false;
    }
    if(_S9)
    {
        var beam_0 : vec3<f32> = sun_1 / vec3<f32>(max(facing_0, 0.15000000596046448f)) * _S11;
        var _S15 : vec2<f32> = vec2<f32>(dot(u_0, beam_0), dot(v_0, beam_0));
        var _S16 : f32 = clamp(ceil(share_1 * length(cross(beam_0, n_0)) / _S7), 2.0f, 8.0f);
        var most_0 : f32 = 0.0f;
        var j_0 : f32 = 0.5f;
        loop
        {
            if((j_0 < _S16))
            {
            }
            else
            {
                break;
            }
            var climb_0 : f32 = share_1 * j_0 / _S16;
            var _S17 : vec4<f32> = stationMaterialPlace_0(_S14 + _S15 * vec2<f32>(climb_0), dx_2, dy_2, cells_2, shifts_2, _S8, &(h_1));
            var _S18 : f32 = max(most_0, h_1 - (1.0f - share_1) - climb_0);
            var j_1 : f32 = j_0 + 1.0f;
            most_0 = _S18;
            j_0 = j_1;
        }
        (*light_0) = 1.0f - nearView_0 * smoothstep(0.019999999552965164f, 0.14000000059604645f, most_0);
    }
    var _S19 : vec4<f32> = stationMaterialPlace_0(_S14, dx_2, dy_2, cells_2, shifts_2, _S8, &(h_1));
    return _S19;
}
