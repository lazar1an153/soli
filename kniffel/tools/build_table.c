// Works out how many points a perfect player still expects from every possible
// scoresheet, and writes assets/future.bin.gz for the computer opponent.
//   gcc -O3 -march=native -fopenmp build_table.c -o /tmp/build_table && /tmp/build_table | gzip -9n > ../assets/future.bin.gz
// Scoring matches scripts/rules.gd with its standard rules.
// Entry [flag][upper][filled] is points * 20, 16 bit little endian. flag: "5 Gleiche" holds its 50
// points, so more of them earn extra. upper: points in the upper part, up to 63. filled: one bit a box.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define CATS 15
#define FULL (1 << CATS)
enum { PAIR = 6, PAIRS, THREE, FOUR, HOUSE, SMALL, LARGE, FIVE, CHANCE };

static int keeps[462][6], size_[462], nk, index_[46656];       // every set of 0 to 5 dice
static int add[462][6];                                        // one more die
static int sub[252][32], nsub[252], roll_[252], nr;
static int pts[252][CATS], wild[252][CATS], five[252];
static float *V;

static int code(const int *c) { int k = 0; for (int i = 0; i < 6; i++) k = k * 6 + c[i]; return k; }

static int score(int cat, const int *c) {
	int sum = 0, best = 0, pairs = 0, pair = 0, two = 0, run = 0, longest = 0, has3 = 0, has2 = 0;
	for (int i = 0; i < 6; i++) {
		sum += c[i] * (i + 1);
		if (c[i] > best) best = c[i];
		if (c[i] >= 2) { pairs++; pair = 2 * (i + 1); two += 2 * (i + 1); }
		has3 |= c[i] == 3; has2 |= c[i] == 2;
		run = c[i] ? run + 1 : 0;
		if (run > longest) longest = run;
	}
	if (cat < 6) return c[cat] * (cat + 1);
	switch (cat) {
		case PAIR: return pair;
		case PAIRS: return pairs == 2 ? two : 0;
		case THREE: return best >= 3 ? sum : 0;
		case FOUR: return best >= 4 ? sum : 0;
		case HOUSE: return has3 && has2 ? 25 : 0;
		case SMALL: return longest >= 4 ? 30 : 0;
		case LARGE: return longest >= 5 ? 40 : 0;
		case FIVE: return best == 5 ? 50 : 0;
	}
	return sum;
}

static void gen(int *c, int face, int left) {
	if (face == 6) {
		memcpy(keeps[nk], c, sizeof keeps[0]);
		size_[nk] = 5 - left; index_[code(c)] = nk++;
		return;
	}
	for (int n = 0; n <= left; n++) { c[face] = n; gen(c, face + 1, left - n); }
	c[face] = 0;
}

static float *at(int flag, int up, int filled) { return &V[((size_t)flag * 64 + up) * FULL + filled]; }

static float solve(int flag, int up, int filled) {
	static const int most[CATS] = {5, 10, 15, 20, 25, 30, 12, 22, 30, 30, 25, 30, 40, 50, 30};
	float w[252], e[462];
	for (int r = 0; r < 252; r++) {
		float best = -1;
		int joker = flag && five[r];
		for (int c = 0; c < CATS; c++) {
			if (filled >> c & 1) continue;
			int p = joker ? most[c] : pts[r][c], nu = up, nf = flag;
			float v = p + (joker ? 50 : 0);
			if (c < 6) { nu = up + p; if (nu >= 63) { nu = 63; if (up < 63) v += 35; } }
			if (c == FIVE && p) nf = 1;
			v += *at(nf, nu, filled | 1 << c);
			if (v > best) best = v;
		}
		w[r] = best;
	}
	for (int pass = 0; ; pass++) {
		for (int r = 0; r < 252; r++) e[roll_[r]] = w[r];
		for (int n = 4; n >= 0; n--)
			for (int k = 0; k < 462; k++) if (size_[k] == n) {
				float s = 0;
				for (int f = 0; f < 6; f++) s += e[add[k][f]];
				e[k] = s / 6;
			}
		if (pass == 2) return e[index_[0]];
		for (int r = 0; r < 252; r++) {
			float best = -1;
			for (int i = 0; i < nsub[r]; i++) if (e[sub[r][i]] > best) best = e[sub[r][i]];
			w[r] = best;
		}
	}
}

int main(void) {
	int c[6] = {0};
	V = calloc((size_t)2 * 64 * FULL, sizeof *V);
	gen(c, 0, 5);
	for (int k = 0; k < nk; k++) {
		if (size_[k] < 5) for (int f = 0; f < 6; f++) {
			memcpy(c, keeps[k], sizeof c); c[f]++; add[k][f] = index_[code(c)];
		} else {
			for (int i = 0; i < nk; i++) {
				int ok = 1;
				for (int f = 0; f < 6; f++) ok &= keeps[i][f] <= keeps[k][f];
				if (ok) sub[nr][nsub[nr]++] = i;
			}
			for (int i = 0; i < CATS; i++) pts[nr][i] = score(i, keeps[k]);
			five[nr] = pts[nr][FIVE] > 0;
			roll_[nr++] = k;
		}
	}
	for (int n = CATS - 1; n >= 0; n--) {
		#pragma omp parallel for schedule(dynamic, 64)
		for (int f = 0; f < FULL; f++) {
			if (__builtin_popcount(f) != n) continue;
			int max = 0;
			for (int i = 0; i < 6; i++) if (f >> i & 1) max += 5 * (i + 1);
			for (int flag = 0; flag <= (f >> FIVE & 1); flag++)
				for (int up = 0; up <= 63 && up <= max; up++) *at(flag, up, f) = solve(flag, up, f);
		}
	}
	fprintf(stderr, "A perfect game averages %.2f points\n", *at(0, 0, 0));
	for (size_t i = 0; i < (size_t)2 * 64 * FULL; i++) {
		uint16_t v = (uint16_t)(V[i] * 20 + .5f);
		fwrite(&v, 2, 1, stdout);
	}
}
