void mainImage(out vec4 o,vec2 C){
    float audioLevel = texture(iChannel0, vec2(0.99, 0.5)).r;
    o = vec4(0.0);
    vec2 r = iResolution.xy;
    float i;

    for(i=0.0;i<48.0;i++)
        o += texture(iChannel0, C/r + smoothstep(.2, .625, length(C/r - .5))*r.y/277.
                                      *sqrt(i + .5)*cos(i*2.4 + vec2(0, 11))/r)/48.;

    // Modulação sutil de brilho e cor sincronizada ao volume da música.
    o.rgb *= 0.70 + 0.80 * audioLevel;
    o.rgb += vec3(0.025, 0.06, 0.11) * audioLevel;
}
