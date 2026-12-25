/* All WebGL2 drawing. Nothing here affects how the aircraft flies.
 * Screen axes: X east, Y up, Z south. Everything is drawn relative to the camera so that
 * positions stay exact far from the airfield. */
(function (root) {
  'use strict';
  const WW = root.WW = root.WW || {};
  const SUN = (() => { const v = [-0.52, 0.60, 0.61], l = Math.hypot(...v); return v.map(x => x / l); })();
  const COMMON = `#version 300 es
precision highp float; precision highp int;
const vec3 SUN=vec3(${SUN.map(x => x.toFixed(5)).join(',')});
float hash(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
vec3 sky(vec3 d){float y=max(d.y,0.);vec3 c=mix(vec3(.60,.73,.88),vec3(.085,.225,.53),pow(y,.48));float s=max(dot(d,SUN),0.);c+=vec3(1.,.78,.5)*(.16*pow(s,6.)+.22*pow(s,60.));return c;}
vec3 air(vec3 c,float dist,vec3 d){float f=1.-exp(-pow(dist/31000.,1.35));vec3 h=normalize(vec3(d.x,max(d.y,.02)*.35,d.z));return mix(c,sky(h),f);}
vec3 tone(vec3 c){c*=.80;c=mix(vec3(dot(c,vec3(.3,.59,.11))),c,1.12);c=(c*(2.51*c+.03))/(c*(2.43*c+.59)+.14);return pow(clamp(c,0.,1.),vec3(1./2.2));}
`;
  const T_VS = COMMON + `
layout(location=0) in vec2 aP; uniform mat4 uVP; uniform vec3 uCam; uniform vec2 uOrg; uniform float uCell,uN; uniform highp sampler2D uH; uniform float uTx,uHalf;
out vec3 vR; out vec2 vW; out float vH;
float ht(vec2 w){vec2 t=clamp((vec2(w.x,-w.y)+uHalf)/uTx,0.,1022.99);ivec2 i=ivec2(t);vec2 f=t-vec2(i);return mix(mix(texelFetch(uH,i,0).r,texelFetch(uH,i+ivec2(1,0),0).r,f.x),mix(texelFetch(uH,i+ivec2(0,1),0).r,texelFetch(uH,i+ivec2(1,1),0).r,f.x),f.y);}
void main(){vec2 g=aP;float e=max(abs(g.x-uN*.5),abs(g.y-uN*.5))/(uN*.5);float m=clamp((e-.78)/.16,0.,1.);g-=fract(g*.5)*2.*m;
 vec2 w=uOrg+g*uCell;float h=ht(w);vH=h;vW=w;vR=vec3(w.x-uCam.x,max(h,0.)-uCam.y,w.y-uCam.z);gl_Position=uVP*vec4(vR,1.);}`;
  const T_FS = COMMON + `
in vec3 vR; in vec2 vW; in float vH; out vec4 o; uniform vec4 uHole; uniform sampler2D uF; uniform float uHalf,uSize,uTime; uniform vec3 uCam;
float line(float d,float w,float px){return 1.-smoothstep(w,w+px,d);}
void main(){ if(vW.x>uHole.x&&vW.x<uHole.z&&vW.y>uHole.y&&vW.y<uHole.w)discard;
 float dist=length(vR);vec3 V=vR/dist;vec4 F=texture(uF,(vec2(vW.x,-vW.y)+uHalf)/uSize);
 vec3 N;N.x=F.r*2.-1.;N.z=-(F.g*2.-1.);N.y=sqrt(max(.05,1.-N.x*N.x-N.z*N.z));N=normalize(N);
 float px=max(fwidth(vW.x),fwidth(vW.y))*1.1;
 float cs=smoothstep(.50,.66,noise(vW/2300.+uTime*.002)*.65+noise(vW/800.+3.)*.35);
 if(vH<=0.){ /* sea */
  float r=clamp(1.-px/18.,0.,1.);vec2 q=vW/9.;vec2 g=vec2(noise(q+uTime*.35)-noise(q+7.-uTime*.3),noise(q+19.-uTime*.32)-noise(q+31.+uTime*.28))*.20*r+vec2(noise(vW/70.+uTime*.05)-.5,noise(vW/70.+9.-uTime*.05)-.5)*.10;
  vec3 n=normalize(vec3(g.x,1.,g.y));float fr=.03+.97*pow(1.-max(dot(-V,n),0.),5.);vec3 R=reflect(V,n);R.y=abs(R.y);
  float dep=smoothstep(0.,-16.,vH);vec3 c=mix(vec3(.10,.27,.27),vec3(.018,.085,.135),dep);c*=mix(1.,.72,cs);
  c=mix(c,sky(R)*.92,min(fr,.75));c+=vec3(1.,.9,.7)*pow(max(dot(R,SUN),0.),220.)*2.2*(1.-cs);
  float foam=line(abs(vH+.55+.45*sin(uTime*.5+noise(vW/40.)*9.)),.30,.35)*step(-3.,vH);c=mix(c,vec3(.8,.85,.85),foam*.7);
  o=vec4(tone(air(c,dist,V)),1.);return;}
 vec2 p=vW+90.*vec2(noise(vW/1100.)-.5,noise(vW/1100.+50.)-.5);
 vec2 rc=floor(p/1050.);float a=hash(rc)*1.57;mat2 M=mat2(cos(a),-sin(a),sin(a),cos(a));vec2 q=M*p;
 vec2 s=vec2(170.+150.*hash(rc+4.),105.+90.*hash(rc+9.));vec2 id=floor(q/s),fr=fract(q/s);float k=hash(id+rc*7.3);
 vec3 c=k<.34?vec3(.135,.215,.055):k<.52?vec3(.20,.265,.08):k<.70?vec3(.44,.36,.155):k<.80?vec3(.255,.18,.115):k<.92?vec3(.105,.175,.05):vec3(.36,.345,.13);
 c*=.86+.28*hash(id+3.1);
 float rows=sin(q.x*2.1+k*6.)*clamp(1.-px*1.6,0.,1.);c*=1.+rows*.07*step(.34,k);
 float big=F.a;c*=.80+.42*big;c*=.90+.20*noise(vW/23.)*clamp(1.-px/14.,0.,1.)+.08*noise(vW/3.1)*clamp(1.-px/2.,0.,1.);
 vec2 ed=min(fr,1.-fr)*s;float he=min(ed.x,ed.y);c=mix(c,vec3(.045,.085,.022)*(.8+.5*noise(vW/6.)),line(he,1.9,px*1.3)*clamp(1.6-px/9.,.35,1.)*.95);
 vec2 rf=fract(p/1050.);float rd=min(min(rf.x,1.-rf.x),min(rf.y,1.-rf.y))*1050.;c=mix(c,vec3(.34,.31,.25),line(rd,2.8,px)*clamp(2.-px/7.,.3,1.));
 float hill=smoothstep(170.,330.,vH+60.*big);c=mix(c,mix(vec3(.17,.17,.07),vec3(.23,.19,.13),noise(vW/90.))*(.8+.4*noise(vW/17.)),hill);
 float ff=F.b+(noise(vW/38.)-.5)*.55*(1.-abs(F.b*2.-1.));float fo=smoothstep(.45,.55,ff);
 c=mix(c,vec3(.030,.062,.018)*(.65+.8*noise(vW/9.)*clamp(1.-px/9.,0.,1.)+.35*noise(vW/60.)),fo);
 c=mix(c,vec3(.50,.44,.31)*(.85+.2*noise(vW/8.)),1.-smoothstep(1.6,5.5,vH+2.*noise(vW/30.)));
 /* airfield */
 vec2 w=vec2(vW.x,-vW.y);float inF=1.-smoothstep(560.,700.,max(abs(w.x)*1.5,abs(w.y)*.66));
 if(inF>0.){vec3 gr=vec3(.135,.190,.066)*(.84+.3*noise(vW/60.)+.10*noise(vW/4.)*clamp(1.-px/3.,0.,1.));gr*=1.+.05*sign(sin(w.x*.35))*clamp(1.-px/8.,0.,1.);c=mix(c,gr,inF);
  float ry=abs(w.y)-750.,rx=abs(w.x)-23.;float run=line(max(rx,ry),0.,px);
  float tax=min(max(abs(w.x-105.)-8.,abs(w.y)-690.),min(max(abs(w.x-52.)-60.,abs(abs(w.y)-680.)-8.),max(abs(w.x-160.)-62.,abs(w.y+190.)-190.)));float tx=line(tax,0.,px);
  vec3 con=vec3(.33,.325,.30)*(.86+.18*noise(w/7.)+.12*noise(w/47.));con*=1.-.16*line(min(abs(mod(w.y,12.)-6.),abs(mod(w.x+6.,12.)-6.)),.05,px)*clamp(1.-px*2.,0.,1.);
  c=mix(c,con*1.02,tx);vec3 ru=con*.80;ru*=1.-.33*exp(-pow(w.x/8.,2.))*smoothstep(330.,560.,abs(w.y));
  float mk=line(abs(w.x),.5,px)*step(.5,fract(w.y/60.))*step(abs(w.y),620.);mk=max(mk,line(abs(abs(w.x)-22.),.35,px));
  float b=mod(abs(w.x)-3.,4.);mk=max(mk,step(abs(abs(w.y)-715.),20.)*step(3.,abs(w.x))*step(abs(w.x),19.)*line(abs(b-1.),.9,px));
  ru=mix(ru,vec3(.72),mk*.75);c=mix(c,ru,run);}
 float L=max(dot(N,SUN),0.)*mix(1.,.34,cs);vec3 lit=c*(vec3(1.75,1.58,1.30)*L+vec3(.30,.40,.56)*(.65+.35*N.y));
 o=vec4(tone(air(lit,dist,V)),1.);}`;
  const S_VS = COMMON + `layout(location=0) in vec2 aP;uniform mat4 uInv;out vec3 vD;void main(){vec4 a=uInv*vec4(aP,1.,1.);vD=a.xyz/a.w;gl_Position=vec4(aP,.99999,1.);}`;
  const S_FS = COMMON + `in vec3 vD;out vec4 o;void main(){vec3 d=normalize(vD);vec3 c=sky(d);float s=dot(d,SUN);c+=vec3(9.,8.,6.5)*smoothstep(.99992,.99997,s);
 if(d.y>.03){vec2 p=d.xz/(d.y+.12)*1.5;float n=noise(p*vec2(1.2,3.8)+4.)*.5+noise(p*vec2(3.,8.))*.3+noise(p*vec2(7.,19.))*.2;c=mix(c,vec3(.86,.9,.95),smoothstep(.55,.95,n)*.45*smoothstep(.03,.25,d.y));}
 o=vec4(tone(c),1.);}`;
  const O_VS = COMMON + `layout(location=0) in vec3 aP;layout(location=1) in vec3 aN;layout(location=2) in vec4 aC;layout(location=3) in vec4 iP;layout(location=4) in vec4 iS;
uniform mat4 uVP;uniform vec3 uOff;out vec3 vR,vN,vC;void main(){float c=cos(iP.w),s=sin(iP.w);vec3 p=aP*iS.xyz;p=vec3(p.x*c+p.z*s,p.y,-p.x*s+p.z*c);vec3 n=aN/iS.xyz;n=vec3(n.x*c+n.z*s,n.y,-n.x*s+n.z*c);
 vR=p+iP.xyz+uOff;vN=normalize(n);vC=mix(aC.rgb,aC.rgb*(.55+.9*vec3(iS.w,fract(iS.w*7.3)*.5+.35,fract(iS.w*3.7)*.5+.3)),aC.a);gl_Position=uVP*vec4(vR,1.);}`;
  const O_FS = COMMON + `in vec3 vR,vN,vC;out vec4 o;uniform float uLeaf;uniform vec3 uCam;void main(){vec3 N=normalize(vN);float d=length(vR);vec3 vCc=vC;if(uLeaf>.5){vec3 w=vR+uCam;float n=noise(w.xz*1.7+w.y*1.3)*.6+noise(w.zy*3.9+w.x*2.)*.4;n=mix(.5,n,clamp(1.6-d/420.,0.,1.));vCc*=.45+1.1*n;N=normalize(N+(n-.5)*1.3*vec3(1.,.4,-1.));}float L=max(dot(N,SUN),0.);vec3 c=vCc*(vec3(1.75,1.58,1.3)*L+vec3(.30,.40,.56)*(.6+.4*N.y));o=vec4(tone(air(c,d,vR/d)),1.);}`;
  const P_VS = COMMON + `layout(location=0) in vec3 aP;layout(location=1) in vec3 aN;layout(location=2) in float aM;uniform mat4 uVP;uniform mat4 uM,uPart;uniform vec4 uFlat;out vec3 vR,vN,vL,vLN;out float vM;
void main(){vec4 l=uPart*vec4(aP,1.);vL=l.xyz;vLN=mat3(uPart)*aN;vN=mat3(uM)*vLN;vR=(uM*l).xyz;if(uFlat.w>0.){float t=(vR.y-uFlat.y)/SUN.y;vR-=SUN*t;vR.y+=.04;}vM=aM;gl_Position=uVP*vec4(vR,1.);}`;
  /* The paint scheme is worked out from the position on the airframe: stripes, stars, panel lines. */
  const P_FS = COMMON + `in vec3 vR,vN,vL,vLN;in float vM;out vec4 o;uniform vec4 uFlat;uniform float uAlpha,uInside;
float star(vec2 p){p.x=abs(p.x);const vec2 k1=vec2(.809017,-.587785),k2=vec2(-.809017,-.587785);p-=2.*max(dot(k1,p),0.)*k1;p-=2.*max(dot(k2,p),0.)*k2;p.x=abs(p.x);p.y-=1.;vec2 ba=.40*vec2(.587785,.809017)-vec2(0,1);float h=clamp(dot(p,ba)/dot(ba,ba),0.,1.);return length(p-ba*h)*sign(p.y*ba.x-p.x*ba.y);}
vec4 insignia(vec2 p){float px=fwidth(p.x)+fwidth(p.y);float bar=max(abs(p.x)-2.,abs(p.y)-.26),ci=length(p)-1.,ub=min(bar,ci)-.13;vec3 bl=vec3(.012,.026,.075),wh=vec3(.76);
 vec3 c=bl;c=mix(c,wh,1.-smoothstep(0.,px,bar));c=mix(c,bl,1.-smoothstep(0.,px,ci));c=mix(c,wh,1.-smoothstep(0.,px,star(p/.99)));return vec4(c,1.-smoothstep(0.,px,ub));}
void main(){ if(uFlat.w>0.){o=vec4(0.,.01,.02,uFlat.w);return;}
 vec3 N=normalize(vN),LN=normalize(vLN);float d=length(vR);vec3 V=vR/d;if(dot(N,V)>0.){N=-N;LN=-LN;}
 float m=floor(vM+.5);if(uInside>.5&&m<.5&&vL.z>-.16&&vL.z<1.9&&vL.y>-.45&&abs(vL.x)<.455)discard;vec3 c=vec3(.50,.51,.52);float metal=.75,gloss=48.,al=1.;float px=fwidth(vL.x)+fwidth(vL.z)+fwidth(vL.y);
 if(m<.5||m>.5&&m<1.5){ /* 0 fuselage, 1 wings and tail */
  float pl=0.;if(m<.5){pl=min(abs(mod(vL.z+.22,.62)-.31),abs(vL.y-.12)+step(1.6,vL.z));}else pl=min(abs(mod(abs(vL.x),.66)-.33),abs(vL.z-.42));
  float t=.9+.12*hash(floor(m<.5?vec2(vL.z/.62+.355,step(.12,vL.y)):vec2(abs(vL.x)/.66,step(.42,vL.z))));c*=t;c*=1.-.42*(1.-smoothstep(.004,.004+px,pl))*clamp(1.-px*9.,0.,1.);
  if(m<.5){ if(vL.z<-.35&&vL.y>.30-.02*vL.z&&abs(vL.x)<.42){c=vec3(.068,.075,.040);metal=.05;gloss=8.;}
   if(vL.z<-2.02){c=vec3(.62,.46,.03);metal=.08;}
   float st=(vL.z-2.35)/.24;if(st>0.&&st<5.){c=mod(floor(st),2.)<1.?vec3(.70):vec3(.022);metal=.04;gloss=10.;if(vL.y>.36&&false)c=c;}
   if(abs(LN.x)>.35){vec4 i=insignia(vec2((vL.z-1.72)/.30,(vL.y-.10)/.30));c=mix(c,i.rgb,i.a);metal*=1.-i.a;}
  } else { float ax=abs(vL.x);bool wing=vL.z<2.5;
   if(wing){float st=(ax-1.75)/.29;if(st>0.&&st<5.){c=mod(floor(st),2.)<1.?vec3(.70):vec3(.022);metal=.04;gloss=10.;}
    bool up=LN.y>0.;if((up&&vL.x<0.)||(!up&&vL.x>0.)){vec4 i=insignia(vec2(-(ax-4.05)*sign(vL.x)/.50,-(vL.z-.10)/.50));c=mix(c,i.rgb,i.a);metal*=1.-i.a;}
    if(up&&ax<.95&&ax>.0&&vL.z<.6){c*=.55;}}
   if(vL.z>4.&&abs(LN.x)>.6&&vL.y>.5){float k=(vL.y-1.12)/.16;if(k>0.&&k<1.){c=vec3(.62,.46,.03);metal=.05;}}
  } }
 else if(m<2.5){c=vec3(.012);metal=.1;gloss=20.;} /* black: blades, tyres, intake */
 else if(m<3.5){vec3 R=reflect(V,N);float f=.05+.75*pow(1.-max(dot(-V,N),0.),4.);c=sky(vec3(R.x,abs(R.y),R.z));float s=pow(max(dot(R,SUN),0.),300.)*3.;o=vec4(tone(c+s),f*.9+min(s,.5)+.05);return;}
 else if(m<4.5){c=vec3(.62,.46,.03);metal=.1;}
 else if(m<5.5){c=vec3(.13,.17,.09);metal=.05;gloss=12.;} /* cockpit green */
 else if(m<6.5){c=vec3(.10,.065,.035);metal=.02;gloss=6.;} /* leather */
 else if(m<7.5){float r=length(vL.xy);float w=.5+.5*sin(atan(vL.y,vL.x)*4.);o=vec4(tone(vec3(.035)+vec3(.5,.38,.03)*smoothstep(1.62,1.64,r)),(r>.3?.16:0.)*uAlpha*(.7+.6*w*w)*smoothstep(1.70,1.68,r));return;}
 else if(m<8.5){c=vec3(.028,.030,.028);metal=.05;gloss=14.;}
 float L=max(dot(N,SUN),0.);if(uInside>.5&&m>4.5)L*=.55;vec3 R=reflect(V,N);vec3 env=R.y>0.?sky(R):mix(vec3(.62,.74,.86),vec3(.13,.16,.08),smoothstep(0.,-.25,R.y));
 vec3 dif=c*(vec3(1.75,1.58,1.3)*L+(N.y>0.?vec3(.32,.42,.56):vec3(.24,.27,.22))*(.75+.25*abs(N.y)));float fr=.55+.45*pow(1.-max(dot(-V,N),0.),3.);
 vec3 sp=vec3(1.,.93,.8)*pow(max(dot(R,SUN),0.),gloss)*(.25+metal)*1.3;
 o=vec4(tone(mix(dif,env*c*1.75*fr+dif*.25,metal*.72)+sp),1.);}`;
  const C_VS = COMMON + `layout(location=0) in vec2 aP;layout(location=1) in vec4 iP;layout(location=2) in vec4 iK;uniform mat4 uVP;uniform vec3 uOff,uR,uU;out vec2 vT;out vec3 vR;out vec2 vK;
void main(){vec3 c=iP.xyz+uOff;float s=sin(iK.y),k=cos(iK.y);vec2 q=vec2(aP.x*k-aP.y*s,aP.x*s+aP.y*k);vR=c+(uR*q.x+uU*q.y)*iP.w;vT=(aP*.5+.5)*.5+.5*vec2(mod(iK.z,2.),floor(iK.z*.5));vK=vec2(iK.x+aP.y*0.,iP.w);
 vK.x=clamp(iK.x+.16*(q.y),0.,1.);gl_Position=uVP*vec4(vR,1.);}`;
  const C_FS = COMMON + `in vec2 vT;in vec3 vR;in vec2 vK;out vec4 o;uniform sampler2D uT;void main(){vec4 t=texture(uT,vT);float d=length(vR);vec3 V=vR/d;float b=pow(max(dot(V,SUN),0.),5.);vec3 c=mix(vec3(.44,.52,.63),vec3(1.12,1.09,1.03),vK.x*(.72+.28*t.r)+b*.25);float al=t.a*smoothstep(vK.y*.15,vK.y*.95,d)*.92;if(al<.004)discard;o=vec4(tone(air(c,d*.8,V)),al);}`;
  const Q_VS = COMMON + `layout(location=0) in vec2 aP;uniform mat4 uVP;uniform vec3 uC,uX,uY;out vec2 vT;void main(){vT=vec2(aP.x*.5+.5,.5-aP.y*.5);gl_Position=uVP*vec4(uC+uX*aP.x+uY*aP.y,1.);}`;
  const Q_FS = `#version 300 es
precision highp float;in vec2 vT;out vec4 o;uniform sampler2D uT;uniform float uA;void main(){vec4 c=texture(uT,vT);o=vec4(c.rgb*uA,c.a);}`;

  const M4 = {
    mul(a, b) { const o = new Float32Array(16); for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) { let s = 0; for (let k = 0; k < 4; k++) s += a[k * 4 + r] * b[c * 4 + k]; o[c * 4 + r] = s; } return o; },
    persp(fov, asp, n, f) { const t = 1 / Math.tan(fov / 2), o = new Float32Array(16); o[0] = t / asp; o[5] = t; o[10] = (f + n) / (n - f); o[11] = -1; o[14] = 2 * f * n / (n - f); return o; },
    invert(m) { const o = new Float32Array(16), a = m, b = []; b[0] = a[0] * a[5] - a[1] * a[4]; b[1] = a[0] * a[6] - a[2] * a[4]; b[2] = a[0] * a[7] - a[3] * a[4]; b[3] = a[1] * a[6] - a[2] * a[5]; b[4] = a[1] * a[7] - a[3] * a[5]; b[5] = a[2] * a[7] - a[3] * a[6]; b[6] = a[8] * a[13] - a[9] * a[12]; b[7] = a[8] * a[14] - a[10] * a[12]; b[8] = a[8] * a[15] - a[11] * a[12]; b[9] = a[9] * a[14] - a[10] * a[13]; b[10] = a[9] * a[15] - a[11] * a[13]; b[11] = a[10] * a[15] - a[11] * a[14];
      const d = 1 / (b[0] * b[11] - b[1] * b[10] + b[2] * b[9] + b[3] * b[8] - b[4] * b[7] + b[5] * b[6]);
      o[0] = (a[5] * b[11] - a[6] * b[10] + a[7] * b[9]) * d; o[1] = (a[2] * b[10] - a[1] * b[11] - a[3] * b[9]) * d; o[2] = (a[13] * b[5] - a[14] * b[4] + a[15] * b[3]) * d; o[3] = (a[10] * b[4] - a[9] * b[5] - a[11] * b[3]) * d; o[4] = (a[6] * b[8] - a[4] * b[11] - a[7] * b[7]) * d; o[5] = (a[0] * b[11] - a[2] * b[8] + a[3] * b[7]) * d; o[6] = (a[14] * b[2] - a[12] * b[5] - a[15] * b[1]) * d; o[7] = (a[8] * b[5] - a[10] * b[2] + a[11] * b[1]) * d; o[8] = (a[4] * b[10] - a[5] * b[8] + a[7] * b[6]) * d; o[9] = (a[1] * b[8] - a[0] * b[10] - a[3] * b[6]) * d; o[10] = (a[12] * b[4] - a[13] * b[2] + a[15] * b[0]) * d; o[11] = (a[9] * b[2] - a[8] * b[4] - a[11] * b[0]) * d; o[12] = (a[5] * b[7] - a[4] * b[9] - a[6] * b[6]) * d; o[13] = (a[0] * b[9] - a[1] * b[7] + a[2] * b[6]) * d; o[14] = (a[13] * b[1] - a[12] * b[3] - a[14] * b[0]) * d; o[15] = (a[8] * b[3] - a[9] * b[1] + a[10] * b[0]) * d; return o; },
    id() { const o = new Float32Array(16); o[0] = o[5] = o[10] = o[15] = 1; return o; },
    /* rotation by angle about an axis through a point */
    hinge(p, ax, an) { const l = Math.hypot(...ax), [x, y, z] = ax.map(v => v / l), c = Math.cos(an), s = Math.sin(an), t = 1 - c, o = M4.id(); o[0] = t * x * x + c; o[1] = t * x * y + s * z; o[2] = t * x * z - s * y; o[4] = t * x * y - s * z; o[5] = t * y * y + c; o[6] = t * y * z + s * x; o[8] = t * x * z + s * y; o[9] = t * y * z - s * x; o[10] = t * z * z + c; for (let i = 0; i < 3; i++) o[12 + i] = p[i] - (o[i] * p[0] + o[4 + i] * p[1] + o[8 + i] * p[2]); return o; }
  };

  function create(canvas, world, model) {
    const gl = canvas.getContext('webgl2', { antialias: true, alpha: false, stencil: true, powerPreference: 'high-performance' });
    if (!gl) return null;
    function prog(vs, fs) {
      const p = gl.createProgram(); for (const [t, s] of [[gl.VERTEX_SHADER, vs], [gl.FRAGMENT_SHADER, fs]]) { const h = gl.createShader(t); gl.shaderSource(h, s); gl.compileShader(h); if (!gl.getShaderParameter(h, gl.COMPILE_STATUS)) throw new Error('Shader: ' + gl.getShaderInfoLog(h)); gl.attachShader(p, h); }
      gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error('Link: ' + gl.getProgramInfoLog(p));
      const u = {}, n = gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS); for (let i = 0; i < n; i++) { const a = gl.getActiveUniform(p, i); u[a.name] = gl.getUniformLocation(p, a.name); } return { p, u };
    }
    const P = { terrain: prog(T_VS, T_FS), sky: prog(S_VS, S_FS), obj: prog(O_VS, O_FS), plane: prog(P_VS, P_FS), cloud: prog(C_VS, C_FS), quad: prog(Q_VS, Q_FS) };
    const buf = (d, t) => { const b = gl.createBuffer(); gl.bindBuffer(t || gl.ARRAY_BUFFER, b); gl.bufferData(t || gl.ARRAY_BUFFER, d, gl.STATIC_DRAW); return b; };
    const vao = f => { const v = gl.createVertexArray(); gl.bindVertexArray(v); f(); gl.bindVertexArray(null); return v; };
    const attr = (i, n, st, of, div) => { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, n, gl.FLOAT, false, st * 4, of * 4); if (div) gl.vertexAttribDivisor(i, 1); };

    /* terrain: one grid drawn at 9 scales around the camera */
    const GN = 96, gv = []; for (let j = 0; j <= GN; j++) for (let i = 0; i <= GN; i++) gv.push(i, j);
    const gi = []; for (let j = 0; j < GN; j++) for (let i = 0; i < GN; i++) { const a = j * (GN + 1) + i; gi.push(a, a + GN + 1, a + 1, a + 1, a + GN + 1, a + GN + 2); }
    const gridV = vao(() => { buf(new Float32Array(gv)); attr(0, 2, 2, 0); buf(new Uint32Array(gi), gl.ELEMENT_ARRAY_BUFFER); });
    const fullV = vao(() => { buf(new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1])); attr(0, 2, 2, 0); });
    const tex = (f) => { const t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t); f(); return t; };
    const par = (mi, ma, wr) => { gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, mi); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, ma); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, wr); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, wr); };
    const hTex = tex(() => { gl.texImage2D(gl.TEXTURE_2D, 0, gl.R32F, world.N, world.N, 0, gl.RED, gl.FLOAT, world.H); par(gl.NEAREST, gl.NEAREST, gl.CLAMP_TO_EDGE); });
    const fTex = tex(() => { gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, world.N, world.N, 0, gl.RGBA, gl.UNSIGNED_BYTE, world.F); gl.generateMipmap(gl.TEXTURE_2D); par(gl.LINEAR_MIPMAP_LINEAR, gl.LINEAR, gl.CLAMP_TO_EDGE); });

    /* trees and buildings */
    function mesh(tris) { const a = []; for (const [p, c, tint] of tris) { const [A, B, C] = p, u = B.map((v, i) => v - A[i]), w = C.map((v, i) => v - A[i]), n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]], l = Math.hypot(...n) || 1; for (const v of p) a.push(...v, n[0] / l, n[1] / l, n[2] / l, ...c, tint); } return new Float32Array(a); }
    const quad = (a, b, c, d, col, t) => [[[a, b, c], col, t], [[a, c, d], col, t]];
    function boxTris(x, y0, y1, z, col, t) { const v = (i, j, k) => [i * x, j ? y1 : y0, k * z]; return [...quad(v(-1, 0, 1), v(1, 0, 1), v(1, 1, 1), v(-1, 1, 1), col, t), ...quad(v(1, 0, -1), v(-1, 0, -1), v(-1, 1, -1), v(1, 1, -1), col, t), ...quad(v(1, 0, 1), v(1, 0, -1), v(1, 1, -1), v(1, 1, 1), col, t), ...quad(v(-1, 0, -1), v(-1, 0, 1), v(-1, 1, 1), v(-1, 1, -1), col, t), ...quad(v(-1, 1, 1), v(1, 1, 1), v(1, 1, -1), v(-1, 1, -1), col, t)]; }
    const WALL = [0.42, 0.36, 0.28], ROOF = [0.26, 0.10, 0.06];
    const roof = (e, h0, h1, col) => [...quad([-0.5 - e, h0, 0.5 + e], [0.5 + e, h0, 0.5 + e], [0.5 + e, h1, 0], [-0.5 - e, h1, 0], col, 0.35), ...quad([0.5 + e, h0, -0.5 - e], [-0.5 - e, h0, -0.5 - e], [-0.5 - e, h1, 0], [0.5 + e, h1, 0], col, 0.35), [[[0.5, h0, 0.5], [0.5, h0, -0.5], [0.5, h1, 0]], WALL, 0.4], [[[-0.5, h0, -0.5], [-0.5, h0, 0.5], [-0.5, h1, 0]], WALL, 0.4]];
    const arch = []; for (let i = 0; i < 10; i++) { const a = Math.PI * i / 10, b = Math.PI * (i + 1) / 10, p = t => [-Math.cos(t) * 0.5, Math.sin(t)]; const [x0, y0] = p(a), [x1, y1] = p(b); arch.push(...quad([x0, y0, 0.5], [x1, y1, 0.5], [x1, y1, -0.5], [x0, y0, -0.5], [0.15, 0.17, 0.10], 0)); for (const z of [0.5, -0.5]) arch.push([[[0, 0, z], [x0, y0, z], [x1, y1, z]].sort(() => 0), [0.06, 0.065, 0.05], 0]); }
    const blob = []; { const ring = (y, r, o) => [...Array(6)].map((_, i) => [Math.cos((i + o) * 1.0472) * r * (0.85 + 0.3 * world.hash(i, o * 9 | 0)), y, Math.sin((i + o) * 1.0472) * r * (0.85 + 0.3 * world.hash(i + 9, o * 9 | 0))]); const R = [ring(0.06, 0.05, 0), ring(0.16, 0.38, 0), ring(0.42, 0.52, 0.5), ring(0.72, 0.38, 0), ring(0.92, 0.16, 0.5), [...Array(6)].map(() => [0.02, 0.97, 0])], G = [[0.038, 0.062, 0.022], [0.045, 0.078, 0.024], [0.075, 0.125, 0.036], [0.098, 0.152, 0.045], [0.115, 0.175, 0.052]]; for (let l = 0; l < 5; l++) for (let i = 0; i < 6; i++) { const j = (i + 1) % 6; blob.push(...quad(R[l][i], R[l + 1][i], R[l + 1][j], R[l][j], G[l], 0.5)); } }
    const KIND = { house: mesh([...boxTris(0.5, -0.3, 0.6, 0.5, WALL, 0.4), ...roof(0.06, 0.55, 1.15, ROOF)]), tower: mesh([...boxTris(0.5, 0, 0.7, 0.5, [0.34, 0.31, 0.26], 0), ...[0, 1, 2, 3].map(i => { const c = [[-0.55, 0.55], [0.55, 0.55], [0.55, -0.55], [-0.55, -0.55]], a = c[i], b = c[(i + 1) % 4]; return [[[a[0], 0.7, a[1]], [b[0], 0.7, b[1]], [0, 1.1, 0]], [0.10, 0.10, 0.11], 0]; })]), hangar: mesh(arch), block: mesh([...boxTris(0.5, 0, 0.62, 0.5, [0.44, 0.44, 0.40], 0), ...boxTris(0.34, 0.62, 1, 0.34, [0.10, 0.13, 0.15], 0)]), tree: (() => { const a = mesh(blob); for (let i = 0; i < a.length; i += 10) { const x = a[i], y = (a[i + 1] - 0.42) * 0.8 + 0.12, z = a[i + 2], l = Math.hypot(x, y, z); a[i + 3] = x / l; a[i + 4] = y / l; a[i + 5] = z / l; } return a; })() };
    const sets = {};
    function setInstances(k, arr) { const s = sets[k] || (sets[k] = { ib: gl.createBuffer(), n: 0 }); gl.bindBuffer(gl.ARRAY_BUFFER, s.ib); gl.bufferData(gl.ARRAY_BUFFER, arr, gl.DYNAMIC_DRAW); s.n = arr.length / 8; if (!s.v) { s.count = KIND[k].length / 10; s.v = vao(() => { buf(KIND[k]); attr(0, 3, 10, 0); attr(1, 3, 10, 3); attr(2, 4, 10, 6); gl.bindBuffer(gl.ARRAY_BUFFER, s.ib); attr(3, 4, 8, 0, 1); attr(4, 4, 8, 4, 1); }); } }
    for (const k of ['house', 'tower', 'hangar', 'block']) setInstances(k, new Float32Array(world.boxes.filter(b => b.kind === k).flatMap(b => [b.e, b.h, -b.n, b.yaw, b.s[0], b.s[1], b.s[2], b.tint])));
    let treeAt = null; const treeOrg = [0, 0];
    function plantTrees(e, n) {
      if (treeAt && Math.hypot(treeAt[0] - e, treeAt[1] - n) < 350) return; treeAt = [e, n]; const S = 27, R = 2500, a = [], ci = Math.round(e / S), cj = Math.round(n / S), m = R / S | 0; treeOrg[0] = ci * S; treeOrg[1] = cj * S;
      for (let j = -m; j <= m; j++) for (let i = -m; i <= m; i++) { const d = i * i + j * j; if (d > m * m) continue; const x = ci + i, y = cj + j, h = world.hash(x, y), te = (x + (world.hash(x + 991, y) - 0.5) * 0.9) * S, tn = (y + (world.hash(x, y + 773) - 0.5) * 0.9) * S, f = world.forest(te, tn); if (!(f > 0.42 && h < 0.92) && !(h < 0.022 && Math.hypot(te * 1.7, tn) > 1050)) continue; if (d > m * m * 0.36 && h > 0.5 && f > 0.42) continue; const g = world.sample(te, tn); if (g < 5 || g > 330) continue; const s = 8 + 8 * world.hash(x + 5, y + 5); a.push(te - treeOrg[0], g - 0.5, -(tn - treeOrg[1]), h * 60, s * 0.95, s, s * 0.95, world.hash(x + 31, y)); }
      setInstances('tree', new Float32Array(a));
    }

    /* aircraft parts */
    const parts = {}; for (const k in model.parts) { const p = model.parts[k]; parts[k] = { n: p.data.length / 7, hinge: p.hinge, v: vao(() => { buf(p.data); attr(0, 3, 7, 0); attr(1, 3, 7, 3); attr(2, 1, 7, 6); }) }; }

    /* clouds */
    const puffTex = tex(() => {
      const S = 256, c = document.createElement('canvas'); c.width = c.height = S; const x = c.getContext('2d'), im = x.createImageData(S, S), D = im.data;
      for (let q = 0; q < 4; q++) for (let j = 0; j < 128; j++) for (let i = 0; i < 128; i++) { const u = (i - 63.5) / 64, v = (j - 63.5) / 64, r = Math.hypot(u, v); let n = 0, a = 0.5, f = 3.2; for (let o = 0; o < 4; o++) { n += a * world.noise(u * f + 20 + q * 31, v * f + 50); a *= 0.5; f *= 2.1; } const e = Math.max(0, Math.min(1, (1.0 - r - (n - 0.30) * 0.75) * 2.3)), k = ((j + (q >> 1) * 128) * S + i + (q & 1) * 128) * 4; D[k] = D[k + 1] = D[k + 2] = 120 + n * 145; D[k + 3] = r > 0.98 ? 0 : 255 * e * e * (3 - 2 * e); }
      x.putImageData(im, 0, 0); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, false); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, im); gl.generateMipmap(gl.TEXTURE_2D); par(gl.LINEAR_MIPMAP_LINEAR, gl.LINEAR, gl.CLAMP_TO_EDGE);
    });
    const cBuf = gl.createBuffer(), cArr = new Float32Array(world.puffs.length * 8), cloudV = vao(() => { buf(new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1])); attr(0, 2, 2, 0); gl.bindBuffer(gl.ARRAY_BUFFER, cBuf); gl.bufferData(gl.ARRAY_BUFFER, cArr.byteLength, gl.DYNAMIC_DRAW); attr(1, 4, 8, 0, 1); attr(2, 4, 8, 4, 1); });
    const order = world.puffs.map((p, i) => ({ i, d: 0 })); let sorted = -1;
    function sortClouds(c, t) { if (sorted >= 0 && t - sorted < 0.25 && t >= sorted) return; sorted = t; for (const o of order) { const p = world.puffs[o.i]; o.d = (p.e - c[0]) ** 2 + (p.h - c[1]) ** 2 + (-p.n - c[2]) ** 2; } order.sort((a, b) => b.d - a.d); order.forEach((o, k) => { const p = world.puffs[o.i]; cArr.set([p.e, p.h, -p.n, p.r, p.lit, p.rot, p.kind, 0], k * 8); }); gl.bindBuffer(gl.ARRAY_BUFFER, cBuf); gl.bufferSubData(gl.ARRAY_BUFFER, 0, cArr); }

    const canvasTex = () => ({ t: tex(() => par(gl.LINEAR, gl.LINEAR, gl.CLAMP_TO_EDGE)) });
    const panelTex = canvasTex(), sightTex = canvasTex();
    function upload(T, c) { gl.bindTexture(gl.TEXTURE_2D, T.t); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, c); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, false); T.ok = true; }
    { const c = document.createElement('canvas'); c.width = c.height = 512; const x = c.getContext('2d'); x.strokeStyle = x.fillStyle = 'rgba(255,190,70,.95)'; x.shadowColor = 'rgba(255,140,20,.8)'; x.shadowBlur = 6; x.lineWidth = 4; x.beginPath(); x.arc(256, 256, 150, 0, 7); x.stroke(); x.beginPath(); x.arc(256, 256, 5, 0, 7); x.fill(); for (let i = 0; i < 4; i++) { x.beginPath(); const a = i * Math.PI / 2; x.moveTo(256 + 150 * Math.cos(a), 256 + 150 * Math.sin(a)); x.lineTo(256 + 190 * Math.cos(a), 256 + 190 * Math.sin(a)); x.stroke(); } upload(sightTex, c); }

    function use(p) { gl.useProgram(p.p); return p.u; }
    function drawPlane(pl, vp, cam, flat, only) {
      const u = use(P.plane), M = pl.matrix, m = new Float32Array(M); m[12] = pl.pos[0] - cam[0]; m[13] = pl.pos[1] - cam[1]; m[14] = pl.pos[2] - cam[2];
      gl.uniformMatrix4fv(u.uVP, false, vp); gl.uniformMatrix4fv(u.uM, false, m); gl.uniform4f(u.uFlat, 0, flat ? flat.y - cam[1] : 0, 0, flat ? flat.a : 0); gl.uniform1f(u.uInside, pl.inside ? 1 : 0);
      const A = pl.anim, hin = (k, an) => M4.hinge(parts[k].hinge.p, parts[k].hinge.a, an);
      const list = [['body', null], ['ailL', hin('ailL', A.ail * 0.26)], ['ailR', hin('ailR', -A.ail * 0.26)], ['flapL', hin('flapL', A.flap * 0.82)], ['flapR', hin('flapR', A.flap * 0.82)], ['elev', hin('elev', -A.elev * 0.45)], ['rudder', hin('rudder', A.rud * 0.5)]];
      if (A.gear > 0.02) { const g = (1 - A.gear) * 1.5; list.push(['gearL', hin('gearL', -g)], ['gearR', hin('gearR', g)], ['gearT', hin('gearT', (1 - A.gear) * 1.4)]); }
      if (pl.inside) list.push(['cockpit', null]); else list.push(['pilot', null]);
      if (A.rpm < 700) list.push(['blades', hin('blades', A.spin)]);
      for (const [k, t] of list) { if (only && !only.includes(k)) continue; gl.uniformMatrix4fv(u.uPart, false, t || M4.id()); gl.bindVertexArray(parts[k].v); gl.drawArrays(gl.TRIANGLES, 0, parts[k].n); }
      if (flat) return;
      gl.enable(gl.BLEND); gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA); gl.depthMask(false);
      if (A.rpm >= 700) { gl.uniform1f(u.uAlpha, pl.inside ? 0.55 : 1); gl.uniformMatrix4fv(u.uPart, false, hin('disc', A.spin * 0.13)); gl.bindVertexArray(parts.disc.v); gl.drawArrays(gl.TRIANGLES, 0, parts.disc.n); }
      if (!pl.inside) { gl.uniformMatrix4fv(u.uPart, false, M4.id()); gl.bindVertexArray(parts.glass.v); gl.drawArrays(gl.TRIANGLES, 0, parts.glass.n); }
      gl.depthMask(true); gl.disable(gl.BLEND);
    }
    let W = 0, Hh = 0;
    function draw(f) { /* f: cam {pos, right, up, back, fov}, plane, parked[], time, panel canvas */
      const w = canvas.width, h = canvas.height; if (w !== W || h !== Hh) { W = w; Hh = h; } gl.viewport(0, 0, w, h);
      const c = f.cam, C = c.pos, V = new Float32Array([c.right[0], c.up[0], c.back[0], 0, c.right[1], c.up[1], c.back[1], 0, c.right[2], c.up[2], c.back[2], 0, 0, 0, 0, 1]);
      const vp = M4.mul(M4.persp(c.fov, w / h, 1.5, 90000), V), near = M4.mul(M4.persp(c.fov, w / h, 0.06, 400), V);
      gl.enable(gl.DEPTH_TEST); gl.disable(gl.BLEND); gl.disable(gl.CULL_FACE); gl.depthFunc(gl.LEQUAL); gl.clear(gl.DEPTH_BUFFER_BIT | gl.COLOR_BUFFER_BIT | gl.STENCIL_BUFFER_BIT);
      let u = use(P.terrain); gl.uniformMatrix4fv(u.uVP, false, vp); gl.uniform3f(u.uCam, C[0], C[1], C[2]); gl.uniform1f(u.uN, GN); gl.uniform1f(u.uTx, world.CELL); gl.uniform1f(u.uHalf, world.HALF); gl.uniform1f(u.uSize, world.N * world.CELL); gl.uniform1f(u.uTime, f.time % 3000);
      gl.activeTexture(gl.TEXTURE1); gl.bindTexture(gl.TEXTURE_2D, fTex); gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, hTex); gl.uniform1i(u.uH, 0); gl.uniform1i(u.uF, 1); gl.bindVertexArray(gridV);
      let hole = [1, 1, 0, 0]; const L0 = Math.max(0, Math.floor(Math.log2(Math.max(1, (C[1] - world.height(C[0], -C[2])) / 260))));
      for (let l = L0; l < 10; l++) { const s = 8 * 2 ** l, sn = s * 2, ox = Math.round(C[0] / sn) * sn - GN / 2 * s, oz = Math.round(C[2] / sn) * sn - GN / 2 * s; gl.uniform2f(u.uOrg, ox, oz); gl.uniform1f(u.uCell, s); gl.uniform4f(u.uHole, ...hole); gl.drawElements(gl.TRIANGLES, gi.length, gl.UNSIGNED_INT, 0); hole = [ox + s, oz + s, ox + (GN - 1) * s, oz + (GN - 1) * s]; }
      plantTrees(C[0], -C[2]);
      u = use(P.obj); gl.uniformMatrix4fv(u.uVP, false, vp); for (const k in sets) { const s = sets[k]; if (!s.n) continue; const t = k === 'tree'; if (t && C[1] > 2600) continue; gl.uniform1f(u.uLeaf, t ? 1 : 0); gl.uniform3f(u.uCam, C[0] % 1000, C[1], C[2] % 1000); gl.uniform3f(u.uOff, (t ? treeOrg[0] : 0) - C[0], -C[1], (t ? -treeOrg[1] : 0) - C[2]); gl.bindVertexArray(s.v); gl.drawArraysInstanced(gl.TRIANGLES, 0, s.count, s.n); }
      for (const p of f.parked) if (Math.hypot(p.pos[0] - C[0], p.pos[2] - C[2]) < 4000) drawPlane(p, vp, C, null, ['body', 'ailL', 'ailR', 'flapL', 'flapR', 'elev', 'rudder', 'gearL', 'gearR', 'gearT', 'blades']);
      const pl = f.plane, gy = world.height(pl.pos[0], -pl.pos[2]), ag = pl.pos[1] - gy;
      gl.enable(gl.BLEND); gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA);
      if (ag < 260) { gl.enable(gl.POLYGON_OFFSET_FILL); gl.polygonOffset(-4, -8); gl.enable(gl.STENCIL_TEST); gl.stencilFunc(gl.EQUAL, 0, 255); gl.stencilOp(gl.KEEP, gl.KEEP, gl.INCR); drawPlane(pl, vp, C, { y: gy + 0.02, a: 0.5 * (1 - ag / 260) }, ['body', 'elev', 'gearL', 'gearR']); gl.disable(gl.STENCIL_TEST); gl.disable(gl.POLYGON_OFFSET_FILL); }
      gl.disable(gl.BLEND);
      u = use(P.sky); gl.uniformMatrix4fv(u.uInv, false, M4.invert(vp)); gl.bindVertexArray(fullV); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
      sortClouds(C, f.time); u = use(P.cloud); gl.enable(gl.BLEND); gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA); gl.depthMask(false); gl.uniformMatrix4fv(u.uVP, false, vp); gl.uniform3f(u.uOff, -C[0], -C[1], -C[2]); gl.uniform3f(u.uR, ...c.right); gl.uniform3f(u.uU, ...c.up); gl.bindTexture(gl.TEXTURE_2D, puffTex); gl.uniform1i(u.uT, 0); gl.bindVertexArray(cloudV); gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 4, world.puffs.length); gl.depthMask(true); gl.disable(gl.BLEND);
      gl.clear(gl.DEPTH_BUFFER_BIT);
      if (pl.inside) quadAt(sightTex, near, [c.fwd[0] * 60, c.fwd[1] * 60, c.fwd[2] * 60], pl.right.map(x => x * 4.2), pl.up.map(x => x * 4.2), 1, true);
      drawPlane(pl, near, C, null, null);
      if (pl.inside && f.panel) { upload(panelTex, f.panel); const at = q => [0, 1, 2].map(i => pl.pos[i] - C[i] + pl.right[i] * q[0] + pl.up[i] * q[1] + pl.back[i] * q[2]), o = model.panel; const ty = pl.up.map((x, i) => (x * Math.cos(o.tilt) - pl.back[i] * Math.sin(o.tilt)) * o.h / 2); quadAt(panelTex, near, at(o.at), pl.right.map(x => x * o.w / 2), ty, 0.95, false); }
    }
    function quadAt(T, vp, C, X, Y, a, blend) { const u = use(P.quad); if (blend) { gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA); gl.depthMask(false); } gl.uniformMatrix4fv(u.uVP, false, vp); gl.uniform3f(u.uC, ...C); gl.uniform3f(u.uX, ...X); gl.uniform3f(u.uY, ...Y); gl.uniform1f(u.uA, a); gl.uniform1i(u.uT, 0); gl.bindTexture(gl.TEXTURE_2D, T.t); gl.bindVertexArray(fullV); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4); gl.depthMask(true); gl.disable(gl.BLEND); }
    return { draw, gl, M4 };
  }
  WW.render = { create, SUN, M4 };
})(self);
