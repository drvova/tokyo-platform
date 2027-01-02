fn stationWeight_0( nl_0 : f32,  nearness_0 : f32,  a2_0 : f32) -> f32
{
    var d_0 : f32 = a2_0 + 1.0f + (a2_0 - 1.0f) * nl_0;
    return nl_0 * nearness_0 * nearness_0 * nearness_0 / (d_0 * d_0);
}

fn stationIntegrateLobe_0( n_0 : vec3<f32>,  a2_1 : f32,  size_1 : f32) -> vec3<f32>
{
    var _S1 : vec3<f32> = vec3<f32>(vec3<i32>(i32(0)));
    var _S2 : f32 = log2(size_1 / 16.0f);
    var face_0 : i32 = i32(0);
    var sum_0 : vec3<f32> = _S1;
    var total_0 : f32 = 0.0f;
    loop
    {
        if((face_0 < i32(3)))
        {
        }
        else
        {
            break;
        }
        var y_0 : i32 = i32(0);
        loop
        {
            if((y_0 < i32(16)))
            {
            }
            else
            {
                break;
            }
            var x_0 : i32 = i32(0);
            var sum_1 : vec3<f32> = sum_0;
            var total_1 : f32 = total_0;
            loop
            {
                if((x_0 < i32(16)))
                {
                }
                else
                {
                    break;
                }
                var at_0 : vec2<f32> = (vec2<f32>(f32(x_0), f32(y_0)) + vec2<f32>(0.5f)) / vec2<f32>(8.0f) - vec2<f32>(1.0f);
                var dir_1 : vec3<f32>;
                if(face_0 == i32(0))
                {
                    dir_1 = vec3<f32>(1.0f, at_0);
                }
                else
                {
                    if(face_0 == i32(1))
                    {
                        dir_1 = vec3<f32>(at_0.x, 1.0f, at_0.y);
                    }
                    else
                    {
                        dir_1 = vec3<f32>(at_0, 1.0f);
                    }
                }
                var nearScale_0 : f32 = inverseSqrt(dot(at_0, at_0) + 1.0f);
                var facing_0 : f32 = dot(n_0, dir_1);
                var weight_0 : f32 = stationWeight_0(abs(facing_0) * nearScale_0, nearScale_0, a2_1);
                var _S3 : vec3<f32>;
                if((facing_0 < 0.0f))
                {
                    _S3 = - dir_1;
                }
                else
                {
                    _S3 = dir_1;
                }
                var sum_2 : vec3<f32> = sum_1 + cubeLight_0(_S3, _S2) * vec3<f32>(weight_0);
                var total_2 : f32 = total_1 + weight_0;
                x_0 = x_0 + i32(1);
                sum_1 = sum_2;
                total_1 = total_2;
            }
            y_0 = y_0 + i32(1);
            sum_0 = sum_1;
            total_0 = total_1;
        }
        face_0 = face_0 + i32(1);
    }
    return sum_0 / vec3<f32>(total_0);
}

fn stationGGX_0( n_1 : vec3<f32>,  x_1 : f32,  phi_0 : f32,  a2_2 : f32) -> vec4<f32>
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
    var _S4 : f32 = 1.0f - x_1;
    var _S5 : f32 = a2_2 * x_1;
    var q_0 : f32 = 1.0f / (_S4 + _S5);
    var nl_1 : f32 = (_S4 - _S5) * q_0;
    return vec4<f32>(n_1 * vec3<f32>(nl_1) + (tangent_0 * vec3<f32>(cos(phi_0)) + cross(n_1, tangent_0) * vec3<f32>(sin(phi_0))) * vec3<f32>((2.0f * sqrt(_S5 * _S4) * q_0)), max(0.0f, nl_1));
}

fn stationFilterLevel_0( x_2 : f32,  a2_3 : f32,  size_2 : f32,  samples_0 : f32) -> f32
{
    return max(log2(a2_3 / (1.0f - x_2 + a2_3 * x_2)) + (log2(size_2) + 0.5f * log2(6.0f / (samples_0 * a2_3)) + 0.5f), 0.0f);
}

fn stationSampleLobe_0( n_2 : vec3<f32>,  a2_4 : f32,  size_3 : f32) -> vec3<f32>
{
    var _S6 : vec3<f32> = vec3<f32>(vec3<i32>(i32(0)));
    var i_0 : i32 = i32(0);
    var sum_3 : vec3<f32> = _S6;
    var total_3 : f32 = 0.0f;
    loop
    {
        if((i_0 < i32(256)))
        {
        }
        else
        {
            break;
        }
        var x_3 : f32 = f32(i_0) / 256.0f;
        var bits_0 : i32 = (((((i_0 & (i32(85)))) << (u32(1)))) | (((((i_0 & (i32(170)))) >> (u32(1))))));
        var bits_1 : i32 = (((((bits_0 & (i32(51)))) << (u32(2)))) | (((((bits_0 & (i32(204)))) >> (u32(2))))));
        var ray_0 : vec4<f32> = stationGGX_0(n_2, x_3, f32((((((bits_1 & (i32(15)))) << (u32(4)))) | (((bits_1 >> (u32(4))))))) * 6.2831854820251465f / 256.0f, a2_4);
        var _S7 : f32 = ray_0.w;
        if((_S7 > 0.0f))
        {
            var total_4 : f32 = total_3 + _S7;
            sum_3 = sum_3 + cubeLight_0(ray_0.xyz, stationFilterLevel_0(x_3, a2_4, size_3, 256.0f)) * vec3<f32>(_S7);
            total_3 = total_4;
        }
        i_0 = i_0 + i32(1);
    }
    return sum_3 / vec3<f32>(total_3);
}

fn stationPrefilter_0( direction_0 : vec3<f32>,  fraction_1 : f32,  size_4 : f32,  integrate_1 : bool) -> vec3<f32>
{
    var n_3 : vec3<f32> = normalize(direction_0);
    if(fraction_1 == 0.0f)
    {
        return cubeLight_0(n_3, 0.0f);
    }
    var roughness_0 : f32 = 1.0f - sqrt(1.0f - fraction_1);
    var alpha_0 : f32 = roughness_0 * roughness_0;
    if(integrate_1)
    {
        return stationIntegrateLobe_0(n_3, alpha_0 * alpha_0, size_4);
    }
    return stationSampleLobe_0(n_3, alpha_0 * alpha_0, size_4);
}
