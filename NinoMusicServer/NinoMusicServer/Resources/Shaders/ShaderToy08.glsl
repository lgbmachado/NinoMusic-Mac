vec3 palette( float t ) {
    vec3 a = vec3(0.5, 0.5, 0.5);
    vec3 b = vec3(0.5, 0.5, 0.5);
    vec3 c = vec3(1.0, 1.0, 1.0);
    vec3 d = vec3(0.263,0.416,0.557);

    return a + b*cos( 6.28318*(c*t+d) );
}


vec4 original(vec2 fragCoord)
{
        vec2 uv = fragCoord / iResolution.xy * 2.0 - 1.0;
    uv.x *= iResolution.x / iResolution.y;
    // vec2 uv = (fragCoord * 2.0 - iResolution.xy) / iResolution.y;

    vec2 uv0 = uv;
    vec3 finalColor = vec3(0.0);

    for (float i = 0.0; i < 4.0; i++) {
        uv *= 1.5;
        uv = fract(uv);
        uv -= 0.5;
        // uv = fract(uv * 1.5) - 0.5;

        float d = length(uv) * exp(-length(uv0));

        //vec3 col = vec3(1.0, 2.0, 3.0);
        vec3 col = palette(length(uv0) + i*.4 + iTime *.4);

        float freq = 8.;
        d = sin(d* freq + iTime)/8.;
        d = abs(d);

        d = 0.01 / d;

        finalColor += col * d;
    }

    return vec4(finalColor, 1.0);
}


vec4 riff(vec2 fragCoord)
{
        vec2 uv = fragCoord / iResolution.xy * 2.0 - 1.0;
        uv.x *= iResolution.x / iResolution.y;

    vec2 uv0 = uv;
    vec3 finalColor = vec3(0.0);

    for (float i = 0.0; i < 8.0; i++) {
        uv *= 1.5;
        uv = fract(uv);
        uv -= 0.5;

        float d = length(uv) * exp(-length(uv0));

        vec3 col = palette(length(uv0) + i*.4 + iTime *.4);

        float freq = 8.;
        d = sin(d * freq + iTime * log((i + 1.0)/4.0) / 2.0)/freq;
        d = abs(d);
        d = 0.01 / d / ((i + 1.0) * 0.3);

        float additiveCuttoffMin = .0;
        float additiveCuttoffMax = .9;
        float additiveCuttoffFreq = iTime / 3.0;
        float additiveCuttoff = additiveCuttoffMin + (sin(additiveCuttoffFreq) + 1.0) / 2.0 * (additiveCuttoffMax - additiveCuttoffMin);
        if (length(finalColor) < additiveCuttoff) {
            finalColor += col * d;
        }
    }

    return vec4(finalColor, 1.0);
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    float audioLevel = texture(iChannel0, vec2(0.99, 0.5)).r;
    fragColor = riff(fragCoord);

    // Modulação sutil de brilho e cor sincronizada ao volume da música.
    fragColor.rgb *= 0.70 + 0.80 * audioLevel;
    fragColor.rgb += vec3(0.025, 0.06, 0.11) * audioLevel;
}
