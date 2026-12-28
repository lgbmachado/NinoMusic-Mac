#define t iTime
#define r iResolution.xy

void mainImage( out vec4 fragColor, in vec2 fragCoord ){
    float audioLevel = texture(iChannel0, vec2(0.99, 0.5)).r;
    vec3 c;
    float l,z=t;
    for(int i=0;i<3;i++) {
        vec2 uv,p=fragCoord.xy/r;
        uv=p;
        p-=.5;
        p.x*=r.x/r.y;
        z+=.07;
        l=length(p);
        uv+=p/l*(sin(z)+1.)*abs(sin(l*9.-z-z));
        c[i]=.01/length(mod(uv,1.)-.5);
    }
    fragColor=vec4(c/l,t);

    // Modulação sutil de brilho e cor sincronizada ao volume da música.
    fragColor.rgb *= 0.70 + 0.80 * audioLevel;
    fragColor.rgb += vec3(0.025, 0.06, 0.11) * audioLevel;
}
