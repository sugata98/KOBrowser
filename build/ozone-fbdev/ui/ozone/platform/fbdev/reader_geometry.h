// Copyright 2026 KOBrowser contributors. BSD-3-Clause.
#ifndef UI_OZONE_PLATFORM_FBDEV_READER_GEOMETRY_H_
#define UI_OZONE_PLATFORM_FBDEV_READER_GEOMETRY_H_
#include <algorithm>
#include <cstdint>

namespace kobo {
struct Box { int x, y, w, h; };
// Physical panel stays in portrait. Rotate damage, not the whole desktop.
struct Panel {
  int width, height, turn;  // +1 clockwise, -1 counterclockwise
  Box physical(Box b) const {
    if (turn > 0) return {width-b.y-b.h, b.x, b.h, b.w};
    if (turn < 0) return {b.y, height-b.x-b.w, b.h, b.w};
    return b;
  }
  void touch(float& x, float& y) const {
    float px=x, py=y;
    if (turn > 0) { x=py; y=width-1-px; }
    if (turn < 0) { x=height-1-py; y=px; }
  }
};

// Deadlines use input time, independent of ongoing frame damage.
struct Cleanup {
  int64_t last = -60000, due = 0;
  int distance = 0;
  void motion(int pixels, int threshold, int gap, int64_t now) {
    if (gap <= 0) return;
    distance = std::min(threshold, distance + pixels);
    if (distance >= threshold)
      due = std::max(now + 1000, last + gap);
  }
  bool take(int64_t now, bool touching, bool manual) {
    if (!manual && (touching || !due || now < due)) return false;
    distance = 0;
    last = now;
    due = 0;
    return true;
  }
};
}  // namespace kobo
#endif
