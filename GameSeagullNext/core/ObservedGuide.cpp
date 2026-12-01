#include "Seagull.hpp"
#include <algorithm>
#include <array>
namespace sg {
namespace {
struct PixelReader {
 const uint8_t* p;int w,h,stride;double reference=245;
 double white(double x,double y)const {
  int ix=int(std::round(x)),iy=int(std::round(y));if(ix<0||iy<0||ix>=w||iy>=h)return 0;
  auto a=p+iy*stride+ix*4;int hi=std::max({int(a[0]),int(a[1]),int(a[2])}),lo=std::min({int(a[0]),int(a[1]),int(a[2])});
  return hi-lo<reference*.23?std::clamp((lo-reference*.55)/(reference*.32),0.,1.):0;
 }
};
}
void observeGuide(State& s,const uint8_t* pixels,int w,int h,int stride){
 if(!s.valid)return;
 int ci=-1;for(int i=0;i<int(s.balls.size());++i)if(s.balls[i].kind==cue)ci=i;
 if(ci<0)return;
 PixelReader im{pixels,w,h,stride};V cp=s.balls[ci].p,d=unit(s.aim),normal{-d.y,d.x};double r=s.balls[ci].r;
 double reference=0;
 for(int yy=int(cp.y-r*.6);yy<=cp.y+r*.6;++yy)for(int xx=int(cp.x-r*.6);xx<=cp.x+r*.6;++xx){
  if(xx<0||yy<0||xx>=w||yy>=h)continue;
  const auto* a=pixels+yy*stride+xx*4;reference=std::max(reference,double(std::min({a[0],a[1],a[2]})));
 }
 im.reference=std::clamp(reference,180.,255.);
 constexpr int count=32;std::array<V,count> directions;
 for(int i=0;i<count;++i){double a=i*6.283185307179586/count;directions[i]={std::cos(a),std::sin(a)};}
 auto ringScore=[&](V center,double rad){
  double sum=0,empty=0;int sectors=0;
  for(int i=0;i<count;++i){V a=center+directions[i]*rad;double v=im.white(a.x,a.y);sum+=v;sectors+=v>.45;
   V b=center+directions[i]*(rad*.45);empty+=im.white(b.x,b.y);
  }
  if(sectors<16||empty/count>.25)return -1.;
  return sum/count-empty/count*.8;
 };
 bool shortContact=false;
 if(s.aimConfidence<.65){
  double bestLocal=.8;V target;
  for(double y=cp.y-r*5;y<=cp.y+r*5;y+=1)for(double x=cp.x-r*5;x<=cp.x+r*5;x+=1){
   V center{x,y};double distance=length(center-cp);if(distance<r*1.5||distance>r*5)continue;
   for(double rad=r*.8;rad<=r*1.25;rad+=.45){double score=ringScore(center,rad);if(score<=bestLocal)continue;
    V ray=unit(center-cp);double white=0,n=0;
    for(double t=r*1.05;t<distance-rad*.9;t+=.5){V q=cp+ray*t;white+=im.white(q.x,q.y);++n;}
    if(n>=r*.8&&white/n>.7){bestLocal=score;target=center;}
   }
  }
  if(bestLocal>.8){shortContact=true;s.aim=unit(target-cp);s.aimConfidence=.7;d=s.aim;normal={-d.y,d.x};}
 }
 if(s.aimConfidence<.65){
  double best=0,second=0;int chosen=0;std::array<double,720> scores{};
  for(int i=0;i<720;++i){double angle=i*3.141592653589793/360;V ray{std::cos(angle),std::sin(angle)};
   double score=0,gap=0;
   for(double t=r*1.8;t<r*12;t+=.5){V a=cp+ray*t;if(!s.table.inside(a,r))break;
    double value=im.white(a.x,a.y);score+=value;if(value>.4)gap=0;else gap+=.5;if(gap>r*2)break;
   }
   scores[i]=score;if(score>best){best=score;chosen=i;}
  }
  for(int i=0;i<720;++i){int delta=std::abs(i-chosen);delta=std::min(delta,720-delta);if(delta>24)second=std::max(second,scores[i]);}
  if(best<r*5||best-second<r)return;
  double angle=chosen*3.141592653589793/360;s.aim={std::cos(angle),std::sin(angle)};s.aimConfidence=.7;
  d=s.aim;normal={-d.y,d.x};
 }
 double best=.40;V endpoint;double ringRadius=0;
 double diagonal=std::hypot(s.table.right-s.table.left,s.table.bottom-s.table.top);
 for(double t=r*(shortContact?1.5:2.5);t<diagonal;t+=1){
  V along=cp+d*t;if(!s.table.inside(along,-r*2))break;
  // Coarse angle error accumulates along long guides; allow a small cone.
  double range=std::min(r*2,r+t*.018);
  for(double off=-range;off<=range;off+=1){V center=along+normal*off;
   for(double rad=r*.8;rad<=r*1.25;rad+=.45){double score=ringScore(center,rad);
    if(score>best){best=score;endpoint=center;ringRadius=rad;}
   }
  }
 }
 if(ringRadius==0)return;
 V seed=endpoint;double seedRadius=ringRadius;
 for(double dy=-1;dy<=1;dy+=.25)for(double dx=-1;dx<=1;dx+=.25)for(double dr=-.5;dr<=.5;dr+=.25){
  V center=seed+V{dx,dy};double score=ringScore(center,seedRadius+dr);
  if(score>best){best=score;endpoint=center;ringRadius=seedRadius+dr;}
 }
 if(best<.62)return;
 // An endpoint must actually be connected to the white cue guideline.
 V incoming=unit(endpoint-cp);double white=0,total=0;
 bool nearContact=length(endpoint-cp)<r*5;
 for(double t=r*(nearContact?1.05:1.8);t<length(endpoint-cp)-ringRadius*(nearContact?.9:1.4);t+=(nearContact?.5:1)){V a=cp+incoming*t;white+=im.white(a.x,a.y);++total;}
 if(total<r*(nearContact?.8:1)||white/total<(nearContact?.65:.55))return;
 s.guide.contact=endpoint;s.guide.radius=ringRadius;s.guide.confidence=best;
 s.aim=incoming;s.aimConfidence=std::max(s.aimConfidence,best);
 // Match first contact only, not a later object reached after speculative banks.
 double nearest=1e30;
 for(int i=0;i<int(s.balls.size());++i)if(i!=ci){double distance=length(s.balls[i].p-endpoint);
  if(distance<nearest&&std::abs(distance-(s.balls[i].r+ringRadius))<r*.75){nearest=distance;s.guide.ball=i;}
 }
 auto stub=[&](V origin,V expected,V exclusion,double excludedRadius,V& direction){
  double angle=std::atan2(expected.y,expected.x),high=0;V selected;
  for(double offset=-.7;offset<=.7;offset+=.004){V ray{std::cos(angle+offset),std::sin(angle+offset)};double score=0,seen=0;
   for(double t=r*1.35;t<r*5.8;t+=.5){V a=origin+ray*t;
    if(!s.table.inside(a,0)||length(a-exclusion)<excludedRadius)continue;
    score+=im.white(a.x,a.y);++seen;
   }
   if(seen>r*2&&score>high){high=score;selected=ray;}
  }
  if(high<r*2){
   // Shaded balls can displace the estimated center. Fit the visible outgoing
   // pixels directly instead of requiring a ray through that noisy center.
   std::vector<V> samples;
   for(int y=int(origin.y-r*6);y<=origin.y+r*6;++y)for(int x=int(origin.x-r*6);x<=origin.x+r*6;++x){
    V q{double(x),double(y)},v=q-origin;double distance=length(v);
    if(distance<r*1.5||distance>r*6||dot(unit(v),expected)<.72||length(q-exclusion)<excludedRadius||!s.table.inside(q))continue;
    if(im.white(x,y)>.8)samples.push_back(q);
   }
   if(samples.size()<size_t(r*2))return false;
   V mean;for(auto q:samples)mean=mean+q;mean=mean*(1./samples.size());double xx=0,xy=0,yy=0;
   for(auto q:samples){V v=q-mean;xx+=v.x*v.x;xy+=v.x*v.y;yy+=v.y*v.y;}
   double disc=std::hypot(xx-yy,2*xy),major=(xx+yy+disc)/2,minor=(xx+yy-disc)/2;
   if(major<r*r*2||major<std::max(1.,minor)*10)return false;
   double a=.5*std::atan2(2*xy,xx-yy);V fit{std::cos(a),std::sin(a)};if(dot(fit,expected)<0)fit=fit*-1;
   if(dot(fit,expected)<.65||std::abs(dot(mean-origin,V{-fit.y,fit.x}))>r)return false;
   direction=fit;return true;
  }
  // Fit the direction to guide pixels well away from the object center, reducing
  // angular bias from a one-pixel ball-center error and specular highlights.
  std::vector<V> points;V perpendicular{-selected.y,selected.x};
  for(double t=r*2;t<r*6;t+=.75){V a=origin+selected*t;double bestWhite=.6;V pick;
   for(double off=-1.5;off<=1.5;off+=.5){V q=a+perpendicular*off;
    if(!s.table.inside(q)||length(q-exclusion)<excludedRadius)continue;
    double v=im.white(q.x,q.y);if(v>bestWhite){bestWhite=v;pick=q;}
   }
   if(bestWhite>.6)points.push_back(pick);
  }
  if(points.size()>=6){V mean;for(auto a:points)mean=mean+a;mean=mean*(1./points.size());double xx=0,xy=0,yy=0;
   for(auto a:points){V q=a-mean;xx+=q.x*q.x;xy+=q.x*q.y;yy+=q.y*q.y;}
   double a=.5*std::atan2(2*xy,xx-yy);V fit{std::cos(a),std::sin(a)};if(dot(fit,selected)<0)fit=fit*-1;
   if(dot(fit,selected)>.98)selected=fit;
  }
  direction=selected;return true;
 };
 if(s.guide.ball>=0){
  auto ball=s.balls[s.guide.ball];V expected=unit(ball.p-endpoint);
  s.guide.objectObserved=stub(ball.p,expected,endpoint,ringRadius*1.5,s.guide.objectDirection);
  if(s.guide.objectObserved){
   // The game's ghost circle plus its outgoing guide constrains the struck
   // center more precisely than a shaded/striped disk at this capture scale.
   V refined=endpoint+s.guide.objectDirection*(2*ringRadius);
   if(length(refined-ball.p)<r*.65)s.balls[s.guide.ball].p=refined;
  }
  V residual=incoming-expected*dot(incoming,expected);
  if(length(residual)>.12)s.guide.cueAfterObserved=stub(endpoint,unit(residual),ball.p,ball.r*1.5,s.guide.cueAfterDirection);
 }else{
  double distance[4]={std::abs(endpoint.x-(s.table.left+ringRadius)),std::abs(endpoint.x-(s.table.right-ringRadius)),std::abs(endpoint.y-(s.table.top+ringRadius)),std::abs(endpoint.y-(s.table.bottom-ringRadius))};
  int side=int(std::min_element(distance,distance+4)-distance);
  bool face=false;
  for(const auto& rail:s.table.rails){
   if(side<2&&std::abs(rail.a.x-rail.b.x)<.01&&endpoint.y>=rail.a.y&&endpoint.y<=rail.b.y&&std::abs(rail.a.x-(side==0?s.table.left:s.table.right))<.01)face=true;
   if(side>=2&&std::abs(rail.a.y-rail.b.y)<.01&&endpoint.x>=rail.a.x&&endpoint.x<=rail.b.x&&std::abs(rail.a.y-(side==2?s.table.top:s.table.bottom))<.01)face=true;
  }
  if(face&&distance[side]<r*.75)s.guide.rail=side;
 }
 if(s.guide.confidence>.62)for(auto& ball:s.balls)ball.r=ringRadius;
 // The cue can cross the felt and produce a round-looking component at a
 // highlight. Confirm a long, thin warm-colored rod behind the actual cue,
 // rather than declaring every object behind the cue nonexistent.
 auto warm=[&](V p){int x=int(std::round(p.x)),y=int(std::round(p.y));if(x<0||y<0||x>=w||y>=h)return false;
  const auto* c=pixels+y*stride+x*4;return c[2]>75&&c[2]>c[1]*1.2&&c[1]>c[0]*1.1&&c[1]>c[2]*.25;
 };
 V across{-incoming.y,incoming.x};
 for(int i=int(s.balls.size())-1;i>=0;--i){const auto& ball=s.balls[i];V delta=ball.p-cp;
  if(i==ci||i==s.guide.ball||dot(delta,incoming)>-r*2||std::abs(dot(delta,across))>r)continue;
  double along=0,cross=0,count=0;
  for(double off=-r*.75;off<=r*.75;off+=.5){double hits=0,n=0;
   for(double t=-r*3;t<=r*3;t+=.5){hits+=warm(ball.p+across*off+incoming*t);++n;}
   along=std::max(along,hits/n);
  }
  for(double t=-r*2;t<=r*2;t+=.5){cross+=warm(ball.p+across*t);++count;}
  if(along>.85&&cross/count<.35){s.balls.erase(s.balls.begin()+i);if(s.guide.ball>i)--s.guide.ball;}
 }
}
}
