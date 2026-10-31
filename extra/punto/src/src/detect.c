/* Wrong-layout detection: mmapped keycode dictionaries + key trigram costs. */
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>
#include "punto.h"

struct dict dicts[NLAYOUT];

int dict_load(struct dict *d, const char *path)
{
	int fd = open(path, O_RDONLY | O_CLOEXEC);
	if (fd < 0)
		return -1;
	struct stat st;
	if (fstat(fd, &st) < 0 || st.st_size < 20) { close(fd); return -1; }
	const uint8_t *m = mmap(NULL, st.st_size, PROT_READ, MAP_SHARED, fd, 0);
	close(fd);
	if (m == MAP_FAILED)
		return -1;
	uint32_t hdr[5];
	memcpy(hdr, m, sizeof hdr);
	size_t need = 20 + (size_t)hdr[2] * 4 + TRI_DIM * TRI_DIM * TRI_DIM + hdr[4];
	if (memcmp(m, "PNTD", 4) || hdr[1] != 1 || hdr[3] != TRI_DIM || need > (size_t)st.st_size) {
		munmap((void *)m, st.st_size);
		errno = EINVAL;
		return -1;
	}
	d->map = m;
	d->size = st.st_size;
	d->n = hdr[2];
	d->off = (const uint32_t *)(m + 20);
	d->tri = m + 20 + (size_t)d->n * 4;
	d->blob = d->tri + TRI_DIM * TRI_DIM * TRI_DIM;
	return 0;
}

/* Compare key string k[0..n) with NUL-terminated dictionary entry e. */
static int kcmp(const uint8_t *k, int n, const uint8_t *e, int prefix)
{
	for (int i = 0; i < n; i++) {
		if (!e[i]) return 1;
		if (k[i] != e[i]) return k[i] < e[i] ? -1 : 1;
	}
	return (prefix || !e[n]) ? 0 : -1;
}

/* First entry >= k (lower bound). */
static uint32_t lower(const struct dict *d, const uint8_t *k, int n)
{
	uint32_t lo = 0, hi = d->n;
	while (lo < hi) {
		uint32_t mid = lo + (hi - lo) / 2;
		if (kcmp(k, n, d->blob + d->off[mid], 0) > 0) lo = mid + 1;
		else hi = mid;
	}
	return lo;
}

int dict_lookup(const struct dict *d, const uint8_t *k, int n)
{
	if (!d->map || n <= 0) return 0;
	uint32_t i = lower(d, k, n);
	if (i < d->n && kcmp(k, n, d->blob + d->off[i], 0) == 0)
		return d->blob[d->off[i] - 1] + 1;
	return 0;
}

int dict_has_prefix(const struct dict *d, const uint8_t *k, int n)
{
	if (!d->map || n <= 0) return 0;
	uint32_t i = lower(d, k, n);
	return i < d->n && kcmp(k, n, d->blob + d->off[i], 1) == 0;
}

/* Mean trigram cost in 1/8 bit; final=0 skips the end-of-word trigram. */
static int tri_cost_ex(const struct dict *d, const uint8_t *k, int n, int final)
{
	if (!d->map || n <= 0) return 255;
	int a = 0, b = 0, sum = 0, cnt = 0;
	for (int i = 0; i <= n; i++) {
		int c;
		if (i == n) { if (!final) break; c = 0; }
		else c = key_index(k[i]);
		sum += d->tri[(a * TRI_DIM + b) * TRI_DIM + c];
		cnt++;
		a = b;
		b = c;
	}
	return sum / cnt;
}

int tri_cost(const struct dict *d, const uint8_t *k, int n) { return tri_cost_ex(d, k, n, 1); }

int det_load(const char *dir)
{
	char p[512];
	static const char *const name[NLAYOUT] = { "en.dict", "ru.dict" };
	for (int l = 0; l < NLAYOUT; l++) {
		snprintf(p, sizeof p, "%s/%s", dir, name[l]);
		if (dict_load(&dicts[l], p) < 0) {
			fprintf(stderr, "punto: cannot load %s: %s\n", p, strerror(errno));
			return -1;
		}
	}
	return 0;
}

/* Keycodes of the word as read in layout lay: trailing non-letters dropped. */
static int reading(const struct key *w, int n, int lay, uint8_t *out)
{
	for (int i = 0; i < n; i++) out[i] = w[i].code;
	while (n > 0 && !is_letter(lay, out[n - 1])) n--;
	return n;
}

int word_known(const struct key *w, int n, int lay)
{
	uint8_t r[MAXWORD];
	int len = reading(w, n, lay, r);
	return dict_lookup(&dicts[lay], r, len);
}

/* ---- exceptions: words never converted, stored as us-layout text ---- */
#define MAXEXC 2048
static uint8_t exc[MAXEXC][MAXWORD + 1];
static int nexc;
static char exc_path[512];

int exc_load(const char *path)
{
	snprintf(exc_path, sizeof exc_path, "%s", path);
	FILE *f = fopen(path, "re");
	if (!f) return 0;
	char line[256];
	while (nexc < MAXEXC && fgets(line, sizeof line, f)) {
		int n = 0;
		for (char *s = line; *s && *s != '\n' && n < MAXWORD; s++) {
			int code, sh;
			if (!layout_find(L_EN, (uint8_t)*s, &code, &sh) || !is_word_key(code)) { n = 0; break; }
			exc[nexc][n++] = code;
		}
		if (n) exc[nexc++][n] = 0;
	}
	fclose(f);
	return nexc;
}

int exc_match(const struct key *w, int n, int prefix_ok)
{
	for (int i = 0; i < nexc; i++) {
		int j = 0;
		while (j < n && exc[i][j] == w[j].code) j++;
		if (j == n && (prefix_ok || !exc[i][n])) return 1;
	}
	return 0;
}

/* ---- decisions ---- */
static int prepare(const struct key *w, int n, int cur, struct why *y, uint8_t *rc, uint8_t *ro)
{
	memset(y, 0, sizeof *y);
	y->len_cur = reading(w, n, cur, rc);
	y->len_oth = reading(w, n, OTHER(cur), ro);
	for (int i = 0; i < n; i++)
		if (!is_word_key(w[i].code)) { y->reason = "non-letter key"; return -1; }
	if (exc_match(w, n, 0)) { y->reason = "exception"; return -1; }
	return 0;
}

int decide_word(const struct key *w, int n, int cur, struct why *y)
{
	uint8_t rc[MAXWORD], ro[MAXWORD];
	const struct dict *dc = &dicts[cur], *dn = &dicts[OTHER(cur)];
	if (prepare(w, n, cur, y, rc, ro) < 0) return V_KEEP;
	/* One-letter Russian words typed in en: z→я b→и d→в r→к c→с j→о e→у f→а. */
	if (cur == L_EN && n == 1) {
		const char *c = layout_char(L_EN, w[0].code, 0);
		if (c && c[0] && !c[1] && strchr("zbdrcjef", c[0])) { y->reason = "one-letter word"; return V_SWITCH; }
	}
	if (y->len_cur < 2 && y->len_oth < 2) { y->reason = "too short"; return V_KEEP; }

	y->in_cur = dict_lookup(dc, rc, y->len_cur);
	y->in_oth = dict_lookup(dn, ro, y->len_oth);
	y->cost_cur = tri_cost(dc, rc, y->len_cur);
	y->cost_oth = tri_cost(dn, ro, y->len_oth);

	/* Both readings are words: switch only from a rare word to a far more
	 * common one ("ns" → "ты", "lf" → "да", "рш" → "hi"). */
	if (y->in_cur && y->in_oth && y->in_oth - 1 < 25 && y->in_oth * 8 <= y->in_cur) {
		y->reason = "much more common in other layout";
		return V_SWITCH;
	}
	/* "to`" reads as "to" here but is ещё in the other layout (ё sits on `). */
	if (y->in_cur && y->in_oth && y->len_cur < n && y->len_oth == n) {
		y->reason = "keys beyond the word are letters in other layout";
		return V_SWITCH;
	}
	if (y->in_cur) { y->reason = "word in current layout"; return V_KEEP; }
	if (y->in_oth) {
		if (y->len_oth >= 3 || y->in_oth - 1 < cfg.short_tier) {
			y->reason = "word in other layout";
			return V_SWITCH;
		}
		y->reason = "rare short word";
		return V_KEEP;
	}
	if (y->len_oth >= 4 && y->cost_cur - y->cost_oth >= cfg.margin) {
		y->reason = "trigram margin";
		return V_SWITCH;
	}
	y->reason = "unknown";
	return V_KEEP;
}

int decide_early(const struct key *w, int n, int cur, struct why *y)
{
	uint8_t rc[MAXWORD], ro[MAXWORD];
	const struct dict *dc = &dicts[cur], *dn = &dicts[OTHER(cur)];
	if (n < cfg.early_min) { memset(y, 0, sizeof *y); y->reason = "short"; return V_KEEP; }
	if (prepare(w, n, cur, y, rc, ro) < 0) return V_KEEP;
	if (exc_match(w, n, 1)) { y->reason = "exception prefix"; return V_KEEP; }
	if (y->len_oth < cfg.early_min) { y->reason = "short"; return V_KEEP; }
	if (dict_has_prefix(dc, rc, y->len_cur)) { y->reason = "prefix in current layout"; return V_KEEP; }
	if (!dict_has_prefix(dn, ro, y->len_oth)) { y->reason = "no prefix in other layout"; return V_KEEP; }
	y->cost_cur = tri_cost_ex(dc, rc, y->len_cur, 0);
	y->cost_oth = tri_cost_ex(dn, ro, y->len_oth, 0);
	if (y->cost_cur - y->cost_oth >= cfg.early_margin) { y->reason = "early prefix"; return V_SWITCH; }
	y->reason = "early margin too small";
	return V_KEEP;
}

/* A lone letter before a switched word: "z nt,z" → "я тебя". */
int decide_single(const struct key *k, int cur)
{
	uint8_t c = k->code;
	if (!is_word_key(c) || exc_match(k, 1, 0)) return V_KEEP;
	int in_oth = dict_lookup(&dicts[OTHER(cur)], &c, 1);
	int in_cur = is_letter(cur, c) ? dict_lookup(&dicts[cur], &c, 1) : 0;
	return in_oth && in_oth - 1 < 5 && (!in_cur || in_cur - 1 >= 4) ? V_SWITCH : V_KEEP;
}
