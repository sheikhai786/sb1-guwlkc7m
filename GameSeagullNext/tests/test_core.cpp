#include "../core/Seagull.hpp"
#include <iostream>
#include <fstream>
#include <cstdlib>
#include <chrono>
using namespace sg;
int checks=0;
void check(bool ok,const char*name){++checks;if(!ok){std::cerr<<"FAIL: "<<name<<'\n';std::exit(1);}std::cout<<"PASS: "<<name<<'\n';}
State scene(){State s;s.valid=true;s.confidence=1;s.table={0,0,200,400,{{0,0},{200,0},{0,200},{200,200},{0,400},{200,400}},10};s.balls={{{100,300},5,cue,1},{{100,180},5,solid,1}};return s;}
struct Fixture{
 int w=320,h=600,stride=1296;std::vector<uint8_t> p;
 Fixture():p(stride*h,0){rect(0,0,w,h,90,65,55);rect(30,40,290,560,28,125,112);for(V c:std::vector<V>{{30,40},{290,40},{30,300},{290,300},{30,560},{290,560}})circle(c,13,8,8,8);}
 void pixel(int x,int y,int r,int g,int b){if(x<0||y<0||x>=w||y>=h)return;auto i=y*stride+x*4;p[i]=b;p[i+1]=g;p[i+2]=r;p[i+3]=255;}
 void rect(int x0,int y0,int x1,int y1,int r,int g,int b){for(int y=y0;y<y1;++y)for(int x=x0;x<x1;++x)pixel(x,y,r,g,b);}
 void circle(V c,double rad,int r,int g,int b){for(int y=int(c.y-rad);y<=c.y+rad;++y)for(int x=int(c.x-rad);x<=c.x+rad;++x)if(length(V{double(x),double(y)}-c)<=rad)pixel(x,y,r,g,b);}
 State detect(){return detectBGRA(p.data(),w,h,stride);}
};
int main(){
 check(std::abs(rayCircle({0,0},{1,0},{10,0},2)-8)<1e-8,"ray first contact");
 check(std::abs(rayCircle({0,2},{1,0},{10,0},2)-10)<1e-8,"tangent ray");
 check(rayCircle({0,0},{-1,0},{10,0},2)>1e20,"behind ray rejected");
 check(rayCircle({0,0},{0,0},{10,0},2)>1e20,"zero ray rejected");
 check(rayCircle({0,0},{1,0},{0,0},2)==0,"ray starting inside collision disk cannot ignore obstacle");
 check(rayCircle({0,0},{-1,0},{1,0},2)==0,"already-overlapping disk fails closed even when pointing away");
 check(std::abs(segmentDistance({5,3},{0,0},{10,0})-3)<1e-9,"segment perpendicular distance");
 check(std::abs(segmentDistance({12,0},{0,0},{10,0})-2)<1e-9,"segment endpoint clamp");
 auto overlap=scene();overlap.balls[1].p=overlap.balls[0].p+V{0,-9};
 check(optimize(overlap).empty(),"overlapping stationary detections cannot generate recommendations");
 auto dynamicScene=scene();dynamicScene.railConfidence=.8;dynamicScene.guide.confidence=1;dynamicScene.aim={1,0};dynamicScene.balls.resize(1);dynamicScene.table.pockets.clear();dynamicScene.table.right=10000;
 auto low=simulateShot(dynamicScene,.1),high=simulateShot(dynamicScene,.2);
 check(low.complete&&high.complete,"full-shot integration terminates at rest");
 check(high.ends[0].x>low.ends[0].x+50,"higher measured pullback produces a longer stopping distance");
 check(!simulateShot(dynamicScene,-1).complete&&!simulateShot(dynamicScene,1.1).complete,"unknown or invalid power never generates a full-shot path");
 dynamicScene.balls.push_back({{160,300},5,solid,1});dynamicScene.balls.push_back({{190,300},5,solid,1});
 auto chain=simulateShot(dynamicScene,.2);check(chain.complete&&chain.ends[2].x>190,"full-shot model propagates secondary ball collisions");
 dynamicScene.guide.confidence=0;check(!simulateShot(dynamicScene,.5).complete,"full-shot model requires verified aiming contact");
 auto extended=scene();extended.table.pockets.clear();extended.railConfidence=.8;
 extended.guide.contact={100,190};extended.guide.radius=5;extended.guide.confidence=1;extended.guide.ball=1;extended.aim={0,-1};
 auto estimated=predictObserved(extended);
 check(estimated.lines.size()>2&&estimated.lines[1].role==4,"missing departure stub produces separately marked bounded geometric rebounds");
 extended.balls[1].p={130,180};check(predictObserved(extended).lines.size()==1,"inconsistent contact geometry does not fabricate departure");
 auto s=scene();auto p=predict(s,{0,-1});check(p.firstBall==1,"nearest ball collision");
 check(std::abs(p.lines.front().b.y-190)<1e-6,"finite radius impact location");
 check(p.lines.size()>1&&p.lines[1].role==1,"object trajectory emitted");
 s.balls[1].p={110,180};p=predict(s,{0,-1});bool tangentObject=false;for(auto l:p.lines)tangentObject|=l.role==1;check(!tangentObject,"tangent contact does not impart object velocity");
 s=scene();s.table.pockets={{100,0}};s.balls={{{100,300},5,cue,1},{{100,220},5,solid,1},{{100,140},5,solid,1}};
 auto combo=optimize(s);bool combination=false;for(auto sh:combo)combination|=sh.type=="combination";check(combination,"two-object combination generated through ghost contacts");
 s=scene();
 s.balls={{{100,300},5,cue,1}};p=predict(s,{1,0},2);check(p.lines.size()==3,"multiple rail reflections bounded");
 check(std::abs(p.lines[0].b.x-195)<1e-7,"rail inset by ball radius");
 p=predict(s,{-100,-100});check(p.scratch,"side pocket scratch detection");
 s=scene();check(!clearPath({100,300},{100,0},5,s.balls,0),"blocked path rejected");
 check(clearPath({10,300},{10,20},5,s.balls),"clear path accepted");
 s.balls[1].p={50,150};auto shots=optimize(s);check(!shots.empty(),"rank direct and bank candidates");
 bool bank=false;for(auto sh:shots)bank|=sh.type=="bank";check(bank,"bank solution generated");
 bool ordered=true;for(size_t i=1;i<shots.size();++i)ordered&=shots[i-1].score>=shots[i].score;check(ordered,"shot ranking descending");
 // Reproduction of the reported green-ball-to-corner recommendation.
 State reported;reported.valid=true;
 reported.table={136,56,500,244,{{136.346,56.889},{499.14,56.942},{136.569,243.17},{497,243.5},{317.965,54.082},{317.923,245.622}},8.6625};
 reported.balls={{{178.5,163.5},5.25,cue,1},{{285,95},5.25,stripe,1}};
 auto verified=optimize(reported);bool badCorner=false;
 for(const auto& shot:verified){badCorner|=shot.type=="direct"&&shot.pocket==1;}
 check(!badCorner,"reported shallow corner shot rejected: cushion occurs before pocket");
 State centered=reported;centered.balls[1].p={317.965,95};centered.balls[0].p={317.965,180};
 bool sidePocket=false;for(const auto& shot:optimize(centered))sidePocket|=shot.type=="direct"&&shot.pocket==4;
 check(sidePocket,"straight middle-pocket entry remains available");
 // Every recommendation's final object-ball leg must reach the intended mouth
 // before intersecting the ball-radius-inset cushion boundary.
 bool everyFinalLeg=true;
 for(const auto& shot:verified){
  auto leg=shot.lines.back();auto d=unit(leg.b-leg.a);double rail=1e30,r=5.25;
  if(d.x>1e-8)rail=std::min(rail,(reported.table.right-r-leg.a.x)/d.x);
  if(d.x< -1e-8)rail=std::min(rail,(reported.table.left+r-leg.a.x)/d.x);
  if(d.y>1e-8)rail=std::min(rail,(reported.table.bottom-r-leg.a.y)/d.y);
  if(d.y< -1e-8)rail=std::min(rail,(reported.table.top+r-leg.a.y)/d.y);
  // A bank's last leg starts on the rebound rail and points inwards.
  everyFinalLeg&=rayCircle(leg.a,d,leg.b,reported.table.pocketRadius)<=rail+1e-6;
 }
 check(everyFinalLeg,"recommended final paths cannot pass through a cushion");
 Options o;o.group=stripe;check(optimize(s,o).empty(),"group filter excludes solids");
 s.balls[1].kind=eight;check(optimize(s).empty(),"eight ball withheld by default");
 o.group=unknown;o.eightAllowed=true;check(!optimize(s,o).empty(),"eight ball explicit eligibility");
 s.valid=false;check(predict(s,{1,0}).lines.empty()&&optimize(s).empty(),"invalid detection suppresses recommendations");
 // Finite cushion faces leave actual pocket gaps and stop at rounded jaws.
 State gap=scene();gap.table.rails={{{20,0},{180,0}},{{20,400},{180,400}},{{0,20},{0,180}},{{0,220},{0,380}},{{200,20},{200,180}},{{200,220},{200,380}}};
 gap.balls={{{100,200},5,cue,1}};
 auto through=predict(gap,{1,0},2);
 check(through.scratch&&through.lines.size()==1,"open side mouth admits cue without phantom rail rebound");
 gap.balls[0].p={100,170};auto face=predict(gap,{1,0},1);
 check(!face.scratch&&std::abs(face.lines[0].b.x-195)<1e-6,"measured solid cushion stops finite-radius ball");
 gap.balls[0].p={100,100};auto jaw=predict(gap,unit(V{100,85}),3);
 check(!jaw.scratch&&jaw.lines.size()==1&&jaw.lines[0].b.x<200,"rounded jaw collision stops rather than inventing a bank");
 gap.balls={{{80,140},5,cue,1},{{140,170},5,solid,1}};
 Options directOnly;directOnly.banks=false;directOnly.combinations=false;
 auto robust=optimize(gap,directOnly);bool forgiving=false;
 for(const auto& shot:robust)if(shot.pocket==3)forgiving=shot.aimTolerance>=.2&&shot.stableGeometry;
 check(forgiving,"clear side-pocket recommendation survives center and aim uncertainty");
 State obstructed=gap;obstructed.table.rails.push_back({{200,180},{200,220}});
 bool phantom=false;for(auto sh:optimize(obstructed,directOnly))phantom|=sh.pocket==3;
 check(!phantom,"closing pocket mouth removes recommendation through solid rail");
 State anchored=scene();anchored.guide.contact={100,190};anchored.guide.radius=5;anchored.guide.confidence=.9;anchored.guide.ball=1;
 check(predictObserved(anchored).lines.size()==1,"missing outgoing stub cannot produce invented object motion");
 anchored.guide.objectObserved=true;anchored.guide.objectDirection=unit(V{1,-1});
 auto observed=predictObserved(anchored);auto measured=unit(observed.lines[1].b-observed.lines[1].a);
 check(observed.firstBall==1&&dot(measured,anchored.guide.objectDirection)>.999,"current aim extends observed stub instead of ideal collision normal");
 anchored.guide.confidence=.5;check(predictObserved(anchored).lines.empty(),"weak observed contact suppresses current-aim predictions");
 Table dynTable{0,0,1000,1000,{},10};Dynamics dyn;dyn.deceleration=0;dyn.ballRestitution=1;dyn.railRestitution=1;
 std::vector<Motion> bodies{{{{100,500},5,cue,1},{100,0},false},{{{150,500},5,solid,1},{0,0},false}};
 advance(bodies,dynTable,.5,dyn);check(length(bodies[0].velocity)<1e-7&&std::abs(bodies[1].velocity.x-100)<1e-7,"equal mass collision transfers velocity");
 check(std::abs(dot(bodies[0].velocity,bodies[0].velocity)+dot(bodies[1].velocity,bodies[1].velocity)-10000)<1e-6,"elastic kinetic energy conserved");
 bodies={{{{100,500},5,cue,1},{2000,0},false},{{{150,500},5,solid,1},{0,0},false}};
 advance(bodies,dynTable,.03,dyn);check(bodies[1].velocity.x>1900,"adaptive time step prevents fast-ball tunneling");
 bodies={{{{980,500},5,cue,1},{100,0},false}};dyn.railRestitution=.75;advance(bodies,dynTable,.3,dyn);check(std::abs(bodies[0].velocity.x+75)<1e-6,"rail restitution changes speed");
 bodies={{{{100,500},5,cue,1},{100,0},false}};dyn.deceleration=20;advance(bodies,dynTable,1,dyn);check(std::abs(length(bodies[0].velocity)-80)<1e-6,"rolling deceleration applied");
 bodies={{{{100,500},5,cue,1},{100,0},false}};dynTable.pockets={{150,500}};advance(bodies,dynTable,1,dyn);check(bodies[0].pocketed,"dynamic pocket capture");
 Fixture f;f.circle({155,420},7,245,245,245);f.circle({100,170},7,220,35,40);f.circle({210,250},7,230,185,30);f.rect(153,360,156,411,245,245,245);
 auto v=f.detect();std::cerr<<json(v)<<'\n';check(v.valid,"synthetic complete table accepted");
 check(v.balls.size()==3,"three balls detected with connected guideline removed");
 check(v.table.pockets.size()==6,"six dark pockets verified");
 check(v.aimConfidence>.65&&v.aim.y<-.98,"observed cue direction from white guideline");
 int cueCount=0;for(auto b:v.balls)cueCount+=b.kind==cue;check(cueCount==1,"unique white cue classified");
 std::ofstream("artifacts/synthetic-state.json")<<json(v);
 std::ofstream ppm("artifacts/synthetic-frame.ppm",std::ios::binary);ppm<<"P6\n"<<f.w<<' '<<f.h<<"\n255\n";for(int y=0;y<f.h;++y)for(int x=0;x<f.w;++x){auto i=y*f.stride+x*4;char rgb[3]={(char)f.p[i+2],(char)f.p[i+1],(char)f.p[i]};ppm.write(rgb,3);}ppm.close();
 // A synthetic game-style hollow contact circle with a connected cue line
 // and an object departure stub exercises guide recognition in CI.
 Fixture guideFixture;guideFixture.circle({155,420},7,245,245,245);guideFixture.circle({155,236},7,220,35,40);
 guideFixture.rect(154,256,157,412,245,245,245);
 guideFixture.circle({155,250},7,245,245,245);guideFixture.circle({155,250},5,28,125,112);
 guideFixture.rect(154,201,157,227,245,245,245);
 auto guideState=guideFixture.detect();
 Fixture shortGuide;shortGuide.circle({155,420},7,245,245,245);shortGuide.circle({155,386},7,220,35,40);
 shortGuide.rect(154,405,157,413,245,245,245);shortGuide.circle({155,400},7,245,245,245);shortGuide.circle({155,400},5,28,125,112);
 shortGuide.rect(154,352,157,378,245,245,245);
 auto shortState=shortGuide.detect();
 check(shortState.valid&&shortState.guide.confidence>=.62&&length(shortState.guide.contact-V{155,400})<2,"short connected contact guide is recognized");
 Fixture glow=guideFixture;glow.circle({30,40},13,35,100,130);
 check(glow.detect().valid&&glow.detect().table.pockets.size()==6,"cyan selected pocket remains verified");
 Fixture smallCue=guideFixture;smallCue.circle({155,420},7,28,125,112);smallCue.circle({155,420},5,245,245,245);
 auto recovered=smallCue.detect();
 check(recovered.valid&&recovered.guide.confidence>=.62,"small bright cue recovered only with a connected contact guide");
 smallCue.rect(152,260,159,410,28,125,112);
 check(!smallCue.detect().valid,"small ambiguous cue without connected guide stays rejected");
 Fixture whiteStripe=guideFixture;whiteStripe.circle({230,400},7,245,245,245);
 auto resolved=whiteStripe.detect();int cues=0;for(auto b:resolved.balls)cues+=b.kind==cue;
 check(resolved.valid&&cues==1&&resolved.guide.confidence>=.62,"unique connected guide resolves white stripe cue ambiguity");
 check(guideState.valid&&guideState.guide.confidence>=.62&&length(guideState.guide.contact-V{155,250})<1.5,"recognize connected hollow game contact circle");
 check(guideState.guide.objectObserved&&guideState.guide.objectDirection.y<-.98,"recognize game-drawn outgoing object stub");
 check(predictObserved(v).lines.empty(),"white line without an observed contact ring does not invent a prediction");
 // Synthetic theme fixtures: change only the cloth, never the object-ball
 // colors. Include red (reported), blue, purple, pink, amber and green.
 for(auto color:std::vector<std::vector<int>>{{125,28,28},{28,60,125},{100,28,125},{125,28,95},{125,100,28},{28,125,112}}){
  for(double light:{.8,1.,1.2}){
   Fixture theme=guideFixture;
   for(int y=0;y<theme.h;++y)for(int x=0;x<theme.w;++x){auto i=y*theme.stride+x*4;
    if(theme.p[i]==112&&theme.p[i+1]==125&&theme.p[i+2]==28)theme.pixel(x,y,int(color[0]*light),int(color[1]*light),int(color[2]*light));
   }
   auto themed=theme.detect();
   check(themed.valid&&themed.balls.size()==2&&themed.table.pockets.size()==6,"colored cloth preserves table, pockets and object balls");
   check(themed.guide.confidence>=.62&&length(themed.guide.contact-V{155,250})<1.5,"colored cloth preserves observed contact guide");
  }
 }
 Fixture ring=f;ring.circle({220,410},7,245,245,245);ring.circle({220,410},5,28,125,112);
 check(ring.detect().balls.size()==3,"hollow aiming ring is not an object ball");
 // Simulate the dark status/diagram PiP hiding a corner and interior balls.
 Fixture covered=f;covered.rect(20,35,150,230,16,18,31);
 auto blocked=covered.detect();check(!blocked.valid&&(blocked.reason.find("obstructed")!=std::string::npos||blocked.reason.find("Viewer covers")!=std::string::npos),"large PiP obstruction rejected before pocket inference");
 Fixture corner=f;corner.rect(235,30,300,115,16,18,31);
 check(!corner.detect().valid,"small corner PiP cannot impersonate a pocket");
 // A navy border with green miniature contents is still an occluding PiP.
 // Put it at all four corners and vary the inner content: the state must not
 // oscillate merely because the viewer changes between text and live video.
 for(bool right:{false,true})for(bool bottom:{false,true})for(bool live:{false,true}){
  Fixture recursive=f;int x=right?245:-15,y=bottom?520:0;
  recursive.rect(x,y,x+90,y+90,9,14,23);
  if(live){recursive.rect(x+8,y+10,x+82,y+65,28,125,112);recursive.circle({double(x+60),double(y+35)},3,245,245,245);}
  auto hidden=recursive.detect();
  check(!hidden.valid&&hidden.reason.find("Viewer covers")!=std::string::npos,"viewer border rejects hidden corner with text or recursive video");
 }
 Fixture blue=f;blue.circle({200,350},7,20,30,60);
 check(blue.detect().valid,"dark blue object ball is not a viewer panel");
 Fixture outside=f;outside.rect(40,0,200,30,16,18,31);
 check(outside.detect().valid,"compact PiP outside table preserves detection");
 Fixture blackBall=f;blackBall.circle({200,350},7,12,12,12);blackBall.circle({200,348},4,245,245,245);
 auto blackState=blackBall.detect();bool eightFound=false;for(auto b:blackState.balls)eightFound|=b.kind==eight;
 check(eightFound,"black ball with large white number spot stays ineligible by default");
 f.circle({210,250},7,245,245,245);check(!f.detect().valid,"ambiguous cue fails closed");
 Fixture blank;check(!blank.detect().valid,"empty table fails closed");
 std::vector<uint8_t> black(320*600*4);check(!detectBGRA(black.data(),320,600,1280).valid,"black frame rejected");
 check(!detectBGRA(nullptr,320,600,1280).valid,"null input rejected");
 check(!detectBGRA(black.data(),320,600,100).valid,"invalid row stride rejected");
 Fixture missing;missing.circle({155,420},7,245,245,245);missing.rect(15,280,45,320,90,65,55);check(!missing.detect().valid,"missing pocket fails closed");
 Fixture moving;moving.circle({155,420},7,245,245,245);moving.circle({100,170},7,220,35,40);
 auto start=std::chrono::steady_clock::now();for(int i=0;i<30;++i){auto frame=moving.detect();if(!frame.valid)return 2;}
 auto ms=std::chrono::duration<double,std::milli>(std::chrono::steady_clock::now()-start).count()/30;
 std::cout<<"RESULT: "<<checks<<" checks passed. Synthetic 320x600 analysis mean "<<ms<<" ms (host only).\n";
}
