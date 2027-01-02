// The far cloud towers: a ring of cumulus towers 26..95 km away, lit by the sun at several heights. Our own sums, drawn once into pictures.
// out: R sun light that reaches the eye, G light of the sky, B how far (haze), A how thick. The sun is at the middle of the picture.
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <string.h>
typedef unsigned char u8;
#define CL 200.0f
#define NX 1000
#define NY 72
static float *S,*L; static float *N; 
#define M 128
static unsigned sd=7; static float rn(void){ sd^=sd<<13; sd^=sd>>17; sd^=sd<<5; return (sd&0xffffff)/16777216.0f; }
static float cl(float a,float l,float h){return a<l?l:a>h?h:a;} static float ss(float a,float b,float x){x=cl((x-a)/(b-a),0,1);return x*x*(3-2*x);}
static void noise(void){ N=malloc(sizeof(float)*M*M*M); memset(N,0,sizeof(float)*M*M*M);
  int fr[4]={5,11,23,40}; float am[4]={.5f,.27f,.15f,.08f};
  for(int o=0;o<4;o++){ int f=fr[o]; float *p=malloc(sizeof(float)*3*f*f*f); for(int i=0;i<3*f*f*f;i++)p[i]=rn();
    #pragma omp parallel for
    for(int z=0;z<M;z++)for(int y=0;y<M;y++)for(int x=0;x<M;x++){ float a=(x+.5f)*f/M,b=(y+.5f)*f/M,c=(z+.5f)*f/M; int ia=a,ib=b,ic=c; float d=9;
      for(int k=-1;k<2;k++)for(int j=-1;j<2;j++)for(int i=-1;i<2;i++){ int q=((ic+k+f)%f*f+(ib+j+f)%f)*f+(ia+i+f)%f; float u=ia+i+p[q*3]-a,v=ib+j+p[q*3+1]-b,w=ic+k+p[q*3+2]-c; float e=u*u+v*v+w*w; if(e<d)d=e; }
      N[(z*M+y)*M+x]+=am[o]*cl(sqrtf(d),0,1.1f); }
    free(p);} }
static float nz(float x,float y,float z){ x=x*M;y=y*M;z=z*M; float fx=floorf(x),fy=floorf(y),fz=floorf(z); int a=(int)fx&(M-1),b=(int)fy&(M-1),c=(int)fz&(M-1),a1=(a+1)&(M-1),b1=(b+1)&(M-1),c1=(c+1)&(M-1); x-=fx;y-=fy;z-=fz;
  #define G(i,j,k) N[((k)*M+(j))*M+(i)]
  float p=(G(a,b,c)*(1-x)+G(a1,b,c)*x)*(1-y)+(G(a,b1,c)*(1-x)+G(a1,b1,c)*x)*y, q=(G(a,b,c1)*(1-x)+G(a1,b,c1)*x)*(1-y)+(G(a,b1,c1)*(1-x)+G(a1,b1,c1)*x)*y; return p*(1-z)+q*z; }
#define IX(i,j,k) (((size_t)(k)*NX+(i))*NY+(j))
static float smp(float*F,float x,float y,float z,float out){ float a=x/CL+NX*.5f,b=y/CL,c=z/CL+NX*.5f; int i=floorf(a),j=floorf(b),k=floorf(c); if(i<0||j<0||k<0||i>=NX-1||j>=NY-1||k>=NX-1)return out; a-=i;b-=j;c-=k;
  float r=0; for(int w=0;w<2;w++)for(int u=0;u<2;u++){ float*q=F+IX(i+u,j,k+w); r+=(u?a:1-a)*(w?c:1-c)*(q[0]*(1-b)+q[1]*b);} return r; }
// k is how near two balls melt into each other
static void ball(float x,float y,float z,float r){ float R=r+900; int a=(x-R)/CL+NX/2,b=(x+R)/CL+NX/2+1,c=(z-R)/CL+NX/2,d=(z+R)/CL+NX/2+1,e=(y-R)/CL,f=(y+R)/CL+1; if(a<0)a=0;if(c<0)c=0;if(e<0)e=0;if(b>NX)b=NX;if(d>NX)d=NX;if(f>NY)f=NY;
  for(int k=c;k<d;k++)for(int i=a;i<b;i++)for(int j=e;j<f;j++){ float u=(i-NX/2)*CL-x,v=j*CL-y,w=(k-NX/2)*CL-z; float s=sqrtf(u*u+v*v*1.15f+w*w)-r; float*q=S+IX(i,j,k); float h=cl(.5f+.5f*(*q-s)/160,0,1); *q=*q*(1-h)+s*h-160*h*(1-h);} }
static const float BASE=1500;
static void tower(float x,float z,float w,float top,float base){ int n=10+(int)(w/130)+(int)(top/260); float lx=(rn()-.5f)*.5f,lz=(rn()-.5f)*.5f;
  for(int i=0;i<n;i++){ float h=powf(rn(),1.05f); float sp=w*(1.15f-.95f*powf(h,.7f))*(.25f+.75f*sqrtf(rn())),an=rn()*6.2832f; float r=w*(.30f+.22f*rn())*(1-.58f*h); float y=base+r*.55f+h*(top-base-r*1.3f); ball(x+cosf(an)*sp+lx*(y-base),y,z+sinf(an)*sp+lz*(y-base),r);
    for(int k=0;k<5;k++){ float a=rn()*6.2832f,b=rn()*1.5f-.25f,q=r*(.30f+.25f*rn()); ball(x+cosf(an)*sp+lx*(y-base)+cosf(a)*cosf(b)*r*.9f,y+sinf(b)*r*.9f,z+sinf(an)*sp+lz*(y-base)+sinf(a)*cosf(b)*r*.9f,q);} } }

static float dens(float x,float y,float z,float s,int fine){ float n=nz(x/5200,y/5200,z/5200); if(fine)n=n*.72f+.28f*nz(x/1370+.3f,y/1370,z/1370+.7f); float e=s+(n-.30f)*900; float d=ss(70,-190,e); d*=ss(BASE-120,BASE+160,y+(n-.3f)*260); return d; }
int main(int c,char**v){ int W=atoi(v[1]),H=atoi(v[2]); noise(); size_t T=(size_t)NX*NX*NY; S=malloc(T*4); L=malloc(T*4); for(size_t i=0;i<T;i++)S[i]=1000;
  sd=atoi(v[3]);
  // the picture's middle (towards the sun, +x) stays fairly open
  for(int i=0;i<150;i++){ float a=(rn()-.5f)*6.2832f,d=27000+66000*powf(rn(),.75f),big=powf(rn(),2.1f); float off=fabsf(a)*57.3f; float w=1300+4300*big*(d/60000+.35f),top=3000+8600*big*(.45f+.55f*d/90000); if(off<7){ top=BASE+700+600*rn(); w=1300; } else if(off<11) top=fminf(top,4200); tower(cosf(a)*d,sinf(a)*d,w,top,BASE); }
  for(int i=0;i<5;i++){ static const float A[5]={-31,-17,20,39,63},D[5]={46000,70000,52000,66000,44000},Wd[5]={4300,6200,4600,6800,4200},Tp[5]={8800,11200,9000,12200,8200}; float a=A[i]/57.3f; tower(cosf(a)*D[i],sinf(a)*D[i],Wd[i],Tp[i],BASE); tower(cosf(a+.07f)*D[i],sinf(a+.07f)*D[i],Wd[i]*.7f,Tp[i]*.62f,BASE); tower(cosf(a-.08f)*D[i]*.95f,sinf(a-.08f)*D[i]*.95f,Wd[i]*.6f,Tp[i]*.5f,BASE); }
  for(int i=0;i<26;i++){ float a=(rn()-.5f)*6.2832f,d=45000+40000*rn(),y=5200+2600*rn(),l=3000+9000*rn(); float t=a+1.2f+rn()*.7f; int n=6+l/900; for(int k=0;k<n;k++){ float u=((k+.5f)/n-.5f)*l*2; ball(cosf(a)*d+cosf(t)*u+rn()*900,y+rn()*240,sinf(a)*d+sinf(t)*u+rn()*900,260+330*rn()*(1-fabsf(u)/l)); } } fprintf(stderr,"towers\n");
  for(int q=4;q<c;q++){ float el=atof(v[q])/57.2958f; float sx=cosf(el),sy=sinf(el);
    #pragma omp parallel for schedule(dynamic,4)
    for(int k=0;k<NX;k++)for(int i=0;i<NX;i++)for(int j=0;j<NY;j++){ size_t o=IX(i,j,k); if(S[o]>420){L[o]=0;continue;} float x=(i-NX/2)*CL,y=j*CL,z=(k-NX/2)*CL,t=90,dt=150,od=0; for(int n=0;n<26;n++){ float X=x+sx*t,Y=y+sy*t; float s=smp(S,X,Y,z,1000); if(s<420)od+=dens(X,Y,z,s,0)*dt; t+=dt; dt*=1.17f; if(s>600){t+=s*.5f;} } L[o]=od; }
    fprintf(stderr,"light %s\n",v[q]);
    float*O=malloc(sizeof(float)*4*W*H);
    #pragma omp parallel for schedule(dynamic,8)
    for(int p=0;p<W;p++)for(int r=0;r<H;r++){ float a=((p+.5f)/W-.5f)*6.28319f,e=(-1+31*(1-(r+.5f)/H))/57.2958f; float dx=cosf(e)*cosf(a),dy=sinf(e),dz=cosf(e)*sinf(a); float t=19000+300*rn(),tr=1,R=0,A=0,B=0; float mu=dx*sx+dy*sy;
      while(t<99000&&tr>.012f){ float x=dx*t,y=dy*t+2,z=dz*t; if(y>NY*CL)break; float s=smp(S,x,y,z,1000); if(s>430){ t+=fmaxf(s-380,120); continue; } float st=70+t*.0009f; float d=dens(x,y,z,s,1);
        if(d>.004f){ float ex=expf(-d*st*.0115f); float l=smp(L,x,y,z,0);
          float sun=.62f*expf(-l*.0085f)+.27f*expf(-l*.0022f)+.11f*expf(-l*.0006f); sun*=(1-.55f*expf(-d*9))*1.25f; float am=.30f+.70f*ss(BASE-200,BASE+4200,y); am*=.45f+.55f*ss(-420,60,s); float k=tr*(1-ex); R+=k*sun; A+=k*am; B+=k*t; tr*=ex; }
        t+=st; }
      float al=1-tr; float*o=O+4*(r*W+p); if(al>.001f){o[0]=R/al;o[1]=A/al;o[2]=B/al/100000;}else{o[0]=o[1]=o[2]=0;} o[3]=al; }
    char f[99]; sprintf(f,"bank%d.raw",q-4); FILE*g=fopen(f,"wb"); u8*Q=malloc(4*W*H); for(int i=0;i<4*W*H;i++)Q[i]=cl((i&3)==3?O[i]:(i&3)==2?O[i]:sqrtf(cl(O[i],0,1)),0,1)*255+.5f; fwrite(Q,1,4*W*H,g); fclose(g); free(O); free(Q); fprintf(stderr,"drawn %s\n",f); }
}
