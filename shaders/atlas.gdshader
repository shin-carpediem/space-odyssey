void fragment(){ float at=h(UV), aa=max(fwidth(at),0.01); COLOR=mix(sea,land,smoothstep(-aa,aa,at)); }
