// SPDX-License-Identifier: LGPL-3.0-only
// Worn asphalt and crushed stone. Run from assets/roads/pavement as described in ../README.md.
#include <algorithm>
#include <cmath>
#include <filesystem>
#include <iostream>
#include <png.h>
#include <stdexcept>
#include <vector>

using namespace std;
namespace fs = std::filesystem;
const fs::path staging = ".pavement-staging";
constexpr int tile = 64;
constexpr int L = 16 * tile; // Noise periods wrap across the full material.
struct Color {
  float r, g, b;
  Color operator+(Color c) const { return {r + c.r, g + c.g, b + c.b}; }
  Color operator+(float x) const { return {r + x, g + x, b + x}; }
  Color operator*(float k) const { return {r * k, g * k, b * k}; }
};
float clamp01(float x) { return max(0.f, min(1.f, x)); }
float sc(float a) { return a * a * (3 - 2 * a); }
float smooth(float a, float b, float x) { return sc(clamp01((x - a) / (b - a))); }
template <class T> T mix(T a, T b, float x) { return a * (1 - x) + b * x; }

// Lattice value noise and Voronoi cells share the same wrapping hash. Only
// wrap the seed, so distances stay continuous across the edge of the map.
unsigned rnd(unsigned x) {
  x ^= x >> 16;
  x *= 0x7feb352dU;
  x ^= x >> 15;
  x *= 0x846ca68bU;
  return x ^ (x >> 16);
}
unsigned key(int x, int y, int k, int n) {
  return (unsigned)((x % n + n) % n) * 155973091U + ((y % n + n) % n) * 313372697U + k * 0x9e3779b9U;
}
float dice(unsigned v) { return (rnd(v) >> 8) * (1.f / 16777216); }
float noise(float x, float y, int n, int seed) {
  float a = x * (n / (float)L), b = y * (n / (float)L);
  int i = floorf(a), j = floorf(b);
  a = sc(a - i);
  b = sc(b - j);
  return 2 * mix(mix(dice(key(i, j, seed, n)), dice(key(i + 1, j, seed, n)), a),
                 mix(dice(key(i, j + 1, seed, n)), dice(key(i + 1, j + 1, seed, n)), a), b) -
         1;
}
struct V {
  float edge, rad, id, u, v;
};
V vor(float x, float y, int n, int k, float jitter = .98) {
  float step = L / (float)n;
  x /= step;
  y /= step;
  int cx = floorf(x), cy = floorf(y);
  float lo = 999, hi = 999, id = 0, xx = 0, yy = 0;
  for (int j = cy - 1; j <= cy + 1; j++)
    for (int i = cx - 1; i <= cx + 1; i++) {
      unsigned h = key(i, j, k, n);
      float u = x - i - .5f - (dice(h) - .5f) * jitter, v = y - j - .5f - (dice(h + 7) - .5f) * jitter;
      float d = u * u + v * v;
      if (d < lo) {
        hi = lo;
        lo = d;
        id = dice(h + 17);
        xx = u;
        yy = v;
      } else if (d < hi)
        hi = d;
    }
  return {step * .5f * (sqrtf(hi) - sqrtf(lo)), step * sqrtf(lo), id, xx, yy};
}
struct Surface {
  Color c;
  float height;
};
Surface pavement(float x, float y) {
  constexpr int seed = 750;
  auto N = [&](int n, int k) { return noise(x, y, n, k + seed); };
  float fine = N(751, 1), speck = N(422, 27), grit = N(227, 2), stone = N(125, 13), small = N(65, 92),
        medium = N(30, 77), broad = N(13, 26), large = N(6, 41);
  float local = .55f * small + .4f * medium + .38f * stone + .3f * grit + .19f * speck + .12f * fine;
  float warpX = 9 * N(15, 31) + 4.6 * N(47, 33) + 1.8 * N(122, 35) + .87 * N(274, 37) + .32 * N(690, 32);
  float warpY = 10 * N(15, 34) + 4 * N(49, 36) + 1.85 * N(122, 38) + .91 * N(257, 39) + .33 * N(615, 43);
  auto gravel = vor(x + fine * .23, y + speck * .24, 358, seed + 43);
  float grain = 11 * fine + 7 * speck + 4 * grit + min(1.f, gravel.edge * 2.3f) * 15 * (gravel.id - .45f);
  float fleck = smooth(.12, .58, gravel.edge);
  grain += fleck * (smooth(.885, .997, gravel.id) * 37 - smooth(.14, .025, gravel.id) * 24);
  float top = grain + 3.9f * stone + 3.7f * small + 4 * medium + 6.7f * broad + 5.2f * large;
  float bump = grain * .012f + stone * .06f + local * .095f;
  auto block = vor(x + warpX * 1.29f + 1.4f * speck, y + warpY * 1.29f + 1.3f * grit, 13, seed + 12);
  auto hair = vor(x + .53f * warpX, y + .53f * warpY, 39, seed + 20);
  float stress =
      .63f * N(10, 55) + .43f * N(26, 50) + .3f * small + .23f * stone + .2f * grit + .18f * fine;
  float crack = block.edge + .25f * fine;
  float split = smooth(.05f, 1.f, stress + .57f);
  float width = .87f * (.27f + 1.07f * split + .38f * grit + .21f * speck);
  float open = smooth(width + .52f, width - .4f, crack) * smooth(-.32f, -.02f, stress);
  float cross = smooth(1.15, .04, hair.edge) * smooth(.09, .59, stress - .02f + smooth(8, 2, crack) * .36);
  float ravelling = clamp01(smooth(4.8, 0, crack) * split * .9 + smooth(2, 0, hair.edge) * cross);
  float stain = smooth(.23, .79, .55f * broad + .53f * medium + .4f * small + .15f * speck + .07f * fine);
  float scuff = .4f * large + .37f * medium + .2f * stone + .2f * local;
  Color color = Color{64, 60, 54} + top + stain * (-16.f) + ((block.id - .5f) * 8 + 4.2f * scuff);
  color = color + Color{10, 4, -3} * (scuff + stress * .22f);
  float tar = 0;
  {
    // Old patches from two rounds of repairs. Distort the joints with the surrounding stone.
    float u = x + warpX * .18 + speck * .61, v = y + warpY * .18 + grit * .71;
    for (int z = 0; z < 2; z++) {
      int nx = z ? 8 : 12, ny = z ? 15 : 9;
      float rx = L / (float)nx, ry = L / (float)ny;
      float a = u / rx + (.72f * z + .1f), b = v / ry + (.6f * z + .21f);
      int i = floorf(a), j = floorf(b);
      unsigned k = key((i % nx + nx) % nx, (j % ny + ny) % ny, 751 + z, 2048);
      if (dice(k) < (z ? .21 : .49)) {
        float dx = (a - i - .5f) * rx, dy = (b - j - .5f) * ry;
        float r = .11 * (dice(k + 7) - .5f);
        float f = max(abs(dx + r * dy) - rx * (.11f + .32f * dice(k + 1)),
                      abs(dy - r * dx) - ry * (.12f + .30f * dice(k + 2)));
        f += 1.2f + 1.3f * stone + .45f * fine;
        float q = smooth(.9, -.9, f);
        Color patch =
            Color{36, 34, 32} + dice(k + 3) * 19 + grain * .94f + small * 3 + medium * 3 + stone * 3;
        patch = patch + smooth(.1, .8, local) * 4.6f;
        color = mix(color, patch, q);
        float seam = smooth(2.4, .33, abs(f - 1.2f) + fine * .52f);
        color = color + (-24.f * seam);
        bump += q * .5f - .23f * seam;
        tar = max(tar, q);
      }
    }
    open *= 1 - .64f * tar;
    cross *= 1 - .56f * tar;
    ravelling *= 1 - .75f * tar;
  }
  // Ground-in sand varies continuously, across the repaired and original pavement.
  float gritField = .44f * large + .55f * broad + .66f * N(24, 54) + .39f * small + .19f * stone +
                    .18f * grit + .18f * speck + .17f * fine;

  float dirt =
      .84f * clamp01(.04 + smooth(-.04, .96, gritField) * .53 + .25 * ravelling + .2 * stain * local);
  dirt *= 1 - .26f * tar;
  float holeField =
      .47f * N(17, 111) + .45f * N(32, 148) + .38f * N(68, 149) + .19f * grit + .17f * speck + .16f * fine;
  float crumbling = holeField + ravelling * .47 + .15f * local;
  float hole = smooth(.74, 1.04, crumbling * .98f);
  float deep = smooth(.84, 1.13, crumbling * .98f + .19 * stone);
  float grind = smooth(.50, .98, crumbling * .98f);
  color = mix(color, Color{161, 116, 73} + grain * .71f + stone * 7 + medium * 4, clamp01(dirt));
  color = color + (-6.5f * ravelling - 14.f * grind + grain * .62f * grind);
  float breaks = clamp01(open + .66f * cross);
  color =
      mix(color, Color{21, 18, 13} + grain * .36f + 13.f * smooth(.32f, .94f, gritField), breaks * .93f);
  bump -= .20f * ravelling + .51f * breaks + .09f * cross + .19f * grind;
  Color cut =
      mix(Color{35, 30, 25}, Color{120, 93, 65}, clamp01(.33 + stone * .55 + speck * .25 + small * .38)) +
      grain * 1.45f + grit * 10;
  color = mix(color, cut, hole);
  bump -= .66f * hole + .23f * deep;
  bump += .3f * grind * stone;
  return {color, bump};
}
struct Sample {
  Color c;
  float h, alpha;
};
// d is signed distance to the road. A narrow cut face meets the paving,
// followed by coarse rock, smaller gravel, then a translucent dust fringe.
Sample shoulder(float x, float y, float d) {
  constexpr int seed = 950;
  auto N = [&](int n, int k) { return noise(x, y, n, k + seed); };
  float a = N(22, 1), b = N(51, 2), c = N(99, 3), e = N(256, 4), f = N(545, 5), g = N(755, 6);
  float sides = (3.05 * a + 2.4 * b + 1.82 * c + 1.55 * e + 1.26 * f + .65 * g) * 1.53f;
  float q = d + .53f * sides + 2.2f;

  // Reduced overspill with small, irregular angular bites through the asphalt.
  auto rock = vor(x + .3f * f, y + .36f * g, 181, seed + 57);
  auto chip = vor(x + .14f * e, y + .21f * g, 396, seed + 67);
  auto bit = vor(x + .17f * c, y + .21f * g, 96, 4001);
  float nick = smooth(.3f, .0f, bit.rad * .055f) * smooth(.59f, .81f, bit.id);
  q -= nick * 3.5f;
  float grain = 8 * g + 10 * f + 7 * e + 5 * c;
  float aggregate = clamp01(.55f * rock.id + .43f * chip.id + .09f * g);
  float large = smooth(.08f, .52f, rock.edge) * smooth(3.8f, 2.35f, rock.rad);
  float small = smooth(.01f, .31f, chip.edge) * smooth(1.64f, 1.f, chip.rad);
  float rough = large * .68f + small * .32f;
  float k = clamp01(large * smooth(.21, .67, rock.id) + .48f * small * smooth(.31, .65, chip.id));
  float rubble = clamp01(smooth(.09, .77, bit.edge) * smooth(4.4, 1.6, bit.rad) * smooth(.67, .92, bit.id));
  float fleck = smooth(.69, .88, aggregate);
  float shade = clamp01(.48f + .22f * e + .18f * g + .19f * a + .14f * b);
  // Thin cut face, broken sunlit rim, runoff and stones on the earth.
  float face = smooth(-.36f, 1.28f, q);
  float lip = smooth(1.78, .19, abs(q - 1.65f + .31f * g));
  Color top = Color{39, 37, 34} + grain * .85f + rough * 7;
  top = top + lip * (12 + 37 * shade + 17 * fleck);
  Color cut = Color{34, 31, 27} + grain * .73f + shade * 4 + rough * 6;
  float bound = q + 1.68f + .55f * b + .48f * c;
  float dust = smooth(-11.f, 0, bound + 4 * c + 5 * b + 2 * g) * .36f;
  float depth = .58f * rough + .17f * e + .14f * f;
  float stoneTone = clamp01(.9f * aggregate + .12f * f + .17f * c - .1f);
  Color stone =
      mix(Color{57, 50, 43}, Color{148, 134, 115}, stoneTone) + g * 11 + rock.u * (-31) + rock.v * (-24);
  // A ragged, compacted band of grey crushed stone alongside the paving.
  float mass = smooth(-6.2f, -1.3f, bound + 2.2f * b + 1.4f * e + 2.1f * f + 1.2f * g);
  float stoneAlpha = clamp01(mass + .6f * (k + rubble) * smooth(-12.f, -3.5f, bound + 2 * b + 3 * c));
  Color chips = mix(Color{48, 45, 40} + grain, stone, clamp01(rough + .19f));
  chips = chips + fleck * 19;
  float shadow = smooth(-12.6, -2.f, bound + 2 * b + 1.3 * f);
  Color outer = mix(Color{37, 30, 24}, chips, stoneAlpha);
  float contact = smooth(-2.65f, .8f, bound);
  float alpha = max({shadow * .54f, stoneAlpha, dust, contact});
  Color c0 = mix(outer, cut, contact);
  float h = mix((.12f + .65f * depth + .14f * k) * stoneAlpha, .16f, contact);

  return {mix(c0, top, face), mix(h, 1.f, face), max(alpha, face)};
}

struct Sheet {
  int width, height;
  vector<Sample> samples;
  Sheet(int w, int h) : width(w), height(h), samples(w * h) {}
  Sample &at(int x, int y) { return samples[y * width + x]; }
  void save(const char *name) {
    vector<unsigned char> bytes;
    bytes.reserve(width * height * 4);
    for (int y = 0; y < height; ++y)
      for (int x = 0; x < width; ++x) {
        // Tile the material for the relief filter. Confine edge lighting to
        // the current sprite so an adjacent rotation never casts a shadow.
        auto z = [&](int dx, int dy) {
          if (width == L)
            return at((x + dx + L) % L, (y + dy + L) % L).h;
          int u = x % tile + dx, v = y % tile + dy;
          if (u < 0 || u >= tile || v < 0 || v >= tile)
            return at(x, y).h;
          return at(x + dx, y + dy).h;
        };
        auto p = at(x, y);
        float relief = (z(1, 0) - z(-1, 0)) * .85 + (z(0, 1) - z(0, -1)) * .44;
        float occ = max(0.f, z(-2, -1) - p.h - .28f);
        Color c = p.c + (clamp(relief * 27.f, -25.f, 31.f) - min(15.f, occ * 22.f));
        for (float value : {c.r, c.g, c.b, 255 * p.alpha})
          bytes.push_back(clamp(int(value + .5f), 0, 255));
      }
    png_image image{};
    image.version = PNG_IMAGE_VERSION;
    image.width = width;
    image.height = height;
    image.format = PNG_FORMAT_RGBA;
    if (!png_image_write_to_file(&image, (staging / name).string().c_str(), 0, bytes.data(), 0, nullptr))
      throw runtime_error(image.message);
  }
};

// The overlay occupies the adjacent terrain tile. Row zero touches the
// north edge, northeast corner, or all edges except south. Rotate clockwise.
enum Shape { Side, Inner, Outer, U, O };
Sheet edges(Shape shape) {
  int rows = shape == O ? 1 : 4;
  Sheet sheet(8 * tile, rows * tile);
  for (int row = 0; row < rows; ++row)
    for (int i = 0; i < 8; ++i)
      for (int y = 0; y < tile; ++y)
        for (int x = 0; x < tile; ++x) {
          float n = y + .5f, e = tile - x - .5f, s = tile - n, w = tile - e;
          for (int j = 0; j < row; ++j) {
            float tmp = n;
            n = e;
            e = s;
            s = w;
            w = tmp;
          }
          float dist = n;
          if (shape == Inner)
            dist = min(n, e);
          if (shape == Outer)
            dist = hypot(n, e);
          if (shape == U)
            dist = min({n, e, w});
          if (shape == O)
            dist = min({n, e, w, s});
          Sample edge = shoulder(i * tile + x + .5f, row * tile + y + .5f, -dist);
          // Factorio chooses the next variation independently. Ease into a
          // shared gravel profile where an edge crosses a sprite boundary.
          float margin = min({n, e, s, w});
          if (margin < 8 && dist > margin) {
            Sample join = shoulder(152.5f, 172 + dist, -dist);
            float t = smooth(.5f, 8.f, margin);
            edge = {mix(join.c, edge.c, t), mix(join.h, edge.h, t), mix(join.alpha, edge.alpha, t)};
          }
          sheet.at(i * tile + x, row * tile + y) = edge;
        }
  return sheet;
}

int main() try {
  // A previous interrupted publication needs inspection before another run.
  if (!fs::create_directory(staging)) {
    cerr << staging << " already exists. Check for an unfinished pavement build.\n";
    return 1;
  }

  const char *names[] = {"side.png", "inner.png", "outer.png", "u.png", "o.png"};
  try {
    Sheet road(L, L);
    for (int y = 0; y < L; ++y)
      for (int x = 0; x < L; ++x) {
        Surface p = pavement(x + .5f, y + .5f);
        road.at(x, y) = {p.c, p.height, 1};
      }
    road.save("asphalt.png");
    for (Shape shape : {Side, Inner, Outer, U, O})
      edges(shape).save(names[shape]);
  } catch (const exception &error) {
    cerr << error.what() << '\n';
    fs::remove_all(staging);
    return 1;
  }

  // Publish only after all six writes succeeded. Leave the staging directory
  // in place if a rename fails so the packager rejects a partial set.
  fs::rename(staging / "asphalt.png", "asphalt.png");
  for (const char *name : names)
    fs::rename(staging / name, name);
  fs::remove(staging);
} catch (const fs::filesystem_error &error) {
  cerr << error.what() << '\n';
  return 1;
}
