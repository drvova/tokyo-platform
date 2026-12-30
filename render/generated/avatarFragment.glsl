#version 300 es
precision highp float;
precision highp int;
precision highp sampler2D;

uniform sampler2D picture_0;


struct SLANG_ParameterGroup_Sun_0
{
    vec4 axisX_0;
    vec4 axisY_0;
    vec4 axisZ_0;
    vec4 mapSize_0;
};


layout(std140) uniform block_SLANG_ParameterGroup_Sun_0
{
    vec4 axisX_0;
    vec4 axisY_0;
    vec4 axisZ_0;
    vec4 mapSize_0;
}Sun_0;

uniform sampler2D stationDepth_0;


struct SLANG_ParameterGroup_Material_0
{
    vec4 tint_0;
};


layout(std140) uniform block_SLANG_ParameterGroup_Material_0
{
    vec4 tint_0;
}Material_0;

vec2 saturate_0(vec2 x_0)
{

    return clamp(x_0, vec2(0.0), vec2(1.0));
}


float compareShadow_0(vec2 uv_0, float z_0)
{

    return step(1.0 - (textureLod((stationDepth_0), (saturate_0(uv_0)), (0.0))).x, z_0);
}


vec2 stationSpiral_0(int tap_0, float turn_0)
{

    float _S1 = float(tap_0);

    float angle_0 = _S1 * 2.3999631404876709 + turn_0;
    return vec2(cos(angle_0), sin(angle_0)) * sqrt((_S1 + 0.5) / 8.0);
}


float readBlocker_0(ivec2 at_0)
{

    ivec3 _S2 = ivec3(at_0, 0);

    return 1.0 - (texelFetch((stationDepth_0), ((_S2)).xy, ((_S2)).z)).x;
}


float stationShadow_0(vec3 clip_0, vec3 lean_0, vec3 axisX_1, vec3 axisY_1, vec3 axisZ_1, vec2 size_0, vec2 pixel_0, float flip_0)
{
    vec2 _S3 = vec2(0.5, 0.5 * flip_0);

    vec2 uv_1 = clip_0.xy * _S3 + 0.5;

    bool _S4;
    if((any(bvec2((lessThan(uv_1,vec2(0.0)))))))
    {

        _S4 = true;

    }
    else
    {

        _S4 = (any(bvec2((greaterThan(uv_1,vec2(1.0))))));

    }

    if(_S4)
    {

        _S4 = true;

    }
    else
    {

        _S4 = (clip_0.z) > 1.0;

    }

    if(_S4)
    {

        return 1.0;
    }
    if((dot(lean_0, lean_0)) == 0.0)
    {

        return compareShadow_0(uv_1, clip_0.z + 1.2999999853491317e-05);
    }

    float _S5 = length(axisX_1);

    float _S6 = length(axisY_1);

    float _S7 = length(axisZ_1);
    vec3 n_0 = normalize(lean_0);
    vec3 local_0 = vec3(dot(n_0, axisX_1), dot(n_0, axisY_1), dot(n_0, axisZ_1)) / vec3(_S5, _S6, _S7);
    vec2 _S8 = - local_0.xy / max(local_0.z, 0.10000000149011612) * _S7;
    vec2 _S9 = vec2(_S5, _S6) * _S3;
    float _S10 = 6.2831854820251465 * fract(52.982917785644531 * fract(dot(pixel_0, vec2(0.067110560834407806, 0.0058371499180793762))));

    int i_0 = 0;

    int count_0 = 0;

    float distanceSum_0 = 0.0;


    for(;;)
    {

        if(i_0 < 8)
        {
        }
        else
        {

            break;
        }

        vec2 delta_0 = stationSpiral_0(i_0, _S10) * 0.11999999731779099;

        float gap_0 = readBlocker_0(ivec2(saturate_0(uv_1 + delta_0 * _S9) * (size_0 - 1.0))) - clip_0.z - dot(_S8, delta_0) - 1.2999999853491317e-05;
        if(gap_0 > 0.0)
        {

            float distanceSum_1 = distanceSum_0 + gap_0 / _S7;

            count_0 = count_0 + 1;

            distanceSum_0 = distanceSum_1;

        }

        i_0 = i_0 + 1;

    }

    if(count_0 == 0)
    {

        return 1.0;
    }

    if(count_0 == 8)
    {

        return 0.0;
    }

    float _S11 = clamp(distanceSum_0 / float(count_0) * 0.0046500000171363354, 0.014000000432133675, 0.11999999731779099);

    int j_0 = 0;

    float lit_0 = 0.0;

    for(;;)
    {

        if(j_0 < 8)
        {
        }
        else
        {

            break;
        }

        vec2 delta_1 = stationSpiral_0(j_0, _S10) * _S11;
        float lit_1 = lit_0 + compareShadow_0(uv_1 + delta_1 * _S9, clip_0.z + dot(_S8, delta_1) + 1.2999999853491317e-05);

        j_0 = j_0 + 1;

        lit_0 = lit_1;

    }



    return lit_0 / 8.0;
}


layout(location = 0)
out vec4 entryPointParam_avatarFragment_0;


in vec3 varying_world_0;


in vec3 varying_normal_0;


in vec2 varying_uv_0;


in vec3 varying_fabric_0;


void main()
{
    vec4 base_0 = (texture((picture_0), (varying_uv_0)));



    float _S12 = base_0.w;

    if(_S12 < 0.34999999403953552)
    {

        discard;

    }
    float _S13 = dot(normalize(varying_normal_0), vec3(0.47999998927116394, 0.80000001192092896, 0.36000001430511475));

    int _S14;

    if(gl_FrontFacing)
    {

        _S14 = 1;

    }
    else
    {

        _S14 = -1;

    }


    vec4 world_0 = vec4(varying_world_0, 1.0);

    entryPointParam_avatarFragment_0 = vec4(base_0.xyz * varying_fabric_0 * mix(0.70999997854232788, 1.0, stationShadow_0(vec3(dot(Sun_0.axisX_0, world_0), dot(Sun_0.axisY_0, world_0), dot(Sun_0.axisZ_0, world_0)), varying_normal_0, Sun_0.axisX_0.xyz, Sun_0.axisY_0.xyz, Sun_0.axisZ_0.xyz, Sun_0.mapSize_0.xy, gl_FragCoord.xy, 1.0)) * sqrt(Material_0.tint_0.xyz) * (0.76999998092651367 + 0.23000000417232513 * smoothstep(-0.30000001192092896, 0.25, _S13 * float(_S14))), _S12 * Material_0.tint_0.w);

    return;
}
