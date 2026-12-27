/* Landscape: rolling base, then water. Rain drops carve valleys, then flow is traced for rivers. */
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
static float h2(int x,int y){uint32_t h=(uint32_t)x*374761393u+(uint32_t)y*668265263u;h=(h^(h>>13))*1274126177u;return (float)((h^(h>>16))&0xffffff)/16777216.f;}
static float ns(float x,float y){int i=floorf(x),j=floorf(y);float f=x-i,g=y-j,u=f*f*f*(f*(f*6-15)+10),v=g*g*g*(g*(g*6-15)+10);float a=h2(i,j),b=h2(i+1,j),c=h2(i,j+1),d=h2(i+1,j+1);return a+(b-a)*u+(c-a)*v+(a-b-c+d)*u*v;}
float fbm(float x,float y,int o){float s=0,a=.5f,t=0;for(int i=0;i<o;i++){s+=a*ns(x,y);t+=a;a*=.5f;float q=x*1.62f-y*1.19f+17.1f;y=x*1.19f+y*1.62f+9.7f;x=q;}return s/t;}
void noise_map(float*o,int n,float sc,float ox,float oy,int oct){for(int j=0;j<n;j++)for(int i=0;i<n;i++)o[j*n+i]=fbm(i*sc+ox,j*sc+oy,oct);}
static float ss(float a,float b,float x){x=(x-a)/(b-a);x=x<0?0:x>1?1:x;return x*x*(3-2*x);}
void base(float*H,int n,float cell){float half=(n-1)*cell/2;for(int j=0;j<n;j++)for(int i=0;i<n;i++){float x=i*cell-half,z=j*cell-half;float wx=x+2600*(fbm(x/5200+3,z/5200,4)-.5f),wz=z+2600*(fbm(x/5200+71,z/5200+9,4)-.5f);
  float d=sqrtf(powf(wx/18200,2)+powf((wz+900)/15600,2)),coast=1-d+(fbm(x/3900+40,z/3900,5)-.5f)*.50f,land=ss(-.015f,.055f,coast);
  float r=sqrtf(x*x+z*z),hill=fbm(wx/6100+5,wz/6100+80,5),down=powf(hill,1.9f)*430*ss(.02f,.40f,coast)*(.12f+.88f*ss(2600,7600,r)),roll=(fbm(wx/1700+7,wz/1700,5)-.42f)*62*(.35f+.65f*ss(1600,4200,r));
  H[j*n+i]=-34+land*(58+down+roll);}}
void droplets(float*H,int n,int count,uint32_t seed){uint32_t s=seed;
#define R01 ((s=s*1664525u+1013904223u),(float)(s>>8)/16777216.f)
 for(int k=0;k<count;k++){float x=1+R01*(n-3),y=1+R01*(n-3),dx=0,dy=0,v=1,w=1,sed=0;for(int t=0;t<72;t++){int i=x,j=y;float u=x-i,q=y-j;float*p=H+j*n+i;float a=p[0],b=p[1],c=p[n],d=p[n+1];float gx=(b-a)*(1-q)+(d-c)*q,gy=(c-a)*(1-u)+(d-b)*u,h=a*(1-u)*(1-q)+b*u*(1-q)+c*(1-u)*q+d*u*q;dx=dx*.30f-gx*.70f;dy=dy*.30f-gy*.70f;float l=sqrtf(dx*dx+dy*dy);if(l<1e-5f)break;dx/=l;dy/=l;float nx=x+dx,ny=y+dy;if(nx<1||ny<1||nx>=n-2||ny>=n-2)break;int i2=nx,j2=ny;float u2=nx-i2,q2=ny-j2;float*p2=H+j2*n+i2;float h2_=p2[0]*(1-u2)*(1-q2)+p2[1]*u2*(1-q2)+p2[n]*(1-u2)*q2+p2[n+1]*u2*q2,dh=h2_-h;if(h<-3)break;float cap=fmaxf(-dh,.02f)*v*w*3.2f;
   if(sed>cap||dh>0){float dep=dh>0?fminf(dh,sed):(sed-cap)*.28f;sed-=dep;p[0]+=dep*(1-u)*(1-q);p[1]+=dep*u*(1-q);p[n]+=dep*(1-u)*q;p[n+1]+=dep*u*q;}
   else{float er=fminf((cap-sed)*.22f,-dh);for(int b2=-2;b2<=2;b2++)for(int a2=-2;a2<=2;a2++){int I=i+a2,J=j+b2;if(I<0||J<0||I>=n||J>=n)continue;float ww=fmaxf(0,2.6f-sqrtf((float)(a2*a2+b2*b2)))/22.5f;H[J*n+I]-=er*ww;}sed+=er;}
   v=sqrtf(fmaxf(.05f,v*v-dh*.35f));w*=.985f;x=nx;y=ny;}}}
/* water flow after filling hollows (priority flood) */
typedef struct{float h;int i;}Q;static Q*hp;static int hn;static void push(float h,int i){int k=hn++;while(k){int p=(k-1)/2;if(hp[p].h<=h)break;hp[k]=hp[p];k=p;}hp[k].h=h;hp[k].i=i;}static Q pop(void){Q r=hp[0],l=hp[--hn];int k=0;for(;;){int c=2*k+1;if(c>=hn)break;if(c+1<hn&&hp[c+1].h<hp[c].h)c++;if(hp[c].h>=l.h)break;hp[k]=hp[c];k=c;}hp[k]=l;return r;}
void flow(const float*H,int n,float*acc,int*to){int N=n*n;hp=malloc(sizeof(Q)*(N+8));hn=0;uint8_t*seen=calloc(N,1);int*ord=malloc(4*N),m=0;for(int i=0;i<N;i++){int x=i%n,y=i/n;to[i]=-1;if(H[i]<=0||x==0||y==0||x==n-1||y==n-1){seen[i]=1;push(H[i],i);}}
 while(hn){Q q=pop();ord[m++]=q.i;int x=q.i%n,y=q.i/n;for(int b=-1;b<=1;b++)for(int a=-1;a<=1;a++){int X=x+a,Y=y+b;if(X<0||Y<0||X>=n||Y>=n)continue;int k=Y*n+X;if(seen[k])continue;seen[k]=1;to[k]=q.i;push(fmaxf(H[k],q.h+1e-4f),k);}}
 for(int i=0;i<N;i++)acc[i]=1;for(int k=m-1;k>=0;k--){int i=ord[k];if(to[i]>=0)acc[to[i]]+=acc[i];}free(hp);free(seen);free(ord);}
/* 3D noise for clouds: Perlin-like shape mixed with cell noise, tileable */
static float hh(int x,int y,int z,int p,int s){x=((x%p)+p)%p;y=((y%p)+p)%p;z=((z%p)+p)%p;uint32_t h=x*374761393u+y*668265263u+z*2147483647u+s*1274126177u;h=(h^(h>>13))*1274126177u;h^=h>>16;h*=2246822519u;h^=h>>13;return (h&0xffffff)/16777216.f;}
static float worley(float x,float y,float z,int p,int s){x*=p;y*=p;z*=p;int i=floorf(x),j=floorf(y),k=floorf(z);float m=9;for(int c=-1;c<=1;c++)for(int b=-1;b<=1;b++)for(int a=-1;a<=1;a++){int X=i+a,Y=j+b,Z=k+c;float dx=X+hh(X,Y,Z,p,s)-x,dy=Y+hh(X,Y,Z,p,s+1)-y,dz=Z+hh(X,Y,Z,p,s+2)-z,d=dx*dx+dy*dy+dz*dz;if(d<m)m=d;}m=1-sqrtf(m);return m<0?0:m;}
static float vn(float x,float y,float z,int p,int s){x*=p;y*=p;z*=p;int i=floorf(x),j=floorf(y),k=floorf(z);float f=x-i,g=y-j,e=z-k;f=f*f*(3-2*f);g=g*g*(3-2*g);e=e*e*(3-2*e);float r=0;for(int c=0;c<2;c++)for(int b=0;b<2;b++)for(int a=0;a<2;a++)r+=(a?f:1-f)*(b?g:1-g)*(c?e:1-e)*hh(i+a,j+b,k+c,p,s);return r;}
void cloud3d(uint8_t*o,int n){for(int k=0;k<n;k++)for(int j=0;j<n;j++)for(int i=0;i<n;i++){float x=(i+.5f)/n,y=(j+.5f)/n,z=(k+.5f)/n;float pn=vn(x,y,z,4,1)*.5f+vn(x,y,z,8,2)*.27f+vn(x,y,z,16,3)*.15f+vn(x,y,z,32,4)*.08f;float w=worley(x,y,z,4,11)*.625f+worley(x,y,z,8,21)*.25f+worley(x,y,z,16,31)*.125f;float d=worley(x,y,z,8,41)*.55f+worley(x,y,z,16,51)*.30f+worley(x,y,z,28,61)*.15f;float a=pn+(1-pn)*w*.62f;a=(a-.32f)/.58f;a=a<0?0:a>1?1:a;o[(k*n*n+j*n+i)*2]=a*255;o[(k*n*n+j*n+i)*2+1]=fminf(1,d*1.15f)*255;}}
