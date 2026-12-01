#include "Seagull.hpp"
#include <algorithm>
#include <limits>
namespace sg {
static constexpr double inf=1e30;
bool Table::inside(V p,double m)const{return p.x>=left+m&&p.x<=right-m&&p.y>=top+m&&p.y<=bottom-m;}
double rayCircle(V p,V d,V c,double r){
 d=unit(d); if(length(d)<.5)return inf;
 V q=p-c;
 // An origin already inside the collision disk is an immediate contact.
 // Returning infinity here let overlapping detected balls be ignored entirely.
 if(dot(q,q)<r*r-1e-9)return 0;
 double b=dot(q,d), disc=b*b-dot(q,q)+r*r;
 if(disc<0)return inf;
 double t=-b-std::sqrt(disc);return t>=-1e-7?std::max(0.,t):inf;
}
double segmentDistance(V p,V a,V b){V d=b-a;double z=dot(d,d);return length(p-(a+d*(z>1e-12?std::clamp(dot(p-a,d)/z,0.,1.):0.)));}
bool clearPath(V a,V b,double r,const std::vector<Ball>& balls,int ia,int ib){
 for(int i=0;i<(int)balls.size();++i)if(i!=ia&&i!=ib&&segmentDistance(balls[i].p,a,b)<r+balls[i].r-.01)return false;
 return true;
}
static int cueIndex(const State&s){for(int i=0;i<(int)s.balls.size();++i)if(s.balls[i].kind==cue)return i;return -1;}
static double railHit(const Table&t,V p,V d,double r,bool& x,bool& y,bool* jaw=nullptr){
 if(jaw)*jaw=false;
 if(!t.rails.empty()){
  double nearest=inf;
  for(const auto& rail:t.rails){
   bool horizontal=std::abs(rail.a.y-rail.b.y)<.01;
   double wall=horizontal?rail.a.y:rail.a.x;
   double middle=horizontal?(t.top+t.bottom)/2:(t.left+t.right)/2;
   double centerWall=wall+(wall<middle?r:-r);
   double velocity=horizontal?d.y:d.x;
   // Only approach a face from inside the playing surface.
   bool towards=wall<middle?velocity< -1e-8:velocity>1e-8;
   if(towards){double distance=(centerWall-(horizontal?p.y:p.x))/velocity;
    double axis=horizontal?p.x+d.x*distance:p.y+d.y*distance;
    double lo=horizontal?std::min(rail.a.x,rail.b.x):std::min(rail.a.y,rail.b.y);
    double hi=horizontal?std::max(rail.a.x,rail.b.x):std::max(rail.a.y,rail.b.y);
    if(distance>=0&&distance<nearest&&axis>=lo&&axis<=hi){nearest=distance;x=!horizontal;y=horizontal;if(jaw)*jaw=false;}
   }
   // Rounded endcaps prevent an object ball clipping a pocket jaw. Endcap
   // impacts stop the display; we do not invent a jaw rebound model.
   for(V end:{rail.a,rail.b}){double distance=rayCircle(p,d,end,r);
    if(distance<nearest){nearest=distance;x=false;y=false;if(jaw)*jaw=true;}
   }
  }
  return nearest;
 }
 double tx=inf,ty=inf;
 if(d.x>1e-8)tx=(t.right-r-p.x)/d.x;else if(d.x< -1e-8)tx=(t.left+r-p.x)/d.x;
 if(d.y>1e-8)ty=(t.bottom-r-p.y)/d.y;else if(d.y< -1e-8)ty=(t.top+r-p.y)/d.y;
 double q=std::min(tx,ty);x=std::abs(tx-q)<1e-6;y=std::abs(ty-q)<1e-6;return q;
}
// A pocket's capture disk can protrude into the table. It is not an opening
// if a measured solid cushion actually covers that mouth's projection.
static bool pocketOpen(const Table&t,V pocket){
 for(const auto& rail:t.rails){
  if(std::abs(rail.a.y-rail.b.y)<.01&&std::abs(pocket.y-rail.a.y)<t.pocketRadius*2&&pocket.x>=rail.a.x&&pocket.x<=rail.b.x)return false;
  if(std::abs(rail.a.x-rail.b.x)<.01&&std::abs(pocket.x-rail.a.x)<t.pocketRadius*2&&pocket.y>=rail.a.y&&pocket.y<=rail.b.y)return false;
 }
 return true;
}
static void trace(const State&s,V p,V direction,double r,int ignore,int rails,int role,Prediction&out,bool collision){
 V d=unit(direction); if(length(d)<.5)return;
 for(int n=0;n<=rails;++n){
  bool rx=false,ry=false,jaw=false;double distance=railHit(s.table,p,d,r,rx,ry,&jaw);int hit=-1,pocketIndex=-1;bool pocket=false;
  if(distance<0)return;
  for(int i=0;i<int(s.table.pockets.size());++i){if(!pocketOpen(s.table,s.table.pockets[i]))continue;double v=rayCircle(p,d,s.table.pockets[i],s.table.pocketRadius);if(v<distance){distance=v;pocket=true;pocketIndex=i;}}
  for(int i=0;i<(int)s.balls.size();++i)if(i!=ignore){
   double v=rayCircle(p,d,s.balls[i].p,r+s.balls[i].r);
   if(v<distance){distance=v;hit=i;pocket=false;}
  }
  if(distance>inf/2)return;
  V end=p+d*distance;out.lines.push_back({p,end,role});
  if(pocket){if(role==1)out.objectPocket=pocketIndex;if(role==0||role==2||role==4)out.scratch=true;return;}
  if(hit>=0){
   if(!collision)return;
   V normal=unit(s.balls[hit].p-end);double transfer=dot(d,normal);
   if(transfer<1e-6){p=end+d*.02;continue;}
   out.firstBall=hit;
   // Equal masses, no spin, instantaneous elastic impact. Subsequent impacts stop the trace.
   State after=s;after.balls[ignore].p=end;
   trace(after,s.balls[hit].p+normal*.02,normal,s.balls[hit].r,hit,rails,1,out,false);
   V residual=d-normal*transfer;
   if(length(residual)>.02){after.balls[hit].p=after.balls[hit].p+normal*(r*.1);trace(after,end+unit(residual)*.02,residual,r,ignore,rails,2,out,false);}
   return;
  }
  if(jaw)return;
  if(rx)d.x=-d.x;
  if(ry)d.y=-d.y;
  p=end+d*.02;
 }
}
Prediction predict(const State&s,V d,int maxRails){Prediction out;int c=cueIndex(s);if(!s.valid||c<0)return out;trace(s,s.balls[c].p,d,s.balls[c].r,c,std::clamp(maxRails,0,6),0,out,true);return out;}
// A clear line between a ball and a pocket is not sufficient: at shallow
// angles the ball hits the cushion before it can enter the pocket mouth.
// Use the same finite-radius rail and pocket events as the trajectory tracer.
static bool pocketBeforeRail(const Table& table,V start,V destination,V pocket,double radius){
 V d=unit(destination-start);if(length(d)<.5||!pocketOpen(table,pocket))return false;
 bool rx=false,ry=false;
 double rail=railHit(table,start,d,radius,rx,ry);
 double mouth=rayCircle(start,d,pocket,table.pocketRadius);
 return mouth<inf/2&&mouth>=0&&rail>=0&&mouth<=rail+1e-6;
}
Prediction predictObserved(const State&s){
 Prediction out;if(!s.valid||s.guide.confidence<.62)return out;
 int ci=cueIndex(s);if(ci<0)return out;
 const auto& g=s.guide;double r=g.radius;
 out.lines.push_back({s.balls[ci].p,g.contact,0});
 if(g.ball>=0){
  out.firstBall=g.ball;
  State after=s;after.balls[ci].p=g.contact;
  // Extend only a direction actually drawn by the game. Do not fabricate the
  // collision normal from noisy ball centers when a visible stub is absent.
  if(g.objectObserved)trace(after,s.balls[g.ball].p+g.objectDirection*.05,g.objectDirection,s.balls[g.ball].r,g.ball,3,1,out,false);
  if(!g.objectObserved&&s.railConfidence>.7){
   // Geometric fallback, explicitly dashed: not an observed departure or a
   // stopping-distance prediction. Reject poorly matched contact geometry.
   V delta=s.balls[g.ball].p-g.contact;V n=unit(delta);
   double transfer=dot(s.aim,n);
   if(std::abs(length(delta)-(s.balls[g.ball].r+r))<r*.25&&transfer>.15){
    trace(after,s.balls[g.ball].p+n*.05,n,s.balls[g.ball].r,g.ball,3,4,out,false);
   }
  }
  if(g.cueAfterObserved){after.balls[g.ball].p=after.balls[g.ball].p+unit(s.balls[g.ball].p-g.contact)*(r*.15);trace(after,g.contact+g.cueAfterDirection*.05,g.cueAfterDirection,r,ci,3,2,out,false);}
 }else if(g.rail>=0&&s.railConfidence>.7){
  // One ideal reflection, anchored at the GAME's observed contact point.
  V direction=s.aim;if(g.rail<2)direction.x=-direction.x;else direction.y=-direction.y;
  State anchored=s;
  const Table original=anchored.table;
  if(g.rail==0)anchored.table.left=g.contact.x-r;
  if(g.rail==1)anchored.table.right=g.contact.x+r;
  if(g.rail==2)anchored.table.top=g.contact.y-r;
  if(g.rail==3)anchored.table.bottom=g.contact.y+r;
  for(auto& rail:anchored.table.rails){
   if(g.rail<2){double before=g.rail==0?original.left:original.right,after=g.rail==0?anchored.table.left:anchored.table.right;
    if(std::abs(rail.a.x-before)<.01&&std::abs(rail.b.x-before)<.01){rail.a.x=after;rail.b.x=after;}
   }else{double before=g.rail==2?original.top:original.bottom,after=g.rail==2?anchored.table.top:anchored.table.bottom;
    if(std::abs(rail.a.y-before)<.01&&std::abs(rail.b.y-before)<.01){rail.a.y=after;rail.b.y=after;}
   }
  }
  // End at the next event; do not invent secondary collisions after a bank.
  trace(anchored,g.contact+direction*.05,direction,r,ci,3,4,out,false);
 }
 return out;
}
// Check the actual equal-radius contact for a perturbed aim, including the
// complete object path and measured pocket jaws. This is a geometry tolerance,
// not a measured pocketing probability or power recommendation.
static bool directReaches(const State&s,int ci,int bi,int pi,V direction,V offset={},double mouthMargin=1){
 if(!pocketOpen(s.table,s.table.pockets[pi]))return false;
 auto cueBall=s.balls[ci],object=s.balls[bi];object.p=object.p+offset;
 double contact=rayCircle(cueBall.p,direction,object.p,cueBall.r+object.r);
 if(contact>inf/2)return false;
 V ghost=cueBall.p+direction*contact,out=unit(object.p-ghost);
 if(dot(direction,out)<.22)return false;
 bool rx=false,ry=false;
 if(railHit(s.table,cueBall.p,direction,cueBall.r,rx,ry)<contact)return false;
 for(int i=0;i<int(s.balls.size());++i)if(i!=ci&&i!=bi)
  if(rayCircle(cueBall.p,direction,s.balls[i].p,cueBall.r+s.balls[i].r)<contact)return false;
 double mouth=rayCircle(object.p,out,s.table.pockets[pi],std::max(1.,s.table.pocketRadius-mouthMargin));
 if(mouth>inf/2||railHit(s.table,object.p,out,object.r,rx,ry)<mouth)return false;
 for(int i=0;i<int(s.balls.size());++i)if(i!=ci&&i!=bi)
  if(rayCircle(object.p,out,s.balls[i].p,object.r+s.balls[i].r)<mouth)return false;
 return true;
}
static double directTolerance(const State&s,int ci,int bi,int pi,V direction){
 double angle=std::atan2(direction.y,direction.x);
 if(!directReaches(s,ci,bi,pi,direction))return 0;
 double tolerance=5;
 for(double sign:{-1.,1.}){
  double lo=0,hi=5;
  for(int i=0;i<9;++i){double mid=(lo+hi)/2,a=angle+sign*mid*3.141592653589793/180;
   if(directReaches(s,ci,bi,pi,{std::cos(a),std::sin(a)}))lo=mid;else hi=mid;
  }
  tolerance=std::min(tolerance,lo);
 }
 return tolerance;
}
static bool stableDirect(const State&s,int ci,int bi,int pi,V direction){
 double angle=std::atan2(direction.y,direction.x);
 for(V offset:std::vector<V>{{0,0},{.65,0},{-.65,0},{0,.65},{0,-.65}})
  for(double delta:{-.2,0.,.2}){double a=angle+delta*3.141592653589793/180;
   if(!directReaches(s,ci,bi,pi,{std::cos(a),std::sin(a)},offset))return false;
  }
 return true;
}
static bool legal(const Ball&b,const Options&o){if(b.kind==cue||b.kind==unknown)return false;if(b.kind==eight)return o.eightAllowed;return o.group==unknown||b.kind==o.group;}
std::vector<Shot> optimize(const State&s,const Options&o){
 std::vector<Shot> shots;int ci=cueIndex(s);if(!s.valid||ci<0)return shots;
 // A physically overlapping stationary detection has no trustworthy ghost
 // contact. Keep current observation separate; do not optimize this state.
 for(size_t i=0;i<s.balls.size();++i)for(size_t j=i+1;j<s.balls.size();++j)
  if(length(s.balls[i].p-s.balls[j].p)<s.balls[i].r+s.balls[j].r-.25)return shots;
 auto cb=s.balls[ci];double diagonal=std::hypot(s.table.right-s.table.left,s.table.bottom-s.table.top);
 auto add=[&](int bi,int pi,V first,std::vector<Segment> path,std::string type,int second=-1){
  if(path.empty()||!pocketBeforeRail(s.table,path.back().a,path.back().b,s.table.pockets[pi],s.balls[second>=0?second:bi].r))return;
  auto b=s.balls[bi];V out=unit(first-b.p),ghost=b.p-out*(cb.r+b.r),in=unit(ghost-cb.p);
  double cut=dot(in,out);if(cut<.22||!s.table.inside(ghost,cb.r)||!clearPath(cb.p,ghost,cb.r,s.balls,ci,bi))return;
  double distance=length(ghost-cb.p);for(auto l:path)distance+=length(l.b-l.a);
  auto pr=predict(s,in,2);if(pr.firstBall!=bi)return;
  double tolerance=0;if(type=="direct"&&!s.table.rails.empty()){tolerance=directTolerance(s,ci,bi,pi,in);if(tolerance<.2)return;}
  Shot sh;sh.ball=bi;sh.pocket=pi;sh.secondBall=second;sh.type=type;sh.scratch=pr.scratch;sh.aimTolerance=tolerance;sh.stableGeometry=type=="direct"&&!s.table.rails.empty()&&stableDirect(s,ci,bi,pi,in);
  sh.relativeEffort=distance/(diagonal*std::max(.2,cut)); // NOT a game power percentage
  sh.score=std::clamp(90*cut+std::min(10.,tolerance*5)-(sh.stableGeometry?0:12)-25*distance/diagonal-(type=="bank"?18:type=="combination"?28:0)-(sh.scratch?45:0),0.,100.);
  sh.lines.push_back({cb.p,ghost,3});for(auto l:path){l.role=3;sh.lines.push_back(l);}shots.push_back(sh);
 };
 for(int bi=0;bi<(int)s.balls.size();++bi){if(bi==ci||!legal(s.balls[bi],o))continue;auto b=s.balls[bi];
  for(int pi=0;pi<(int)s.table.pockets.size();++pi){V p=s.table.pockets[pi];
   // A usable pocket entry is an interval, not its center point. At an
   // oblique side-pocket angle the center ray can clip the near jaw while
   // an off-center ray clears it. Check several entries against real jaws.
   V toward=unit(p-b.p),across{-toward.y,toward.x};
   const std::vector<double> entries=s.table.rails.empty()?std::vector<double>{0}:std::vector<double>{0,-.2,.2,-.4,.4,-.6,.6,-.8,.8};
   for(double offset:entries){V entry=p+across*(offset*s.table.pocketRadius);
    if(clearPath(b.p,entry,b.r,s.balls,bi,ci))add(bi,pi,entry,{{b.p,entry,3}},"direct");
   }
   if(o.banks)for(int side=0;side<4;++side){
    bool vertical=side<2;double wall=side==0?s.table.left+b.r:side==1?s.table.right-b.r:side==2?s.table.top+b.r:s.table.bottom-b.r;
    V mirror=p;if(vertical)mirror.x=2*wall-p.x;else mirror.y=2*wall-p.y;
    V delta=mirror-b.p;double denom=vertical?delta.x:delta.y;if(std::abs(denom)<1e-6)continue;
    double t=(wall-(vertical?b.p.x:b.p.y))/denom;if(t<=0||t>=1)continue;V bounce=b.p+delta*t;
    if(!s.table.inside(bounce,b.r-.001))continue;
    bool mouth=false;for(V pk:s.table.pockets)if(length(pk-bounce)<s.table.pocketRadius+b.r)mouth=true;
    if(mouth||!clearPath(b.p,bounce,b.r,s.balls,bi,ci)||!clearPath(bounce,p,b.r,s.balls,bi,ci))continue;
    add(bi,pi,bounce,{{b.p,bounce,3},{bounce,p,3}},"bank");
   }
   if(o.combinations)for(int bj=0;bj<(int)s.balls.size();++bj){
    if(bj==ci||bj==bi||!legal(s.balls[bj],o))continue;
    auto last=s.balls[bj];
    V out=unit(p-last.p),contact=last.p-out*(last.r+b.r),incoming=unit(contact-b.p);
    if(dot(incoming,out)<.5||!s.table.inside(contact,b.r))continue;
    if(!clearPath(b.p,contact,b.r,s.balls,bi,bj)||!clearPath(last.p,p,last.r,s.balls,bj,bi))continue;
    add(bi,pi,contact,{{b.p,contact,3},{last.p,p,3}},"combination",bj);
   }
  }
 }
 std::sort(shots.begin(),shots.end(),[](const Shot&a,const Shot&b){return a.score>b.score;});
 std::vector<Shot> unique;
 for(auto& shot:shots){bool exists=false;for(const auto& seen:unique)exists|=seen.ball==shot.ball&&seen.pocket==shot.pocket&&seen.type==shot.type&&seen.secondBall==shot.secondBall;
  if(!exists)unique.push_back(shot);
  if(unique.size()==8)break;
 }
 return unique;
}
}
