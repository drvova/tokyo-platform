vec2 stationMeter_0(float elapsed_0)
{

    int i_0 = 0;

    float sum_0 = 0.0;

    float weights_0 = 0.0;

    for(;;)
    {

        if(i_0 < 160)
        {
        }
        else
        {

            break;
        }

        vec2 uv_1 = (vec2(float(i_0 % 16), float(i_0 / 16)) + 0.5) / vec2(16.0, 10.0);
        vec2 offset_0 = uv_1 * 2.0 - 1.0;
        float weight_0 = exp(- dot(offset_0, offset_0));

        float sum_1 = sum_0 + log2(clamp(dot(meterRead_0(uv_1), vec3(0.2125999927520752, 0.71520000696182251, 0.072200000286102295)), 0.0020000000949949026, 8.0)) * weight_0;
        float weights_1 = weights_0 + weight_0;

        i_0 = i_0 + 1;

        sum_0 = sum_1;

        weights_0 = weights_1;

    }

    return vec2(sum_0 / weights_0, 1.0 - exp(-1.5 * clamp(elapsed_0, 0.0, 0.5)));
}
