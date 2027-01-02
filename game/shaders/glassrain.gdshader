shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Rain on the glass in front of your eyes (water.js). The air decides what a drop does: standing still, drops sit there and now and then one runs down; from taxi speed on the
// wind drives them up and back over the glass, the faster you fly the thinner, quicker and fewer they get. Only what lies beyond the glass is bent, never the cockpit itself.
// drop: how hard it rains. blow: [how much sits still, how much is blown, how fast (0 taxi .. 1 very fast), how far the wind has carried them]
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable; uniform sampler2D deep : hint_depth_texture, filter_nearest, repeat_disable; uniform mat3 seat;
uniform float drop = 0.0; uniform vec4 blow = vec4(1.0, 0.0, 0.0, 0.0);
  vec3 rnd(vec2 c){return fract(sin(vec3(dot(c,vec2(12.7,31.1)),dot(c,vec2(26.9,18.3)),dot(c,vec2(41.9,37.2))))*43758.5);}
  vec2 lens(vec2 e){float d=dot(e,e);return d<1.0?e*pow(1.0-d,0.28):vec2(0.0);}
  // drops that sit where they hit: each a little out of round, each with its own size and its own time
  vec2 sit(vec2 u,float n,float t,float den,float lo,float hi){vec2 q=u*n,c=floor(q),f=fract(q)-0.5;vec3 h=rnd(c);float age=t*(0.5+h.z)+h.x*7.0,k=floor(age);h=rnd(c+k*17.3);age-=k;float on=step(h.y,den);vec2 e=f-(h.xz-0.5)*0.6;
    e.x+=e.y*(h.y*9.0-floor(h.y*9.0)-0.5)*0.5;e.y*=0.8+0.35*h.x;float r=mix(lo,hi,h.z*h.z)*(1.0-0.25*age);return on*lens(e/r);}
  // one that has grown too heavy: a small round head that creeps down in little jerks
  vec2 fallers(vec2 u,float t){vec2 q=u*vec2(26.0,2.2);float c=floor(q.x);vec3 h=rnd(vec2(c,3.0));float s=t*(0.05+0.10*h.x)+h.y*9.0;q.y+=s+0.10*sin(s*9.0);float r=floor(q.y);h=rnd(vec2(c,r));vec2 f=fract(q)-0.5;
    f.x-=(h.x-0.5)*0.5+0.05*sin(q.y*8.0);float on=step(h.y,drop*0.30);vec2 e=vec2(f.x/26.0,f.y/2.2),w=lens(e/vec2(0.0050,0.0066));float tr=smoothstep(0.0020,0.0006,abs(e.x))*step(0.0,e.y)*smoothstep(0.10,0.0,e.y);return on*(w+vec2(sign(e.x)*tr*0.35,0.0));}
  // blown back: every drop keeps to its own line over the glass, away from the foot of the windscreen where the air parts
  vec2 blown(vec2 p,float wide,float n,float k,float den,float fat){vec2 q=vec2(p.x*n/6.2832,p.y*k);float c=floor(q.x);vec3 h=rnd(vec2(c,n));q.y-=blow.w*k*(0.65+0.7*h.x)-h.y*9.0;float r=floor(q.y);h=rnd(vec2(c,r+n));vec2 f=fract(q)-0.5;
    f.x-=(h.x-0.5)*0.6;float w=fat*(0.55+0.75*h.z)*(1.0-0.45*blow.z),l=w*(1.8+16.0*blow.z);vec2 e=vec2(f.x*6.2832/n*wide,f.y/k)/vec2(w,l);e.x/=clamp(0.72+0.38*e.y,0.3,1.0);return step(h.y,den)*lens(e);}
  // d: where you look, in the plane's axes. bend: how the view is moved (to the right, up). e: where in the drop you look, -1 to 1
  void water(vec3 d,float t,out vec2 bend,out vec2 e){bend=e=vec2(0.0);vec2 u=vec2(atan(d.x,-d.z)*max(0.3,sqrt(1.0-d.y*d.y)),asin(clamp(d.y,-1.0,1.0)))+3.0;
    if(blow.x>0.01){vec2 a=sit(u+0.13,11.0,t*0.03,drop*0.42,0.10,0.24)*1.7+sit(u,24.0,t*0.035,drop*0.34,0.10,0.25),b=sit(u+0.37,46.0,t*0.05,drop*0.42,0.10,0.24),c=sit(u+0.71,88.0,t*0.09,drop*0.40,0.12,0.26),r=fallers(u,t);bend+=(a*0.014+b*0.009+c*0.005+r*0.011)*blow.x;e+=(a+b*0.9+c*0.7+r)*blow.x;}
    if(blow.y>0.01){const vec3 A=vec3(0.0,-0.5505,-0.8349),U=vec3(0.0,0.8349,-0.5505);float ca=dot(d,A),th=acos(clamp(ca,-1.0,1.0)),sn=max(0.05,sqrt(1.0-ca*ca)),ph=atan(d.x,dot(d,U)),less=1.0-0.93*blow.z;
      vec2 v=blown(vec2(ph+2.1,th),sn,34.0,1.9,drop*0.50*less,0.0125)*1.6+blown(vec2(ph,th),sn,84.0,4.2,drop*0.42*less,0.0052)+blown(vec2(ph+1.3,th),sn,150.0,7.0,drop*0.50*less,0.0024)*0.8,o=vec2(d.x,dot(d,U))/sn;v=vec2(v.x*o.y+v.y*o.x,v.y*o.y-v.x*o.x);
      vec2 s=sit(u,74.0,t*1.6,drop*0.22*less,0.08,0.20);bend+=(v*0.008+s*0.004)*blow.y;e+=(v+s*0.6)*blow.y;}}
bool beyond(vec2 u) { return texture(deep, u).r < 0.02; }      // the cockpit is always drawn in the front part of the depth
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	if (!beyond(SCREEN_UV)) discard;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0); vec2 w; vec2 e; water(normalize(seat * (v.xyz / v.w)), TIME, w, e);
	if (dot(e, e) < 1e-5) discard;
	vec2 to = SCREEN_UV + vec2(-w.x * VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, w.y); if (!beyond(to)) to = SCREEN_UV;
	// each drop shows the view upside down: dark on top, bright below, and one small glint
	float bead = clamp(1.0 - e.y * 0.42 - dot(e, e) * 0.14 + 0.45 * smoothstep(0.26, 0.05, length(e - vec2(-0.26, 0.36))), 0.5, 1.5);
	ALBEDO = texture(screen, to).rgb * bead;
}
