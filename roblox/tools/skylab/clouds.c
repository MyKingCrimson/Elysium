/* Volumetric clouds for the painted skies and the cloud cards (built and called by clouds.py).
 * Clouds are a density field in kilometres over a gently curved world. Every ray is marched through the
 * layer; light is marched upwards and a little towards the viewer, so tops glow and bases lie in shade
 * from every side and the picture never fights the moving suns. Output per ray: alpha, light 0..1,
 * height inside the cloud 0..1, mean distance in km. */
#include <math.h>
#include <stdlib.h>
#include <string.h>

#define N 96
static float base_tex[N * N * N], fine_tex[N * N * N];
static float flat_tex[256 * 256];
static int ready = 0;

static unsigned hash3(int x, int y, int z, unsigned s) {
	unsigned h = x * 374761393u + y * 668265263u + z * 2147483647u + s * 1274126177u;
	h = (h ^ (h >> 13)) * 1274126177u;
	return h ^ (h >> 16);
}
static float rnd(int x, int y, int z, unsigned s) { return (hash3(x, y, z, s) & 0xffffff) / 16777216.0f; }
static int wrap(int a, int n) { a %= n; return a < 0 ? a + n : a; }
static float sm(float a, float b, float x) { float t = (x - a) / (b - a); t = t < 0 ? 0 : t > 1 ? 1 : t; return t * t * (3 - 2 * t); }
static float clampf(float x, float a, float b) { return x < a ? a : x > b ? b : x; }

/* tiling worley: 1 at a cell centre, 0 far from all */
static float worley(float x, float y, float z, int n, unsigned s) {
	x *= n; y *= n; z *= n;
	int ix = floorf(x), iy = floorf(y), iz = floorf(z);
	float best = 9;
	for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) for (int k = -1; k <= 1; k++) {
		int cx = wrap(ix + i, n), cy = wrap(iy + j, n), cz = wrap(iz + k, n);
		float dx = ix + i + rnd(cx, cy, cz, s) - x, dy = iy + j + rnd(cx, cy, cz, s + 1) - y, dz = iz + k + rnd(cx, cy, cz, s + 2) - z;
		float d = dx * dx + dy * dy + dz * dz;
		if (d < best) best = d;
	}
	return clampf(1 - sqrtf(best), 0, 1);
}
static float value3(float x, float y, float z, int n, unsigned s) {
	x *= n; y *= n; z *= n;
	int ix = floorf(x), iy = floorf(y), iz = floorf(z);
	float fx = x - ix, fy = y - iy, fz = z - iz, r = 0;
	fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy); fz = fz * fz * (3 - 2 * fz);
	for (int i = 0; i < 2; i++) for (int j = 0; j < 2; j++) for (int k = 0; k < 2; k++)
		r += (i ? fx : 1 - fx) * (j ? fy : 1 - fy) * (k ? fz : 1 - fz) * rnd(wrap(ix + i, n), wrap(iy + j, n), wrap(iz + k, n), s);
	return r;
}
static void init(void) {
	if (ready) return;
#pragma omp parallel for schedule(dynamic)
	for (int z = 0; z < N; z++) for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
		float u = (x + .5f) / N, v = (y + .5f) / N, w = (z + .5f) / N;
		float b = worley(u, v, w, 4, 11) * .55f + worley(u, v, w, 9, 23) * .3f + worley(u, v, w, 18, 37) * .15f;
		float p = value3(u, v, w, 5, 51) * .6f + value3(u, v, w, 11, 52) * .4f;
		base_tex[(z * N + y) * N + x] = b * .72f + p * .28f;
		fine_tex[(z * N + y) * N + x] = worley(u, v, w, 6, 61) * .55f + worley(u, v, w, 13, 62) * .3f + worley(u, v, w, 26, 63) * .15f;
	}
	for (int y = 0; y < 256; y++) for (int x = 0; x < 256; x++) {
		float u = (x + .5f) / 256, v = (y + .5f) / 256, t = 0, a = .5f;
		for (int o = 0, n = 7; o < 4; o++, n = n * 2 + 1, a *= .5f) t += a * value3(u, v, .5f, n, 90 + o);
		flat_tex[y * 256 + x] = t / .9375f;
	}
	ready = 1;
}
static float tex3(const float *t, float x, float y, float z) {
	x = x * N; y = y * N; z = z * N;
	int ix = floorf(x), iy = floorf(y), iz = floorf(z);
	float fx = x - ix, fy = y - iy, fz = z - iz;
	int x0 = wrap(ix, N), x1 = x0 + 1 == N ? 0 : x0 + 1, y0 = wrap(iy, N), y1 = y0 + 1 == N ? 0 : y0 + 1, z0 = wrap(iz, N), z1 = z0 + 1 == N ? 0 : z0 + 1;
	const float *a = t + (z0 * N + y0) * N, *b = t + (z0 * N + y1) * N, *c = t + (z1 * N + y0) * N, *d = t + (z1 * N + y1) * N;
	float p = (a[x0] + (a[x1] - a[x0]) * fx) * (1 - fy) + (b[x0] + (b[x1] - b[x0]) * fx) * fy;
	float q = (c[x0] + (c[x1] - c[x0]) * fx) * (1 - fy) + (d[x0] + (d[x1] - d[x0]) * fx) * fy;
	return p + (q - p) * fz;
}
static float tex2(float x, float y) {
	x *= 256; y *= 256;
	int ix = floorf(x), iy = floorf(y);
	float fx = x - ix, fy = y - iy;
	int x0 = ix & 255, x1 = (ix + 1) & 255, y0 = iy & 255, y1 = (iy + 1) & 255;
	return (flat_tex[y0 * 256 + x0] * (1 - fx) + flat_tex[y0 * 256 + x1] * fx) * (1 - fy) + (flat_tex[y1 * 256 + x0] * (1 - fx) + flat_tex[y1 * 256 + x1] * fx) * fy;
}

/* One layer of cloud. Heaps (heaps > 0) replaces the endless field by a few domes (the cards). */
typedef struct {
	float base, top;      /* km: flat underside, height of the tallest tower */
	float cover;          /* 0..1 share of the ground under cloud */
	float size;           /* km between clouds */
	float billow;         /* km across one big billow */
	float detail;         /* how deep the small billows cut, 0..1 */
	float density;        /* extinction per km inside */
	float clear;          /* km round the viewer kept free of cloud */
	float anvil;          /* 0..1: tops spread */
	float reach;          /* km the layer runs */
	float seed;
	float heaps;
	float heap[8][4];     /* x, z, radius, height share */
} Layer;

#define CURVE 2600.0f /* radius of the world in km: far cloud sinks to the horizon */

static float column(const Layer *l, float x, float z) { /* 0..1: how strongly a cloud stands here */
	if (l->heaps > 0) {
		float c = 0;
		for (int i = 0; i < (int)l->heaps; i++) {
			float dx = (x - l->heap[i][0]) / l->heap[i][2], dz = (z - l->heap[i][1]) / l->heap[i][2];
			float d = 1 - dx * dx - dz * dz;
			if (d > 0) { d = sqrtf(d) * l->heap[i][3]; c = c + d - c * d * (c > d ? d / c : c / d) * .5f - (c < d ? c : d) * .5f; }
		}
		return c > 1 ? 1 : c;
	}
	/* two turned copies: one alone shows the noise's square grid as straight cloud walls */
	float u = x / (l->size * 7), v = z / (l->size * 7);
	float n = tex2(u * .83f - v * .56f + l->seed * .37f, u * .56f + v * .83f + l->seed * .71f) * .58f
		+ tex2(u * .94f + v * .82f - l->seed * .23f, v * .94f - u * .82f + l->seed * .19f) * .42f;
	n = .5f + (n - .5f) * 1.35f;
	float big = tex2(x / (l->size * 31) + l->seed * .13f, z / (l->size * 31) - l->seed * .29f); /* whole regions with more or less cloud */
	n += (big - .5f) * .55f;
	float c = sm(.72f - l->cover * .52f, .92f - l->cover * .40f, n);
	if (l->clear > 0) c *= sm(l->clear * .7f, l->clear * 1.5f, sqrtf(x * x + z * z));
	return c;
}
static float density(const Layer *l, float x, float y, float z, float col, int fine, float *hh) {
	float tall = l->base + (l->top - l->base) * (l->heaps > 0 ? .12f + .88f * col : .12f + .88f * col * col);
	float s = 1 / (l->billow * 4);
	float wave = tex3(fine_tex, x * s * .8f, l->seed, z * s * .8f);
	float curl = l->heaps > 0 ? (1 - col) * (1 - col) * .55f : 0; /* a lone heap rounds up underneath towards its ends */
	float h = (y - l->base - curl - (wave - .45f) * l->billow * .35f) / (tall - l->base); /* the underside rolls */
	*hh = (y - l->base) / (l->top - l->base);
	if (h <= 0 || h >= 1.25f) return 0;
	float body = col * sm(0, .16f, h);
	float shape = 1 - h * h; /* a dome over the column */
	if (l->anvil > 0) shape += l->anvil * .5f * sm(.62f, .9f, h) * (1 - sm(1.02f, 1.2f, h));
	float b = tex3(base_tex, x * s + l->seed, y * s, z * s);
	float d = body * 1.15f + shape * .55f * sm(0, .35f, col) - 1.02f + (b - .36f) * 1.8f * (.6f + .4f * h);
	if (d <= 0) return 0;
	if (fine) {
		float f = s * 3.1f;
		float e = tex3(fine_tex, x * f, y * f + l->seed, z * f);
		d -= (1 - e) * l->detail * (1 - sm(.0f, .75f, d));
		if (d <= 0) return 0;
	}
	return sm(0, .3f, d) * l->density;
}

void render(const float *from, const float *dirs, int n, const Layer *l, int curved, float quality, float *out) {
	init();
#pragma omp parallel for schedule(dynamic, 512)
	for (int i = 0; i < n; i++) {
		float ox = from[0], oy = from[1], oz = from[2];
		if (!curved) { ox = from[i * 3]; oy = from[i * 3 + 1]; oz = from[i * 3 + 2]; }
		const float *d = dirs + (curved ? i * 3 : 0);
		float *o = out + i * 4;
		float T = 1, L = 0, H = 0, D = 0, W = 0;
		float t = 0, flat2 = d[0] * d[0] + d[2] * d[2], end = l->reach;
		if (curved) {
			if (d[1] < -.02f) { memset(o, 0, 16); continue; }
			/* enter the layer where the curved height meets its base */
			float a = flat2 / (2 * CURVE), b = d[1], c = oy - l->base;
			t = 2 * -c / (b + sqrtf(fmaxf(0, b * b - 4 * a * c)));
			float c2 = oy - (l->top * 1.25f + l->billow * .2f);
			float t2 = 2 * -c2 / (b + sqrtf(fmaxf(0, b * b - 4 * a * c2)));
			if (t2 < end) end = t2;
		}
		float jit = (hash3(i, i >> 9, 7, 3) & 255) / 255.0f;
		float small = fminf(l->billow * .085f, .13f) / quality;
		t += jit * small;
		int empty = 1;
		while (t < end && T > .012f) {
			float st = small + t * (curved ? .0045f : 0) / quality;
			float x = ox + d[0] * t, z = oz + d[2] * t;
			float y = oy + d[1] * t + (curved ? (x * x + z * z) / (2 * CURVE) : 0);
			float col = column(l, x, z), h;
			if (col <= .001f) { t += st * 4; empty = 1; continue; }
			float r = density(l, x, y, z, col, 1, &h);
			if (r <= 0) { t += st * 1.6f; empty = 1; continue; }
			if (empty) { t -= st * .8f; empty = 0; if (t < 0) t = 0; continue; }
			/* light from above, a little from the viewer's side */
			float inv = 1 / sqrtf(x * x + z * z + 1e-6f), lx = -x * inv * .5f, lz = -z * inv * .5f, ly = .866f;
			if (!curved) { lx = -.35f; lz = -.45f; ly = .82f; }
			float od = 0, ls = l->billow * .11f, lt = ls * .5f;
			for (int k = 0; k < 6; k++) {
				float px = x + lx * lt, py = y + ly * lt, pz = z + lz * lt, hh;
				od += density(l, px, py, pz, column(l, px, pz), k < 3, &hh) * ls;
				lt += ls * 1.45f; ls *= 1.6f;
			}
			float lit = .58f * expf(-od * .42f) + .42f * expf(-od * .07f); /* light also seeps deep */
			lit *= 1 - .35f * expf(-r / l->density * 5); /* crisper hollows */
			float a = 1 - expf(-r * st);
			L += T * a * lit; H += T * a * h; D += T * a * t; W += T * a;
			T *= 1 - a;
			t += st;
		}
		float k = W > 1e-5f ? 1 / W : 0;
		o[0] = clampf((1 - T) / .985f, 0, 1); o[1] = L * k; o[2] = H * k; o[3] = D * k;
	}
}

/* A closed ceiling seen from below: rolls and hanging lumps on a plane 1 km up. Out per ray: light 0..1
 * (thin places glow, lumps are dark, their flanks towards the horizon catch light), distance in km. */
static float lumps(float x, float z, float seed, float size, float roll, float blur) {
	float s = 1 / (size * 4);
	float wx = x + (tex2(x * s * .5f + seed, z * s * .5f) - .5f) * size * .8f, wz = z + (tex2(z * s * .5f, x * s * .5f + seed) - .5f) * size * .8f;
	float u = wx * s, v = wz * s * roll; /* roll < 1 stretches the lumps into long waves */
	float a = tex3(base_tex, u, seed, v), b = tex3(fine_tex, u * 2.3f, seed + .3f, v * 2.3f), c = tex3(fine_tex, u * 6.1f, seed + .6f, v * 6.1f);
	float m = tex2(x * s * .33f + seed * 1.7f, z * s * .33f);
	return a * .55f + m * .6f + (b - .45f) * .30f * sm(1.6f, .3f, blur) + (c - .45f) * .12f * sm(.6f, .1f, blur) - .25f;
}
void ceiling_(const float *dirs, int n, float seed, float size, float roll, float *out) {
	init();
#pragma omp parallel for schedule(static)
	for (int i = 0; i < n; i++) {
		const float *d = dirs + i * 3;
		float f = d[0] * d[0] + d[2] * d[2], y = d[1] > -.01f ? d[1] : -.01f;
		float t = 2 / (y + sqrtf(y * y + 2 * f / 900)); /* the plane bends down to the horizon */
		float x = d[0] * t, z = d[2] * t, e = .05f + t * .012f, blur = t * .05f / size;
		float h = lumps(x, z, seed, size, roll, blur);
		float inv = 1 / sqrtf(f + 1e-6f), ax = d[0] * inv * e, az = d[2] * inv * e;
		float g = (lumps(x + ax, z + az, seed, size, roll, blur) - h) / e * size; /* flank that looks to the horizon behind it */
		float over = lumps(x + .7f * e, z - .7f * e, seed, size, roll, blur) - h; /* overhead, one steady side light */
		out[i * 2] = clampf(.95f - h * 1.05f - g * .22f + over / e * size * .10f, 0, 1);
		out[i * 2 + 1] = t;
	}
}
