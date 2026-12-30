shader_type canvas_item;
uniform float clock_seconds=0.0;
void vertex() {
    float age=clock_seconds-CUSTOM0.z;
    float u=1.0-clamp(age/.19,0.0,1.0);
    float grow=1.0-u*u;
    vec2 scale=mix(vec2(.23,.18),vec2(1.24,.64),grow)/vec2(1.24,.64);
    VERTEX=CUSTOM0.xy+(VERTEX-CUSTOM0.xy)*scale;
    float opacity=1.0-clamp((age-18.0)/3.0,0.0,1.0);
    if(CUSTOM0.w>=0.0){
        opacity=min(opacity,1.0-clamp((clock_seconds-CUSTOM0.w)/.32,0.0,1.0));
    }
    COLOR.a*=opacity;
}
