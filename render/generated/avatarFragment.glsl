#version 300 es
precision highp float;
precision highp int;
precision highp sampler2D;

uniform sampler2D picture_0;



struct SLANG_ParameterGroup_Material_0
{
    vec4 tint_0;
};


layout(std140) uniform block_SLANG_ParameterGroup_Material_0
{
    vec4 tint_0;
}Material_0;

layout(location = 0)
out vec4 entryPointParam_avatarFragment_0;


in vec3 varying_normal_0;


in vec2 varying_uv_0;


in vec3 varying_fabric_0;


void main()
{
    vec4 base_0 = (texture((picture_0), (varying_uv_0)));



    float _S1 = base_0.w;

    if(_S1 < 0.34999999403953552)
    {

        discard;

    }
    float _S2 = dot(normalize(varying_normal_0), vec3(0.47999998927116394, 0.80000001192092896, 0.36000001430511475));

    int _S3;

    if(gl_FrontFacing)
    {

        _S3 = 1;

    }
    else
    {

        _S3 = -1;

    }

    entryPointParam_avatarFragment_0 = vec4(base_0.xyz * varying_fabric_0 * sqrt(Material_0.tint_0.xyz) * (0.76999998092651367 + 0.23000000417232513 * smoothstep(-0.30000001192092896, 0.25, _S2 * float(_S3))), _S1 * Material_0.tint_0.w);

    return;
}
