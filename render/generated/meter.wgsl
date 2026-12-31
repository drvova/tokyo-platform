fn stationMeter_0( elapsed_0 : f32) -> vec2<f32>
{
    var i_0 : i32 = i32(0);
    var sum_0 : f32 = 0.0f;
    var weights_0 : f32 = 0.0f;
    loop
    {
        if((i_0 < i32(160)))
        {
        }
        else
        {
            break;
        }
        var uv_1 : vec2<f32> = (vec2<f32>(f32(i_0 % i32(16)), f32(i_0 / i32(16))) + vec2<f32>(0.5f)) / vec2<f32>(16.0f, 10.0f);
        var offset_0 : vec2<f32> = uv_1 * vec2<f32>(2.0f) - vec2<f32>(1.0f);
        var weight_0 : f32 = exp(- dot(offset_0, offset_0));
        var sum_1 : f32 = sum_0 + log2(clamp(dot(meterRead_0(uv_1), vec3<f32>(0.2125999927520752f, 0.71520000696182251f, 0.072200000286102295f)), 0.0020000000949949026f, 8.0f)) * weight_0;
        var weights_1 : f32 = weights_0 + weight_0;
        i_0 = i_0 + i32(1);
        sum_0 = sum_1;
        weights_0 = weights_1;
    }
    return vec2<f32>(sum_0 / weights_0, 1.0f - exp(-1.5f * clamp(elapsed_0, 0.0f, 0.5f)));
}
