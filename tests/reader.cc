#include "reader_geometry.h"
#include <cassert>
#include <iostream>
int main() {
  for(int t : {-1,0,1}) {
    kobo::Panel p{1264,1680,t};
    int w=t?1680:1264,h=t?1264:1680;
    for(int x=0;x<w;++x) for(int y=0;y<h;++y) {
      auto r=p.physical({x,y,1,1});
      assert(r.x>=0 && r.y>=0 && r.x<1264 && r.y<1680);
      float u=r.x,v=r.y;p.touch(u,v);
      assert(u==x && v==y);
    }
    for(auto b : {kobo::Box{0,0,w,h}, kobo::Box{150,165,240,755}}) {
      auto r=p.physical(b);
      assert(r.w*r.h==b.w*b.h);
      for(int x : {b.x,b.x+b.w-1}) for(int y : {b.y,b.y+b.h-1}) {
        auto point=p.physical({x,y,1,1});
        assert(point.x>=r.x&&point.x<r.x+r.w&&point.y>=r.y&&point.y<r.y+r.h);
      }
    }
  }
  kobo::Cleanup c;
  c.motion(20,400,6000,100);
  assert(!c.take(1600,false,false));
  c.motion(380,400,6000,2000);
  c.motion(160,400,6000,2500);
  assert(!c.take(3499,false,false));
  assert(!c.take(3500,true,false));
  assert(c.take(3500,false,false));
  c.motion(1680,400,6000,4000);
  for(int i=4000;i<9500;i+=25) assert(!c.take(i,false,false));
  assert(c.take(9500,false,false));
  c.motion(1200,400,0,9800);
  assert(!c.take(20000,false,false));
  assert(c.take(20000,false,true));
  std::cout << "Portrait and both landscapes, damage, gestures, cooldown and manual cleanup passed\n";
}
