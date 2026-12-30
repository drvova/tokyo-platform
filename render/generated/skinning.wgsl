@binding(0) @group(1) var<storage, read> jointColumns_0 : array<vec4<f32>>;
fn columnAt_0( j_0 : u32,  i_0 : i32) -> vec4<f32>
{
    return jointColumns_0[u32(4) * j_0 + u32(i_0)];
}

fn weighted_0( ids_0 : vec4<u32>,  weights_0 : vec4<f32>,  i_1 : i32) -> vec4<f32>
{
    return columnAt_0(ids_0.x, i_1) * vec4<f32>(weights_0.x) + columnAt_0(ids_0.y, i_1) * vec4<f32>(weights_0.y) + columnAt_0(ids_0.z, i_1) * vec4<f32>(weights_0.z) + columnAt_0(ids_0.w, i_1) * vec4<f32>(weights_0.w);
}

fn transformVRM_0( ids_1 : vec4<u32>,  weights_1 : vec4<f32>,  v_0 : vec4<f32>) -> vec3<f32>
{
    return (weighted_0(ids_1, weights_1, i32(0)) * vec4<f32>(v_0.x) + weighted_0(ids_1, weights_1, i32(1)) * vec4<f32>(v_0.y) + weighted_0(ids_1, weights_1, i32(2)) * vec4<f32>(v_0.z) + weighted_0(ids_1, weights_1, i32(3)) * vec4<f32>(v_0.w)).xyz;
}
