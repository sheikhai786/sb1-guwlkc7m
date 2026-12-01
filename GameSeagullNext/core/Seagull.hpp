#pragma once
#include <vector>
#include <string>
#include <cstdint>
#include <cmath>
namespace sg {
struct V { double x=0,y=0; V operator+(V b)const{return{x+b.x,y+b.y};} V operator-(V b)const{return{x-b.x,y-b.y};} V operator*(double k)const{return{x*k,y*k};} };
inline double dot(V a,V b){return a.x*b.x+a.y*b.y;}
inline double length(V a){return std::sqrt(dot(a,a));}
inline V unit(V a){double n=length(a);return n>1e-9?a*(1/n):V{};}
enum Kind {unknown=0,cue=1,solid=2,stripe=3,eight=4};
struct Ball { V p; double r=0; Kind kind=unknown; double confidence=0; };
struct Rail { V a,b; };
struct Table {double left=0,top=0,right=0,bottom=0; std::vector<V> pockets; double pocketRadius=0; std::vector<Rail> rails{}; bool inside(V p,double margin=0)const;};
struct ObservedGuide { V contact,objectDirection,cueAfterDirection; double radius=0,confidence=0; int ball=-1,rail=-1; bool objectObserved=false,cueAfterObserved=false; };
struct State {Table table; std::vector<Ball> balls; V aim; double aimConfidence=0,confidence=0; bool valid=false; std::string reason; ObservedGuide guide; double railConfidence=0; double powerFraction=-1;};
struct Segment {V a,b; int role=0;}; // 0 observed cue, 1 observed object, 2 observed cue departure, 3 suggestion, 4 estimated bank
struct Prediction {std::vector<Segment> lines; bool scratch=false; int firstBall=-1,objectPocket=-1;};
struct Shot {int ball=-1,pocket=-1,secondBall=-1; std::string type; double score=0,relativeEffort=0,aimTolerance=0; bool scratch=false,stableGeometry=false; std::vector<Segment> lines;};
struct Options {Kind group=unknown; bool eightAllowed=false,banks=true,combinations=true;};
struct Motion {Ball ball; V velocity; bool pocketed=false;};
struct Dynamics {double deceleration=15,ballRestitution=1,railRestitution=.8,linearDrag=0,stopSpeed=0;};
// Units: detected-table pixels and seconds. Defaults are uncalibrated, not GamePigeon measurements.
struct FullShot {std::vector<std::vector<V>> paths;std::vector<V> ends;std::vector<bool> pocketed;double seconds=0;bool complete=false;};
FullShot simulateShot(const State&,double power);
void advance(std::vector<Motion>& balls,const Table& table,double seconds,const Dynamics& parameters={});
double rayCircle(V p,V d,V c,double r);
double segmentDistance(V p,V a,V b);
bool clearPath(V a,V b,double radius,const std::vector<Ball>& balls,int ignoreA=-1,int ignoreB=-1);
Prediction predict(const State& s,V direction,int maxRails=3);
std::vector<Shot> optimize(const State& s,const Options& options={});
void observeGuide(State& s,const uint8_t* pixels,int width,int height,int stride);
Prediction predictObserved(const State& s);
State detectBGRA(const uint8_t* pixels,int width,int height,int stride);
std::string json(const State& s,const Options& options={});
}
