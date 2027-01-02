#version 440
// qsb --qt6 --qsbversion 64 -o liquid.frag.qsb liquid.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 paneSize;
    vec2 screenSize;
    vec2 origin;
    vec2 light;
    vec4 corners;
    vec4 joins;
    vec4 coatingEdges;
    float depth;
    float gloss;
    float dispersion;
    float saturation;
    float density;
    float grain;
    float silk;
    vec4 tone;
};
layout(binding = 1) uniform sampler2D source;

// Deterministic two-channel hash. There is deliberately no time uniform:
// stationary surfaces remain stationary and need no animation work.
vec2 textureNoise(vec2 cell) {
    vec3 h = fract(vec3(cell.xyx) * vec3(.1031, .1030, .0973));
    h += dot(h, h.yxz + 33.33);
    return fract((h.xx + h.yz) * h.zy);
}

void main() {
    // All distances use logical pixels. The sampled wallpaper stays stationary
    // while the window moves, including on fractional-scale displays.
    vec2 local = qt_TexCoord0 * paneSize;
    vec2 p = local - paneSize * .5;
    // Choose the actual surface corner rather than repeating one radius.
    // Quadrants match Rectangle's TL, TR, BR, BL geometry.
    float curve = p.y < 0. ? (p.x < 0. ? corners.x : corners.y)
                          : (p.x < 0. ? corners.w : corners.z);
    float r = clamp(curve, 0., min(paneSize.x, paneSize.y) * .5);
    vec2 q = abs(p) - paneSize * .5 + r;
    vec2 corner = max(q, vec2(0.));
    float d = r - length(corner) - min(max(q.x, q.y), 0.);
    // Blend the side normals inside the bevel to avoid diagonal seams.
    vec2 gradient = max(q + vec2(48.), vec2(0.));
    vec2 n = sign(p) * gradient / max(length(gradient), .001);
    vec4 edgeDistance = vec4(local.y, paneSize.x - local.x, paneSize.y - local.y, local.x);
    // A joined edge no longer behaves like an independent slab of glass.
    // Fade bevel/refraction near that edge, leaving the other rims intact.
    vec4 joinedWeight = clamp(joins, 0., 1.) * (1. - smoothstep(vec4(0.), vec4(48.), edgeDistance));
    float seam = 1. - max(max(joinedWeight.x, joinedWeight.y), max(joinedWeight.z, joinedWeight.w));
    float edge = (1. - smoothstep(0., 18. + depth * 44., d)) * seam;
    // A convex lip bends more sharply near the rim and goes flat in the centre.
    float slope = edge * (0.32 + 0.68 * edge);
    float bend = depth * (4. * edge + 18. * slope);
    vec2 uv = (origin + local - n * bend - p * depth * .026 * seam) / screenSize;
    uv = clamp(uv, vec2(0.), vec2(1.));
    vec3 rgb = texture(source, uv).rgb;
    if (dispersion > 0. && edge > 0.) {
        vec2 shift = n * edge * dispersion * 5. / screenSize;
        rgb.r = texture(source, uv + shift).r;
        rgb.b = texture(source, uv - shift).b;
    }
    float luma = dot(rgb, vec3(.2126,.7152,.0722));
    rgb = mix(vec3(luma), rgb, saturation);
    // A broad source softens the transition through the pointer. The two
    // faces return unequal glints, leaving the opposite lip in relief.
    vec2 ray = light - local;
    float incidence = dot(n, ray) * inversesqrt(dot(ray, ray) + 576.);
    float facing = incidence * incidence;
    float glint = facing * facing * (.78 + .22 * incidence);
    float rim = (1. - smoothstep(.25, 1.65, d)) * seam;
    float hollow = smoothstep(1., 3., d) * (1. - smoothstep(3., 12., d)) * seam;
    float reflection = gloss * ((.12 + glint) * (rim * .54 + slope * .16)
                              - hollow * (.035 + .04 * incidence) * depth);
    // A broad, oblique highlight for satin. The grain field uses logical
    // output coordinates rather than a different origin per glass sheet.
    // It remains deterministic during a move and needs no frame timer.
    if (silk > 0.) {
        float band = dot(qt_TexCoord0, vec2(.63, .37));
        reflection += gloss * (.062 * (1. - smoothstep(.0, .26, abs(band - .36)))
                             - .021 * (1. - smoothstep(.0, .18, abs(band - .64))));
    }
    if (grain > 0.) {
        // Satin uses an elongated weave; Sand gets a second, larger mineral
        // grain. Both are anchored to logical coordinates and filtered at
        // the perimeter so there is no glitter or noisy silhouette.
        vec2 mineralPosition = origin + local;
        vec2 pair = textureNoise(floor(mineralPosition * vec2(1., 1. + silk)));
        float fine = pair.x + pair.y - 1.;
        float coarse = textureNoise(floor(mineralPosition * vec2(.38, .52))).x - .5;
        float interior = smoothstep(0., 3., d);
        reflection += (fine * (.18 - silk * .085) + coarse * .11 * (1. - silk))
                      * grain * interior;
    }
    // The matte neighbour is painted by the actual shell surface. Let
    // that pigment show through at the shared boundary; only the outer
    // portion of this sheet samples the bounded wallpaper/poster texture.
    vec4 coating = clamp(coatingEdges, 0., 1.)
                 * (1. - smoothstep(vec4(0.), vec4(42.), edgeDistance));
    float coatingWeight = 1. - max(max(coating.x, coating.y), max(coating.z, coating.w));
    float alpha = smoothstep(0., max(fwidth(d), .5), d) * coatingWeight * qt_Opacity;
    vec3 surface = mix(tone.rgb, rgb, density);
    // Keep detail in bright wallpaper samples instead of clipping the rim.
    vec3 lift = mix(vec3(1.), 1. - surface, .72 * step(0., reflection));
    fragColor = vec4(clamp(surface + lift * reflection, 0., 1.) * alpha, alpha);
}
