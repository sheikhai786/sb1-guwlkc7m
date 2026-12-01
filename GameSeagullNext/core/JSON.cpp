#include "Seagull.hpp"
#include <sstream>
#include <iomanip>
namespace sg {
static void point(std::ostream&o,V p){o<<'['<<p.x<<','<<p.y<<']';}
static void lines(std::ostream&o,const std::vector<Segment>&ls){o<<'[';bool first=true;for(auto l:ls){if(!first)o<<',';first=false;o<<"{\"a\":";point(o,l.a);o<<",\"b\":";point(o,l.b);o<<",\"role\":"<<l.role<<'}';}o<<']';}
std::string json(const State&s,const Options&opt){std::ostringstream o;o<<std::fixed<<std::setprecision(3);
 o<<"{\"valid\":"<<(s.valid?"true":"false")<<",\"reason\":\""<<s.reason<<"\",\"confidence\":"<<s.confidence;
 o<<",\"table\":["<<s.table.left<<','<<s.table.top<<','<<s.table.right<<','<<s.table.bottom<<"],\"pockets\":[";
 for(size_t i=0;i<s.table.pockets.size();++i){if(i)o<<',';point(o,s.table.pockets[i]);}o<<"],\"balls\":[";
 for(size_t i=0;i<s.balls.size();++i){if(i)o<<',';auto b=s.balls[i];o<<"{\"p\":";point(o,b.p);o<<",\"r\":"<<b.r<<",\"kind\":"<<int(b.kind)<<'}';}o<<"],\"aimConfidence\":"<<s.aimConfidence<<",\"prediction\":";
 auto pr=predictObserved(s);lines(o,pr.lines);o<<",\"guideContact\":";point(o,s.guide.contact);o<<",\"guideConfidence\":"<<s.guide.confidence<<",\"railConfidence\":"<<s.railConfidence<<",\"guideBall\":"<<s.guide.ball<<",\"guideRail\":"<<s.guide.rail<<",\"objectObserved\":"<<(s.guide.objectObserved?"true":"false")<<",\"firstBall\":"<<pr.firstBall<<",\"objectPocket\":"<<pr.objectPocket;o<<",\"scratch\":"<<(pr.scratch?"true":"false")<<",\"shots\":[";
 auto shots=(s.railConfidence>.7&&s.guide.confidence>=.62&&!s.table.rails.empty())?optimize(s,opt):std::vector<Shot>{};for(size_t i=0;i<shots.size();++i){if(i)o<<',';auto sh=shots[i];o<<"{\"type\":\""<<sh.type<<"\",\"ball\":"<<sh.ball<<",\"pocket\":"<<sh.pocket<<",\"score\":"<<sh.score<<",\"aimTolerance\":"<<sh.aimTolerance<<",\"stableGeometry\":"<<(sh.stableGeometry?"true":"false")<<",\"effort\":"<<sh.relativeEffort<<",\"scratch\":"<<(sh.scratch?"true":"false")<<",\"lines\":";lines(o,sh.lines);o<<'}';}o<<"],\"powerFraction\":"<<s.powerFraction;
 auto full=simulateShot(s,s.powerFraction);o<<",\"fullShotComplete\":"<<(full.complete?"true":"false")<<",\"fullShotSeconds\":"<<full.seconds<<",\"fullShotPaths\":[";
 for(size_t i=0;i<full.paths.size();++i){if(i)o<<',';o<<"{\"ball\":"<<i<<",\"pocketed\":"<<(full.pocketed[i]?"true":"false")<<",\"points\":[";for(size_t j=0;j<full.paths[i].size();++j){if(j)o<<',';point(o,full.paths[i][j]);}o<<"]}";}
 o<<"]}";return o.str();}
}
