#version 440
// qsb --qt6 -o settings-depth.frag.qsb settings-depth.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 paneSize;
    float curve;
    float retreat;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    // One mipmapped texture serves the entire transition. The four offsets
    // are in logical pixels and stay isotropic on rotated and HiDPI screens.
    vec2 uv = qt_TexCoord0;
    vec2 delta = vec2(5.5 * retreat) / paneSize;
    float level = 3.65 * retreat;
    vec4 c = (texture(source, uv + delta, level)
            + texture(source, uv - delta, level)
            + texture(source, uv + vec2(delta.x, -delta.y), level)
            + texture(source, uv + vec2(-delta.x, delta.y), level)) * .25;
    float luma = dot(c.rgb, vec3(.2126, .7152, .0722));
    c.rgb = mix(c.rgb, vec3(luma), .22 * retreat);

    float radius = min(curve * retreat, .5 * min(paneSize.x, paneSize.y));
    vec2 q = abs(uv - .5) * paneSize - paneSize * .5 + radius;
    float inset = radius - length(max(q, vec2(0.))) - min(max(q.x, q.y), 0.);
    fragColor = c * (qt_Opacity * smoothstep(0., max(fwidth(inset), .5), inset));
}
