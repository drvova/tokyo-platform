vec4 stationMaterialPlace_0(vec2 uv_1, vec2 dx_1, vec2 dy_1, vec2 cells_1, vec4 shifts_1, float share_0, out float height_0)
{

    float _S3 = cells_1.x;

    if(_S3 > 0.0)
    {

        vec2 grid_0 = uv_1 * cells_1;
        vec2 cell_2 = floor(grid_0);
        vec4 random_0 = stationSeeded_0(cell_2);
        vec2 _S4 = vec2((ivec2(sign((random_0.yz - 0.5)))));
        vec2 own_0 = (vec2(floor(random_0.x * _S3), cell_2.y) + (grid_0 - cell_2 - 0.5) * _S4 + 0.5) / cells_1;
        height_0 = materialRead_0(own_0, dx_1 * _S4, dy_1 * _S4) * mix(0.86000001430511475, 1.0, random_0.w);
        return vec4(own_0, _S4);
    }

    float first_0;



    if(share_0 < 1.0)
    {

        first_0 = materialRead_0(uv_1 + shifts_1.xy, dx_1, dy_1);

    }
    else
    {

        first_0 = -1.0;

    }

    float second_0;
    if(share_0 > 0.0)
    {

        second_0 = materialRead_0(uv_1 + shifts_1.zw, dx_1, dy_1);

    }
    else
    {

        second_0 = -1.0;

    }
    bool pick_0 = (first_0 + 1.0 - share_0) >= (second_0 + share_0);
    if(pick_0)
    {
    }
    else
    {

        first_0 = second_0;

    }

    height_0 = first_0;

    vec2 _S5;
    if(pick_0)
    {

        _S5 = shifts_1.xy;

    }
    else
    {

        _S5 = shifts_1.zw;

    }

    return vec4(uv_1 + _S5, 1.0, 1.0);
}

vec4 stationMaterialTrace_0(vec2 uv_2, vec2 dx_2, vec2 dy_2, vec3 across_0, vec3 down_0, vec3 normal_0, vec3 toEye_0, vec3 sun_1, float depth_1, vec2 cells_2, vec4 shifts_2, vec2 variation_1, bool mirror_1, out float light_0)
{
    float share_1;
    light_0 = 1.0;
    float _S6 = min(length(across_0), length(down_0));

    float nearView_0;
    if(mirror_1)
    {

        nearView_0 = 0.0;

    }
    else
    {

        nearView_0 = 1.0 - smoothstep(depth_1 * 0.30000001192092896, depth_1 * 0.89999997615814209, _S6);

    }

    vec3 n_0;
    if((dot(normal_0, toEye_0)) > 0.0)
    {

        n_0 = normal_0;

    }
    else
    {

        n_0 = - normal_0;

    }
    vec3 a_0 = cross(down_0, n_0);

    vec3 b_0 = cross(n_0, across_0);
    float area_0 = dot(across_0, a_0);

    float _S7 = variation_1.x;

    float h_1;
    vec4 start_0 = stationMaterialPlace_0(uv_2, dx_2, dy_2, cells_2, shifts_2, _S7, h_1);

    bool _S8;
    if(nearView_0 == 0.0)
    {

        _S8 = true;

    }
    else
    {

        _S8 = (abs(area_0)) < 9.999999960041972e-13;

    }

    if(_S8)
    {

        return start_0;
    }

    vec3 u_0 = (a_0 * dx_2.x + b_0 * dy_2.x) / area_0;

    vec3 v_0 = (a_0 * dx_2.y + b_0 * dy_2.y) / area_0;
    float span_0 = depth_1 * variation_1.y * nearView_0;
    vec3 ray_0 = - toEye_0 / max(dot(toEye_0, n_0), 0.25) * span_0;
    vec2 whole_0 = vec2(dot(u_0, ray_0), dot(v_0, ray_0));
    float _S9 = clamp(ceil(length(cross(ray_0, n_0)) / _S6), 2.0, 14.0);

    float above_0 = 1.0 - h_1;

    float k_0 = 1.0;

    for(;;)
    {

        if(k_0 <= _S9)
        {
        }
        else
        {

            share_1 = 1.0;

            break;
        }

        float next_0 = k_0 / _S9;
        vec4 _S10 = stationMaterialPlace_0(uv_2 + whole_0 * next_0, dx_2, dy_2, cells_2, shifts_2, _S7, h_1);
        float below_0 = 1.0 - h_1 - next_0;
        if(below_0 <= 0.0)
        {

            share_1 = next_0 - 1.0 / _S9 * below_0 / min(below_0 - above_0, -9.9999997473787516e-05);

            break;
        }

        float k_1 = k_0 + 1.0;

        above_0 = below_0;

        k_0 = k_1;

    }

    vec2 _S11 = uv_2 + whole_0 * share_1;
    float facing_0 = dot(sun_1, n_0);
    if(facing_0 > 0.0)
    {

        _S8 = share_1 > 0.019999999552965164;

    }
    else
    {

        _S8 = false;

    }

    if(_S8)
    {

        vec3 beam_0 = sun_1 / max(facing_0, 0.15000000596046448) * span_0;
        vec2 _S12 = vec2(dot(u_0, beam_0), dot(v_0, beam_0));
        float _S13 = clamp(ceil(share_1 * length(cross(beam_0, n_0)) / _S6), 2.0, 8.0);

        float most_0 = 0.0;

        float j_0 = 0.5;

        for(;;)
        {

            if(j_0 < _S13)
            {
            }
            else
            {

                break;
            }

            float climb_0 = share_1 * j_0 / _S13;
            vec4 _S14 = stationMaterialPlace_0(_S11 + _S12 * climb_0, dx_2, dy_2, cells_2, shifts_2, _S7, h_1);
            float _S15 = max(most_0, h_1 - (1.0 - share_1) - climb_0);

            float j_1 = j_0 + 1.0;

            most_0 = _S15;

            j_0 = j_1;

        }

        light_0 = 1.0 - nearView_0 * smoothstep(0.019999999552965164, 0.14000000059604645, most_0);

    }

    vec4 _S16 = stationMaterialPlace_0(_S11, dx_2, dy_2, cells_2, shifts_2, _S7, h_1);

    return _S16;
}
