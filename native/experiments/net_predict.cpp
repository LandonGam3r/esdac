// Experiment (2026-12-30): how far off is a remote aircraft when its data comes late? Not part of the game. See docs/08-multiplayer.md.
// g++ -std=c++17 -O3 -Inative/core native/experiments/net_predict.cpp -o /tmp/net_predict
#include "ai.hpp"
#include "p51d_data.hpp"
#include <cstdio>
#include <algorithm>
#include <chrono>
#include <deque>
using namespace ww2; using Clk=std::chrono::steady_clock;
static double now(){return std::chrono::duration<double>(Clk::now().time_since_epoch()).count();}
static double Q(double x,double s){return std::round(x/s)*s;} static V3 Q(V3 v,double s){return{Q(v.x,s),Q(v.y,s),Q(v.z,s)};}
struct Pk{int sent,due;V3 p,v,w,f;double q[4];Controls c;};
static const double DT=1.0/240;
static void set(Aircraft&g,const Pk&k){g.pos=k.p;g.vel=k.v;g.w=k.w;for(int i=0;i<4;i++)g.q[i]=k.q[i];g.ctl=k.c;g.rot();}
static void run(double Lms,int hz,double loss,bool print){
  const AircraftData D=p51d(); std::vector<double>E[3],AN; Rng r; r.s=99; double cg=0,ca=0,maxCatch=0; long ticks=0,ff=0;
  for(int s=1;s<=3;s++){World w;w.rng.s=s*7919+13;w.ground=[](double,double){return 50.0;};const int N=8;std::vector<AiPilot> ai(N);
   for(int i=0;i<N;i++){int id=w.add(D,i%2);auto&a=*w.planes[id].a;a.place(i%2?1500:-1500,(i/2)*250,2500,135,i%2?PI:0,.02);a.ctl.throttle=.9;ai[i].skill=.9;ai[i].rng.s=s*100+i;ai[i].station={0,0,-2500};}
   std::vector<std::unique_ptr<Aircraft>> gh; std::vector<std::deque<Pk>> net(N); std::vector<std::deque<V3>> pv(N); std::vector<Pk> last(N); std::vector<char> ok(N,0); std::vector<V3> hp(N),hv(N),X(N),Y(N),Z(N);
   for(int i=0;i<N;i++){auto g=std::make_unique<Aircraft>(D);g->ground=w.ground;g->place(0,0,2500,135,0,.02);gh.push_back(std::move(g));}
   for(int k=0;k<240*60;k++){for(int i=0;i<N;i++){ai[i].fly(w,i,DT);pv[i].push_back(w.planes[i].a->vel);if(pv[i].size()>4)pv[i].pop_front();} w.step(DT);w.events.clear();ticks++;
    for(int i=0;i<N;i++){auto&a=*w.planes[i].a;if(a.crashed!=Crash::None||!w.alive(i))continue;
      if((k+i*3)%(240/hz)==0&&r.u()>=loss){Pk p;p.sent=k;p.due=k+std::max(1,int(std::round(Lms/1000*240*(1+.15*r.n()))));p.p=Q(a.pos,.005);p.v=Q(a.vel,.01);p.w=Q(a.w,.002);p.f=Q(a.R.in((a.vel-pv[i].front())*(1/(DT*pv[i].size()))-V3{0,0,G0}),.05);double n=0;for(int j=0;j<4;j++){p.q[j]=Q(a.q[j],1/23000.);n+=p.q[j]*p.q[j];}for(double&x:p.q)x/=std::sqrt(n);p.c=a.ctl;p.c.roll=Q(p.c.roll,1/500.);p.c.pitch=Q(p.c.pitch,1/500.);p.c.yaw=Q(p.c.yaw,1/500.);p.c.throttle=Q(p.c.throttle,1/250.);net[i].push_back(p);}
      bool fresh=false;Pk use;for(size_t j=0;j<net[i].size();)if(net[i][j].due<=k){if(!ok[i]||net[i][j].sent>last[i].sent){use=net[i][j];last[i]=use;ok[i]=1;fresh=true;}net[i].erase(net[i].begin()+j);}else j++;
      if(!ok[i])continue; auto&g=*gh[i];
      double t0=now(); if(fresh){set(g,last[i]);int n=k-last[i].sent;for(int j=0;j<n;j++)g.step(DT);ff+=n;maxCatch=std::max(maxCatch,now()-t0);}else g.step(DT);cg+=now()-t0;
      if(fresh){auto&p=last[i];hp[i]=p.p;hv[i]=p.v;M3 R=g.R;{Aircraft&x=g;double q0[4];for(int j=0;j<4;j++){q0[j]=x.q[j];x.q[j]=p.q[j];}x.rot();X[i]=x.R.out({1,0,0});Y[i]=x.R.out({0,1,0});Z[i]=x.R.out({0,0,1});for(int j=0;j<4;j++)x.q[j]=q0[j];x.rot();}}
      {auto&p=last[i];int n=fresh?k-p.sent:1;for(int j=0;j<n;j++){V3 A=X[i]*p.f.x+Y[i]*p.f.y+Z[i]*p.f.z+V3{0,0,G0};V3 W=X[i]*p.w.x+Y[i]*p.w.y+Z[i]*p.w.z;hv[i]+=A*DT;hp[i]+=hv[i]*DT;for(V3*b:{&X[i],&Y[i],&Z[i]})*b=(*b+W.cross(*b)*DT).norm();}}
      if(k<480)continue;const auto&p=last[i];E[0].push_back((p.p+p.v*((k-p.sent)*DT)-a.pos).len());E[1].push_back((hp[i]-a.pos).len());E[2].push_back((g.pos-a.pos).len());AN.push_back(std::acos(clampd(g.R.out({1,0,0}).dot(a.R.out({1,0,0})),-1,1))*57.3);}}}
  printf("%3.0f ms, %2d/s, %2.0f%% lost |",Lms,hz,loss*100);for(auto*v:{&E[0],&E[1],&E[2],&AN}){std::sort(v->begin(),v->end());printf(" %5.2f %5.2f %5.2f |",(*v)[v->size()/2],(*v)[v->size()*95/100],(*v)[v->size()*99/100]);}
  printf(" ghosts %.2f%% of a core each, worst catch-up %.2f ms\n",cg/ticks*240*100/8,maxCatch*1000);
}
int main(){puts("error in metres, median 95% 99%:        straight line       |    held turn        |   own physics       | nose, degrees");for(double L:{30.,60.,100.,150.})for(int hz:{10,20,30})run(L,hz,.05,true);}
