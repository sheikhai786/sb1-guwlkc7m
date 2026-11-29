#include "../core/Seagull.hpp"
#include <algorithm>
#include <cassert>
#include <iostream>
#include <random>
using namespace sg;
int main(){
 std::mt19937 random(20261129);int frames=0,states=0;
 for(int n=0;n<96;++n){
  int w=64+random()%577,h=64+random()%577,stride=w*4+4*(random()%9);
  std::vector<uint8_t> pixels(size_t(stride)*h);
  for(auto& byte:pixels)byte=uint8_t(random()%256);
  if(n%3==0)std::fill(pixels.begin(),pixels.end(),uint8_t(n));
  if(n%3==1)for(int y=h/8;y<h*7/8;++y)for(int x=w/8;x<w*7/8;++x){auto p=pixels.data()+y*stride+x*4;p[0]=110;p[1]=125;p[2]=25;p[3]=255;}
  const auto s=detectBGRA(pixels.data(),w,h,stride);
  assert(s.balls.size()<=17);
  for(auto b:s.balls){assert(std::isfinite(b.p.x)&&std::isfinite(b.p.y)&&std::isfinite(b.r));}
  ++frames;
 }
 Table table{0,0,200,400,{{0,0},{200,0},{0,200},{200,200},{0,400},{200,400}},8};
 table.rails={{{15,0},{185,0}},{{15,400},{185,400}},{{0,15},{0,185}},{{0,215},{0,385}},{{200,15},{200,185}},{{200,215},{200,385}}};
 for(int n=0;n<96;++n){
  State s;s.valid=true;s.table=table;
  for(int i=0;i<6;++i)s.balls.push_back({{10.+random()%181,10.+random()%381},5,i==0?cue:solid,1});
  double a=(random()%3600)*3.141592653589793/1800;
  auto p=predict(s,{std::cos(a),std::sin(a)},3);
  for(auto line:p.lines)for(V v:{line.a,line.b})assert(std::isfinite(v.x)&&std::isfinite(v.y)&&std::abs(v.x)<1000&&std::abs(v.y)<1000);
  Options o;o.banks=false;o.combinations=false;
  for(auto shot:optimize(s,o)){
   assert(shot.ball>0&&shot.ball<int(s.balls.size())&&shot.pocket>=0&&shot.pocket<int(table.pockets.size()));
   assert(std::isfinite(shot.score)&&shot.score>=0&&shot.score<=100);
   for(auto line:shot.lines)for(V v:{line.a,line.b})assert(std::isfinite(v.x)&&std::isfinite(v.y));
  }
  ++states;
 }
 std::cout<<"PASS: "<<frames<<" deterministic noisy/padded input frames and "<<states<<" randomized geometry states\n";
}
