// Rain on the glass in front of your eyes. The air decides what a drop does. Standing still, drops sit there and now and then one runs down.
// From taxi speed on the wind wins: it stretches them and drives them up and back over the glass, the faster you fly the thinner, quicker and
// fewer they get. In fast flight the glass is almost clear. One layer, worked out from the direction you look, in the plane's own axes.
// drop: how hard it rains. blow: [how much sits still, how much is blown, how fast (0 taxi .. 1 very fast), how far the wind has carried them]
export const WATER = `uniform float drop;uniform vec4 blow;
  vec3 rnd(vec2 c){return fract(sin(vec3(dot(c,vec2(12.7,31.1)),dot(c,vec2(26.9,18.3)),dot(c,vec2(41.9,37.2))))*43758.5);}
  vec2 lens(vec2 e){float d=dot(e,e);return d<1.?e*pow(1.-d,.28):vec2(0.);}
  // drops that sit where they hit: each a little out of round, each with its own size and its own time
  vec2 sit(vec2 u,float n,float t,float den,float lo,float hi){vec2 q=u*n,c=floor(q),f=fract(q)-.5;vec3 h=rnd(c);float age=t*(.5+h.z)+h.x*7.,k=floor(age);h=rnd(c+k*17.3);age-=k;float on=step(h.y,den);vec2 e=f-(h.xz-.5)*.6;
    e.x+=e.y*(h.y*9.-floor(h.y*9.)-.5)*.5;e.y*=.8+.35*h.x;float r=mix(lo,hi,h.z*h.z)*(1.-.25*age);return on*lens(e/r);}
  // one that has grown too heavy: a small round head that creeps down in little jerks
  vec2 fallers(vec2 u,float t){vec2 q=u*vec2(26.,2.2);float c=floor(q.x);vec3 h=rnd(vec2(c,3.));float s=t*(.05+.10*h.x)+h.y*9.;q.y+=s+.10*sin(s*9.);float r=floor(q.y);h=rnd(vec2(c,r));vec2 f=fract(q)-.5;
    f.x-=(h.x-.5)*.5+.05*sin(q.y*8.);float on=step(h.y,drop*.30);vec2 e=vec2(f.x/26.,f.y/2.2),w=lens(e/vec2(.0050,.0066));float tr=smoothstep(.0020,.0006,abs(e.x))*step(0.,e.y)*smoothstep(.10,.0,e.y);return on*(w+vec2(sign(e.x)*tr*.35,0.));}
  // blown back: every drop keeps to its own line over the glass, away from the foot of the windscreen where the air parts
  vec2 blown(vec2 p,float wide,float n,float k,float den,float fat){vec2 q=vec2(p.x*n/6.2832,p.y*k);float c=floor(q.x);vec3 h=rnd(vec2(c,n));q.y-=blow.w*k*(.65+.7*h.x)-h.y*9.;float r=floor(q.y);h=rnd(vec2(c,r+n));vec2 f=fract(q)-.5;
    f.x-=(h.x-.5)*.6;float w=fat*(.55+.75*h.z)*(1.-.45*blow.z),l=w*(1.8+16.*blow.z);vec2 e=vec2(f.x*6.2832/n*wide,f.y/k)/vec2(w,l);e.x/=clamp(.72+.38*e.y,.3,1.);return step(h.y,den)*lens(e);}
  // d: where you look, in the plane's axes. bend: how the view is moved (to the right, up). e: where in the drop you look, -1 to 1
  void water(vec3 d,float t,out vec2 bend,out vec2 e){bend=e=vec2(0.);vec2 u=vec2(atan(d.x,-d.z)*max(.3,sqrt(1.-d.y*d.y)),asin(clamp(d.y,-1.,1.)))+3.;
    if(blow.x>.01){vec2 a=sit(u,24.,t*.035,drop*.34,.10,.25),b=sit(u+.37,46.,t*.05,drop*.42,.10,.24),c=sit(u+.71,88.,t*.09,drop*.40,.12,.26),r=fallers(u,t);bend+=(a*.014+b*.009+c*.005+r*.011)*blow.x;e+=(a+b*.9+c*.7+r)*blow.x;}
    if(blow.y>.01){const vec3 A=vec3(0.,-.5505,-.8349),U=vec3(0.,.8349,-.5505);float ca=dot(d,A),th=acos(clamp(ca,-1.,1.)),sn=max(.05,sqrt(1.-ca*ca)),ph=atan(d.x,dot(d,U)),less=1.-.93*blow.z;
      vec2 v=blown(vec2(ph,th),sn,84.,4.2,drop*.42*less,.0036)+blown(vec2(ph+1.3,th),sn,150.,7.,drop*.50*less,.0024)*.8,o=vec2(d.x,dot(d,U))/sn;v=vec2(v.x*o.y+v.y*o.x,v.y*o.y-v.x*o.x);
      vec2 s=sit(u,74.,t*1.6,drop*.22*less,.08,.20);bend+=(v*.008+s*.004)*blow.y;e+=(v+s*.6)*blow.y;}}`;
