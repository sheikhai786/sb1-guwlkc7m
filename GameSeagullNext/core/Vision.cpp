#include "Seagull.hpp"
#include <algorithm>
#include <queue>
#include <numeric>
#include <array>
namespace sg {
struct RGB{int r,g,b;};
struct Image{const uint8_t*p;int w,h,stride;RGB at(int x,int y)const{x=std::clamp(x,0,w-1);y=std::clamp(y,0,h-1);auto q=p+y*stride+x*4;return{q[2],q[1],q[0]};}};
struct Chroma{double hue,saturation;int value;};
static Chroma chroma(RGB c){
 int hi=std::max({c.r,c.g,c.b}),lo=std::min({c.r,c.g,c.b}),delta=hi-lo;
 if(delta==0)return{0,0,hi};
 double hue=hi==c.r?60.*(c.g-c.b)/delta:hi==c.g?120.+60.*(c.b-c.r)/delta:240.+60.*(c.r-c.g)/delta;
 if(hue<0)hue+=360;
 return{hue,double(delta)/std::max(1,hi),hi};
}
static double hueDistance(double a,double b){double d=std::abs(a-b);return std::min(d,360-d);}
struct ClothModel{
 double hue=0,saturation=0;bool valid=false;
 bool matches(RGB c)const{auto q=chroma(c);return valid&&q.value>40&&q.saturation>std::max(.32,saturation*.72)&&hueDistance(q.hue,hue)<18;}
};
static ClothModel findCloth(const Image& im){
 // Fit the dominant saturated surface in the central screen. Gray Messages UI,
 // black pockets and white guides cannot vote for a cloth color. Saturation
 // separates red cloth from the less-saturated wooden surround.
 std::array<int,36> histogram{};std::vector<Chroma> samples;
 for(int y=im.h/10;y<im.h*9/10;y+=2)for(int x=im.w/10;x<im.w*9/10;x+=2){
  auto c=chroma(im.at(x,y));if(c.value<=45||c.saturation<.35)continue;
  histogram[int(c.hue/10)%36]+=int(c.saturation*8);samples.push_back(c);
 }
 int best=-1,score=0;
 for(int i=0;i<36;++i){int n=histogram[(i+35)%36]+histogram[i]+histogram[(i+1)%36];if(n>score){score=n;best=i;}}
 if(best<0)return{};
 double sx=0,sy=0;std::vector<double> saturations;
 for(auto c:samples)if(hueDistance(c.hue,best*10.+5)<20){double a=c.hue*3.141592653589793/180;sx+=std::cos(a);sy+=std::sin(a);saturations.push_back(c.saturation);}
 if(saturations.size()<size_t(im.w*im.h/80))return{};
 std::sort(saturations.begin(),saturations.end());double hue=std::atan2(sy,sx)*180/3.141592653589793;if(hue<0)hue+=360;
 return{hue,saturations[saturations.size()/2],true};
}
struct Component{std::vector<int> ids;int l=10000,t=10000,r=0,b=0;};
static std::vector<Component> components(std::vector<uint8_t> mask,int w,int h){
 std::vector<Component> out;std::vector<int> q;
 for(int i=0;i<w*h;++i)if(mask[i]){Component c;q.clear();q.push_back(i);mask[i]=0;
  for(size_t k=0;k<q.size();++k){int a=q[k],x=a%w,y=a/w;c.ids.push_back(a);c.l=std::min(c.l,x);c.r=std::max(c.r,x);c.t=std::min(c.t,y);c.b=std::max(c.b,y);
   constexpr int dx[4]={-1,1,0,0},dy[4]={0,0,-1,1};
   for(int j=0;j<4;++j){int nx=x+dx[j],ny=y+dy[j];if(nx>=0&&nx<w&&ny>=0&&ny<h&&mask[ny*w+nx]){mask[ny*w+nx]=0;q.push_back(ny*w+nx);}}
  }out.push_back(std::move(c));
 }return out;
}
State detectBGRA(const uint8_t*p,int w,int h,int stride){
 State s;s.reason="No supported table";
 if(!p||w<64||h<64||w>1280||h>1280||stride<w*4)return s;
 Image im{p,w,h,stride};std::vector<uint8_t> mask(w*h);
 const auto cloth=findCloth(im);if(!cloth.valid){s.reason="Cloth color unclear";return s;}
 auto felt=[&](RGB c){return cloth.matches(c);};
 for(int y=0;y<h;++y)for(int x=0;x<w;++x)mask[y*w+x]=felt(im.at(x,y));
 auto cs=components(mask,w,h);if(cs.empty())return s;
 auto table=std::max_element(cs.begin(),cs.end(),[](auto&a,auto&b){return a.ids.size()<b.ids.size();});
 double tw=table->r-table->l+1,th=table->b-table->t+1,aspect=std::max(tw,th)/std::min(tw,th);
 if(table->ids.size()<w*h*.20||aspect<1.5||aspect>2.35||table->ids.size()/(tw*th)<.70)return s;
 s.table={double(table->l),double(table->t),double(table->r),double(table->b),{},0};
 // Detect the viewer's enclosing navy panel over the WHOLE image, not just
 // its dark pixels inside the cloth. A live miniature table fills the panel
 // with green and defeated the old interior-only test (especially after
 // rotation/downsampling). The enclosing box remains occluded even when its
 // contents resemble a second valid table. Never infer the hidden pocket.
 double nominalRadius=std::min(tw,th)/36.;
 std::vector<uint8_t> panels(w*h);
 for(int y=0;y<h;++y)for(int x=0;x<w;++x){auto c=im.at(x,y);
  panels[y*w+x]=c.r<65&&c.g<75&&c.b<90&&c.b>c.r+5&&c.b>=c.g&&!felt(c);
 }
 for(const auto& panel:components(panels,w,h)){
  double pw=panel.r-panel.l+1,ph=panel.b-panel.t+1;
  if(std::min(pw,ph)<nominalRadius*5||std::max(pw,ph)<nominalRadius*9||panel.ids.size()<nominalRadius*nominalRadius*5)continue;
  // Touching the visible felt box includes the six pocket mouths at its edge.
  // Require a real overlap, not a panel merely alongside the table.
  double overlapW=std::min(double(panel.r),s.table.right)-std::max(double(panel.l),s.table.left);
  double overlapH=std::min(double(panel.b),s.table.bottom)-std::max(double(panel.t),s.table.top);
  if(overlapW>nominalRadius*.35&&overlapH>nominalRadius*.35){
   s.reason="Viewer covers table - shrink or move it beside the rails";return s;
  }
 }
 // A PiP/status panel can cover balls AND resemble black pocket mouths. Reject
 // large dark regions inside the playing surface before any pocket inference.
 // Small balls and rail shadows are below the area and width/height thresholds.
 std::vector<uint8_t> obstruction(w*h);
 int inset=int(nominalRadius*2);
 for(int y=table->t+inset;y<table->b-inset;++y)for(int x=table->l+inset;x<table->r-inset;++x){
  auto c=im.at(x,y);obstruction[y*w+x]=std::max({c.r,c.g,c.b})<80&&!felt(c);
 }
 for(const auto& region:components(obstruction,w,h)){
  if(region.ids.size()>tw*th*.006&&region.r-region.l>nominalRadius*4&&region.b-region.t>nominalRadius*4){
   s.reason="Table obstructed - shrink or move viewer beside the rails";return s;
  }
 }
 RGB base{};for(int id:table->ids){auto c=im.at(id%w,id/w);base.r+=c.r;base.g+=c.g;base.b+=c.b;}
 int n=(int)table->ids.size();base.r/=n;base.g/=n;base.b/=n;
 std::fill(mask.begin(),mask.end(),0);
 for(int y=table->t+2;y<table->b-1;++y)for(int x=table->l+2;x<table->r-1;++x){auto c=im.at(x,y);int dist=int((std::abs(c.r-base.r)+std::abs(c.g-base.g)+std::abs(c.b-base.b))*120./std::clamp(std::max({base.r,base.g,base.b}),70,180));mask[y*w+x]=dist>85;}
 // Opening separates thin guidelines from ball silhouettes before connected components.
 std::vector<uint8_t> eroded(w*h),opened(w*h);
 for(int y=1;y<h-1;++y)for(int x=1;x<w-1;++x){bool all=true;for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=1;++dx)all=all&&mask[(y+dy)*w+x+dx];eroded[y*w+x]=all;}
 for(int y=1;y<h-1;++y)for(int x=1;x<w-1;++x){bool any=false;for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=1;++dx)any=any||eroded[(y+dy)*w+x+dx];opened[y*w+x]=any;}
 auto blobs=components(opened,w,h);double nominal=std::min(tw,th)/36.;
 for(auto&b:blobs){double bw=b.r-b.l+1,bh=b.b-b.t+1,ratio=bw/bh,area=b.ids.size(),fill=area/(bw*bh);
  if(b.l<=table->l+3||b.t<=table->t+3||b.r>=table->r-3||b.b>=table->b-3)continue;
  if(ratio<.68||ratio>1.46||bw<nominal*1.25||bw>nominal*3.1||bh<nominal*1.25||bh>nominal*3.1||fill<.53||fill>.96)continue;
  V center{(b.l+b.r)*.5,(b.t+b.b)*.5};double r=(bw+bh)*.25;
  if(!s.table.inside(center,r*.9))continue;
  int whites=0,darks=0,all=0;for(int y=b.t;y<=b.b;++y)for(int x=b.l;x<=b.r;++x)if(length(V{double(x),double(y)}-center)<r*.8){auto c=im.at(x,y);int hi=std::max({c.r,c.g,c.b}),lo=std::min({c.r,c.g,c.b});whites+=(lo>175&&hi-lo<48);darks+=(hi<65);++all;}
  double white=double(whites)/std::max(1,all),dark=double(darks)/std::max(1,all);
  Kind kind=white>.88?cue:dark>.72?eight:white>.24?stripe:solid;
  s.balls.push_back({center,r,kind,.65});
 }
 // Circular contrast search also resolves balls connected to the cue stick, guidelines or each other.
 // Components alone cannot split those shapes. The search is bounded at the 640 px capture size.
 struct Candidate{V p;double r,score;};std::vector<Candidate> candidates;
 constexpr int rings=24;V directions[rings];for(int k=0;k<rings;++k){double a=k*6.283185307179586/rings;directions[k]={std::cos(a),std::sin(a)};}
 auto difference=[&](RGB c){return int((std::abs(c.r-base.r)+std::abs(c.g-base.g)+std::abs(c.b-base.b))*120./std::clamp(std::max({base.r,base.g,base.b}),70,180));};
 for(int y=table->t+int(nominal);y<table->b-nominal;y+=2)for(int x=table->l+int(nominal);x<table->r-nominal;x+=2){
  if(difference(im.at(x,y))<45)continue;
  for(double factor:{.85,1.0,1.15}){double rad=nominal*factor;int edge=0,inside=0,outside=0,bins[8]={},k=0;double strength=0;
   for(V d:directions){auto a=im.at(int(x+d.x*rad*.72),int(y+d.y*rad*.72)),b=im.at(int(x+d.x*rad*1.30),int(y+d.y*rad*1.30));
    int di=difference(a),doo=difference(b);inside+=di>45;outside+=doo<80;edge+=(di-doo)>35;bins[k++/3]+=(di-doo)>35;strength+=std::max(0,std::min(200,di-doo));
   }
   int sectors=0;for(int bin:bins)sectors+=bin>=2;
   if(inside>=17&&outside>=16&&edge>=14&&sectors>=6)candidates.push_back({{double(x),double(y)},rad,edge*10.+strength/rings});
  }
 }
 std::sort(candidates.begin(),candidates.end(),[](auto a,auto b){return a.score>b.score;});
 for(auto c:candidates){
  int filled=0,total=0;
  for(int yy=int(c.p.y-c.r*.45);yy<=c.p.y+c.r*.45;++yy)for(int xx=int(c.p.x-c.r*.45);xx<=c.p.x+c.r*.45;++xx){
   if(length(V{double(xx),double(yy)}-c.p)>c.r*.45)continue;
   filled+=difference(im.at(xx,yy));++total;
  }
  if(filled<std::max(1,total)*60)continue;
  bool close=false;for(auto b:s.balls)if(length(b.p-c.p)<(b.r+c.r)*.82)close=true;
  if(close||!s.table.inside(c.p,c.r*.9))continue;
  // Do not mistake an isolated fragment of a pocket for a ball.
  bool nearEdge=c.p.x-s.table.left<c.r*1.5||s.table.right-c.p.x<c.r*1.5||c.p.y-s.table.top<c.r*1.5||s.table.bottom-c.p.y<c.r*1.5;
  if(nearEdge)continue;
  s.balls.push_back({c.p,c.r,unknown,.55});if(s.balls.size()>16)break;
 }
 if(s.balls.empty()||s.balls.size()>16){s.reason="Ball segmentation uncertain";return s;}
 std::vector<double> radii;for(auto b:s.balls)radii.push_back(b.r);std::sort(radii.begin(),radii.end());double r=radii[radii.size()/2];
 for(auto&b:s.balls)b.r=r;
 // Classify from disk AND peripheral white area, reducing confusion with the white number spot.
 for(auto&b:s.balls){int white=0,dark=0,total=0,outerWhite=0,outer=0,colored=0;
  for(int y=int(b.p.y-b.r);y<=b.p.y+b.r;++y)for(int x=int(b.p.x-b.r);x<=b.p.x+b.r;++x){double dist=length(V{double(x),double(y)}-b.p);if(dist>b.r*.85)continue;auto c=im.at(x,y);int hi=std::max({c.r,c.g,c.b}),lo=std::min({c.r,c.g,c.b});bool isWhite=lo>175&&hi-lo<48;white+=isWhite;dark+=hi<65;colored+=hi-lo>55;++total;if(dist>b.r*.55){outerWhite+=isWhite;++outer;}}
  double wf=double(white)/std::max(1,total),df=double(dark)/std::max(1,total),ow=double(outerWhite)/std::max(1,outer);
  b.kind=wf>.82?cue:(df>.25&&double(colored)/std::max(1,total)<.12)?eight:ow>.28?stripe:solid;
 }
 if(s.balls.empty()||s.balls.size()>16){s.reason="Ball segmentation uncertain";return s;}
 
 auto&t=s.table;std::vector<V> anchors{{t.left,t.top},{t.right,t.top},{t.left,t.bottom},{t.right,t.bottom}};
 if(th>tw){anchors.push_back({t.left,(t.top+t.bottom)/2});anchors.push_back({t.right,(t.top+t.bottom)/2});}
 else{anchors.push_back({(t.left+t.right)/2,t.top});anchors.push_back({(t.left+t.right)/2,t.bottom});}
 // Verify dark pocket mouths near geometrical anchors; do not silently assume six detected pockets.
 for(V a:anchors){double sx=0,sy=0;int count=0;for(int y=int(a.y-r*1.6);y<=a.y+r*1.6;++y)for(int x=int(a.x-r*1.6);x<=a.x+r*1.6;++x){auto c=im.at(x,y);if(std::max({c.r,c.g,c.b})<48){sx+=x;sy+=y;++count;}}
  if(count>r*r*.35)t.pockets.push_back({sx/count,sy/count});
  else {
   // Selected pockets glow cyan instead of black. Require a compact cyan
   // patch at the anchor, distinct from the estimated cloth hue.
   double gx=0,gy=0;int glow=0;
   for(int y=int(a.y-r*1.6);y<=a.y+r*1.6;++y)for(int x=int(a.x-r*1.6);x<=a.x+r*1.6;++x){
    auto c=im.at(x,y);if(!felt(c)&&c.b>65&&c.b>c.g*1.12&&c.g>c.r*1.4){gx+=x;gy+=y;++glow;}
   }
   int outerGlow=0;
   for(int k=0;k<32;++k){double angle=k*6.283185307179586/32;auto c=im.at(int(a.x+std::cos(angle)*r*2.5),int(a.y+std::sin(angle)*r*2.5));outerGlow+=!felt(c)&&c.b>65&&c.b>c.g*1.12&&c.g>c.r*1.4;}
   if(glow>r*r*.65&&outerGlow<8&&length(V{gx/glow,gy/glow}-a)<r)t.pockets.push_back({gx/glow,gy/glow});
  }
 }
 t.pocketRadius=r*1.65;
 int cueCount=0,ci=-1;for(int i=0;i<(int)s.balls.size();++i)if(s.balls[i].kind==cue){++cueCount;ci=i;}
 if(cueCount==0){
  // Conservative recovery: bright disk core AND a unique connected game guide.
  // A scene-wide radius estimate may include cloth at the cue's perimeter.
  for(auto& b:s.balls){int white=0,total=0;
   for(int y=int(b.p.y-b.r*.55);y<=b.p.y+b.r*.55;++y)for(int x=int(b.p.x-b.r*.55);x<=b.p.x+b.r*.55;++x){
    if(length(V{double(x),double(y)}-b.p)>b.r*.55)continue;
    auto c=im.at(x,y);white+=std::min({c.r,c.g,c.b})>190&&std::max({c.r,c.g,c.b})-std::min({c.r,c.g,c.b})<35;++total;
   }
   if(total>0&&double(white)/total>.95)b.kind=cue;
  }
  // All promoted candidates must pass the connected-guide check below.
  cueCount=-1;
 }
 if(cueCount>1||cueCount==-1){
  // A mostly white stripe can resemble the cue at capture resolution. Require
  // a connected observed guide for exactly one candidate; never choose by brightness alone.
  int connected=0,selected=-1;
  for(int candidate=0;candidate<int(s.balls.size());++candidate)if(s.balls[candidate].kind==cue){
   State probe=s;probe.valid=true;
   for(int j=0;j<int(probe.balls.size());++j)if(j!=candidate&&probe.balls[j].kind==cue)probe.balls[j].kind=stripe;
   observeGuide(probe,p,w,h,stride);
   if(probe.guide.confidence>=.62){++connected;selected=candidate;}
  }
  if(connected==1){for(int j=0;j<int(s.balls.size());++j)if(j!=selected&&s.balls[j].kind==cue)s.balls[j].kind=stripe;ci=selected;cueCount=1;}
 }
 if(cueCount!=1){s.reason="Cue ball ambiguous";return s;}
 if(t.pockets.size()!=6){s.reason="Six pockets not verified";return s;}
 // Cloth-colored cushion trim is not the playing boundary. Its cross-section has a
 // bright bevel followed by a dark seam. Use robust edge profiles, away from
 // pocket mouths; accept only four supported valleys, otherwise do not guess.
 auto seam=[&](int side){
  std::vector<double> profile;int depth=int(nominal*2.8);
  for(int step=1;step<=depth;++step){std::vector<int> samples;
   for(int i=20;i<=80;++i){if(i>44&&i<56)continue;
    double f=i/100.;int x=side<2?int(side==0?t.left+step:t.right-step):int(t.left+tw*f);
    int y=side<2?int(t.top+th*f):int(side==2?t.top+step:t.bottom-step);
    auto c=im.at(x,y);if(felt(c))samples.push_back(std::max({c.r,c.g,c.b}));
   }
   if(samples.size()<20)profile.push_back(255);else{std::sort(samples.begin(),samples.end());profile.push_back(samples[samples.size()/2]);}
  }
  int best=-1;double drop=8;
  for(int i=2;i+2<int(profile.size());++i){double strength=std::min(profile[i-2],profile[i+2])-profile[i];
   if(strength>drop){drop=strength;best=i+1;}
  }
  return best;
 };
 const double outerWalls[4]={t.left,t.right,t.top,t.bottom};
 int left=seam(0),right=seam(1),top=seam(2),bottom=seam(3);
 if(left>0&&right>0&&top>0&&bottom>0){t.left+=left;t.right-=right;t.top+=top;t.bottom-=bottom;s.railConfidence=.8;}
 if(s.railConfidence>.7){
  int faces=0;
  for(int side=0;side<4;++side){
   double lo=side<2?t.top:t.left,hi=side<2?t.bottom:t.right;
   double wall=side==0?t.left:side==1?t.right:side==2?t.top:t.bottom;
   // The mouth interrupts the raised bevel, while flat green cloth can
   // continue underneath it at the inner seam. Sample the bevel for gaps,
   // then place finite collision faces on the independently measured seam.
   double probe=outerWalls[side]+(wall-outerWalls[side])*.4;
   int start=-1,faceCount=0;
   for(int k=int(lo);k<=int(hi)+1;++k){
    int x=side<2?int(std::round(probe)):k,y=side<2?k:int(std::round(probe));
    bool clothPixel=k<=hi&&felt(im.at(x,y));
    if(clothPixel&&start<0)start=k;
    if(!clothPixel&&start>=0){if(k-start>r*4){
      V a=side<2?V{wall,double(start)}:V{double(start),wall};
      V b=side<2?V{wall,double(k-1)}:V{double(k-1),wall};
      t.rails.push_back({a,b});++faceCount;
     }start=-1;
    }
   }
   if(faceCount>0)++faces;
  }
  if(faces!=4){t.rails.clear();s.railConfidence=0;}
 }
 // Remove circular cue-stick/rail fragments admitted by the outer felt box.
 // A ball center must lie inside the measured inner cushion boundary.
 if(s.railConfidence>.7){
  s.balls.erase(std::remove_if(s.balls.begin(),s.balls.end(),[&](const Ball& b){return !t.inside(b.p,b.r*.65);}),s.balls.end());
  ci=-1;for(int i=0;i<int(s.balls.size());++i)if(s.balls[i].kind==cue)ci=i;
  if(ci<0){s.reason="Cue ball outside playing surface";return s;}
 }
 s.valid=true;s.confidence=.65;s.reason="Approximate geometry; uncalibrated";
 // Look for the existing thin white guide starting beyond the cue ball. Never substitute a recommendation for observed aim.
 V cp=s.balls[ci].p;double best=0,runner=0;int bestAngle=0;
 std::vector<double> scores(360);
 for(int a=0;a<360;++a){V d{std::cos(a*3.141592653589793/180),std::sin(a*3.141592653589793/180)};double score=0,seen=0;
  for(double dist=r*1.8;dist<r*8;dist+=1){V q=cp+d*dist;if(!t.inside(q,r))break;
   bool onBall=false;for(int j=0;j<(int)s.balls.size();++j)if(j!=ci&&length(s.balls[j].p-q)<r*1.3)onBall=true;if(onBall)break;
   auto c=im.at((int)q.x,(int)q.y);score+=(std::min({c.r,c.g,c.b})>180&&std::max({c.r,c.g,c.b})-std::min({c.r,c.g,c.b})<45);++seen;
  }scores[a]=seen>r*2?score/seen:0;if(scores[a]>best){best=scores[a];bestAngle=a;}
 }
 for(int a=0;a<360;++a){int diff=std::abs(a-bestAngle);diff=std::min(diff,360-diff);if(diff>12)runner=std::max(runner,scores[a]);}
 if(best>.65&&best-runner>.15){
  // Refine on the length of the visible guide, not only the first few pixels.
  // A one-degree/near-cue estimate caused false grazing collisions at distance.
  double refined=bestAngle,most=-1;
  for(double angle=bestAngle-5;angle<=bestAngle+5;angle+=.1){
   double a=angle*3.141592653589793/180;V d{std::cos(a),std::sin(a)};
   double count=0,gap=0;
   for(double dist=r*1.8;dist<std::hypot(tw,th);dist+=.5){
    V q=cp+d*dist;if(!t.inside(q,r))break;
    bool onBall=false;for(int j=0;j<(int)s.balls.size();++j)if(j!=ci&&length(s.balls[j].p-q)<r*1.15)onBall=true;
    auto c=im.at(int(std::round(q.x)),int(std::round(q.y)));
    bool white=std::min({c.r,c.g,c.b})>180&&std::max({c.r,c.g,c.b})-std::min({c.r,c.g,c.b})<45;
    if(white&&!onBall){count+=1;gap=0;}else gap+=.5;
    if(gap>r*3)break;
   }
   if(count>most){most=count;refined=angle;}
  }
  double a=refined*3.141592653589793/180;s.aim={std::cos(a),std::sin(a)};s.aimConfidence=best;
 }
 observeGuide(s,p,w,h,stride);
 // Portrait power profile only; rotated/unrecognized layouts remain unknown.
 if(th>tw){std::vector<uint8_t> blue(w*h);
  for(int y=int(t.top);y<int(t.bottom);++y)for(int x=0;x<int(t.left*.65);++x){auto c=im.at(x,y);blue[y*w+x]=c.b>130&&c.b>c.r+20&&c.g>c.r+20;}
  int found=0;double fraction=-1;
  for(auto b:components(blue,w,h)){double bw=b.r-b.l+1,bh=b.b-b.t+1;
   if(bw<r||bw>r*5.5||bh<bw*.5||bh>(t.bottom-t.top)*.6||b.ids.size()<bw*bh*.6)continue;
   if(b.t<t.top+(t.bottom-t.top)*.15||b.t>t.top+(t.bottom-t.top)*.3)continue;
   ++found;fraction=std::clamp(bh/((t.bottom-t.top)*.55),0.,1.);
  }
  if(found==1)s.powerFraction=fraction;
 }

 return s;
}
}
