#include "Seagull.hpp"
#include <algorithm>
namespace sg {
FullShot simulateShot(const State& s,double power){
 FullShot out;
 if(!s.valid||s.railConfidence<.7||s.guide.confidence<.62||!std::isfinite(power)||power<=0||power>1||s.balls.empty()||s.balls.size()>16)return out;
 int cueId=-1;double radius=0;
 for(int i=0;i<int(s.balls.size());++i){const auto& b=s.balls[i];if(!std::isfinite(b.p.x)||!std::isfinite(b.p.y)||!std::isfinite(b.r)||b.r<=0)return out;if(b.kind==cue){if(cueId>=0)return out;cueId=i;radius=b.r;}}
 if(cueId<0||length(s.aim)<.9)return out;
 for(size_t i=0;i<s.balls.size();++i)for(size_t j=i+1;j<s.balls.size();++j)if(length(s.balls[i].p-s.balls[j].p)<s.balls[i].r+s.balls[j].r-.25)return out;
 std::vector<Motion> bs;for(auto b:s.balls){bs.push_back({b,{},false});out.paths.push_back({b.p});}
 // Provisional profile from the supplied recording: ~1800 px/s at r~9px,
 // exponential drag fitted on straight segments. Restitution remains assumed.
 bs[cueId].velocity=unit(s.aim)*(200*radius*power);
 Dynamics parameters;parameters.deceleration=0;parameters.linearDrag=.632564;parameters.stopSpeed=radius*.8;
 constexpr double dt=1./120.;int points=int(bs.size());
 for(int step=0;step<1800;++step){
  advance(bs,s.table,dt,parameters);out.seconds=(step+1)*dt;bool active=false;
  for(size_t i=0;i<bs.size();++i){auto& path=out.paths[i];V p=bs[i].ball.p;if(!s.table.inside(p,-radius*4)){out.paths.clear();return out;}active|=!bs[i].pocketed&&length(bs[i].velocity)>0;
   if(length(p-path.back())<radius*.025)continue;
   if(path.size()>=2&&segmentDistance(path.back(),path[path.size()-2],p)<radius*.04&&dot(unit(path.back()-path[path.size()-2]),unit(p-path.back()))>.999){path.back()=p;}
   else {path.push_back(p);if(++points>256){out.paths.clear();return out;}}
  }
  if(!active){out.complete=true;break;}
 }
 for(auto b:bs){out.pocketed.push_back(b.pocketed);out.ends.push_back(b.ball.p);}
 if(!out.complete){out.paths.clear();out.ends.clear();out.pocketed.clear();}
 return out;
}
}
