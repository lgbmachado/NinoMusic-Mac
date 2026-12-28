void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    float audioLevel = texture(iChannel0, vec2(0.99, 0.5)).r;
    vec2 uv = fragCoord / iResolution.xy;
    vec3 col = texture(iChannel0, uv).rgb;

    col = col / (1.0 + col * 0.25);
    col = pow(col, vec3(0.92));

    vec2 vigUV = uv * (1.0 - uv.yx);


    fragColor = vec4(col*2., 1.0);

    // Modulação sutil de brilho e cor sincronizada ao volume da música.
    fragColor.rgb *= 0.70 + 0.80 * audioLevel;
    fragColor.rgb += vec3(0.025, 0.06, 0.11) * audioLevel;
}
