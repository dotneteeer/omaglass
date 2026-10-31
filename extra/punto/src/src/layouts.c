/* Keyboard tables for us / ru (ЙЦУКЕН) and text transforms. */
#include <string.h>
#include <strings.h>
#include <linux/input-event-codes.h>
#include "punto.h"

struct kc { const char *lo, *up; };

static const struct kc tab[NLAYOUT][NKEYS] = {
[L_EN] = {
	[KEY_1] = {"1", "!"}, [KEY_2] = {"2", "@"}, [KEY_3] = {"3", "#"},
	[KEY_4] = {"4", "$"}, [KEY_5] = {"5", "%"}, [KEY_6] = {"6", "^"},
	[KEY_7] = {"7", "&"}, [KEY_8] = {"8", "*"}, [KEY_9] = {"9", "("},
	[KEY_0] = {"0", ")"}, [KEY_MINUS] = {"-", "_"}, [KEY_EQUAL] = {"=", "+"},
	[KEY_Q] = {"q", "Q"}, [KEY_W] = {"w", "W"}, [KEY_E] = {"e", "E"},
	[KEY_R] = {"r", "R"}, [KEY_T] = {"t", "T"}, [KEY_Y] = {"y", "Y"},
	[KEY_U] = {"u", "U"}, [KEY_I] = {"i", "I"}, [KEY_O] = {"o", "O"},
	[KEY_P] = {"p", "P"}, [KEY_LEFTBRACE] = {"[", "{"}, [KEY_RIGHTBRACE] = {"]", "}"},
	[KEY_A] = {"a", "A"}, [KEY_S] = {"s", "S"}, [KEY_D] = {"d", "D"},
	[KEY_F] = {"f", "F"}, [KEY_G] = {"g", "G"}, [KEY_H] = {"h", "H"},
	[KEY_J] = {"j", "J"}, [KEY_K] = {"k", "K"}, [KEY_L] = {"l", "L"},
	[KEY_SEMICOLON] = {";", ":"}, [KEY_APOSTROPHE] = {"'", "\""}, [KEY_GRAVE] = {"`", "~"},
	[KEY_BACKSLASH] = {"\\", "|"},
	[KEY_Z] = {"z", "Z"}, [KEY_X] = {"x", "X"}, [KEY_C] = {"c", "C"},
	[KEY_V] = {"v", "V"}, [KEY_B] = {"b", "B"}, [KEY_N] = {"n", "N"},
	[KEY_M] = {"m", "M"}, [KEY_COMMA] = {",", "<"}, [KEY_DOT] = {".", ">"},
	[KEY_SLASH] = {"/", "?"}, [KEY_SPACE] = {" ", " "},
},
[L_RU] = {
	[KEY_1] = {"1", "!"}, [KEY_2] = {"2", "\""}, [KEY_3] = {"3", "№"},
	[KEY_4] = {"4", ";"}, [KEY_5] = {"5", "%"}, [KEY_6] = {"6", ":"},
	[KEY_7] = {"7", "?"}, [KEY_8] = {"8", "*"}, [KEY_9] = {"9", "("},
	[KEY_0] = {"0", ")"}, [KEY_MINUS] = {"-", "_"}, [KEY_EQUAL] = {"=", "+"},
	[KEY_Q] = {"й", "Й"}, [KEY_W] = {"ц", "Ц"}, [KEY_E] = {"у", "У"},
	[KEY_R] = {"к", "К"}, [KEY_T] = {"е", "Е"}, [KEY_Y] = {"н", "Н"},
	[KEY_U] = {"г", "Г"}, [KEY_I] = {"ш", "Ш"}, [KEY_O] = {"щ", "Щ"},
	[KEY_P] = {"з", "З"}, [KEY_LEFTBRACE] = {"х", "Х"}, [KEY_RIGHTBRACE] = {"ъ", "Ъ"},
	[KEY_A] = {"ф", "Ф"}, [KEY_S] = {"ы", "Ы"}, [KEY_D] = {"в", "В"},
	[KEY_F] = {"а", "А"}, [KEY_G] = {"п", "П"}, [KEY_H] = {"р", "Р"},
	[KEY_J] = {"о", "О"}, [KEY_K] = {"л", "Л"}, [KEY_L] = {"д", "Д"},
	[KEY_SEMICOLON] = {"ж", "Ж"}, [KEY_APOSTROPHE] = {"э", "Э"}, [KEY_GRAVE] = {"ё", "Ё"},
	[KEY_BACKSLASH] = {"\\", "/"},
	[KEY_Z] = {"я", "Я"}, [KEY_X] = {"ч", "Ч"}, [KEY_C] = {"с", "С"},
	[KEY_V] = {"м", "М"}, [KEY_B] = {"и", "И"}, [KEY_N] = {"т", "Т"},
	[KEY_M] = {"ь", "Ь"}, [KEY_COMMA] = {"б", "Б"}, [KEY_DOT] = {"ю", "Ю"},
	[KEY_SLASH] = {".", ","}, [KEY_SPACE] = {" ", " "},
},
};

const char *layout_char(int lay, int code, int shift)
{
	if (code <= 0 || code >= NKEYS || !tab[lay][code].lo)
		return NULL;
	return shift ? tab[lay][code].up : tab[lay][code].lo;
}

int key_index(int code)
{
	if (code >= KEY_Q && code <= KEY_RIGHTBRACE) return code - KEY_Q + 1;        /* 1..12 */
	if (code >= KEY_A && code <= KEY_GRAVE)      return code - KEY_A + 13;       /* 13..24 */
	if (code >= KEY_Z && code <= KEY_DOT)        return code - KEY_Z + 25;       /* 25..33 */
	return 0;
}

int is_word_key(int code) { return key_index(code) != 0; }

int is_letter(int lay, int code)
{
	if (!is_word_key(code))
		return 0;
	if (lay == L_RU)
		return 1;
	const char *c = tab[L_EN][code].lo;
	return c[0] >= 'a' && c[0] <= 'z';
}

size_t utf8_decode(const char *s, uint32_t *cp)
{
	const unsigned char *u = (const unsigned char *)s;
	if (u[0] < 0x80) { *cp = u[0]; return u[0] ? 1 : 0; }
	if ((u[0] & 0xe0) == 0xc0 && (u[1] & 0xc0) == 0x80) {
		*cp = ((u[0] & 0x1f) << 6) | (u[1] & 0x3f);
		return 2;
	}
	if ((u[0] & 0xf0) == 0xe0 && (u[1] & 0xc0) == 0x80 && (u[2] & 0xc0) == 0x80) {
		*cp = ((u[0] & 0x0f) << 12) | ((u[1] & 0x3f) << 6) | (u[2] & 0x3f);
		return 3;
	}
	if ((u[0] & 0xf8) == 0xf0 && (u[1] & 0xc0) == 0x80 && (u[2] & 0xc0) == 0x80 &&
	    (u[3] & 0xc0) == 0x80) {
		*cp = ((u[0] & 0x07) << 18) | ((u[1] & 0x3f) << 12) | ((u[2] & 0x3f) << 6) |
		      (u[3] & 0x3f);
		return 4;
	}
	*cp = 0xfffd;
	return 1;
}

int utf8_encode(uint32_t cp, char *o)
{
	if (cp < 0x80) { o[0] = cp; return 1; }
	if (cp < 0x800) { o[0] = 0xc0 | (cp >> 6); o[1] = 0x80 | (cp & 0x3f); return 2; }
	if (cp < 0x10000) {
		o[0] = 0xe0 | (cp >> 12); o[1] = 0x80 | ((cp >> 6) & 0x3f);
		o[2] = 0x80 | (cp & 0x3f);
		return 3;
	}
	o[0] = 0xf0 | (cp >> 18); o[1] = 0x80 | ((cp >> 12) & 0x3f);
	o[2] = 0x80 | ((cp >> 6) & 0x3f); o[3] = 0x80 | (cp & 0x3f);
	return 4;
}

int layout_find(int lay, uint32_t cp, int *code, int *shift)
{
	for (int sh = 0; sh < 2; sh++)
		for (int c = 1; c < NKEYS; c++) {
			const char *s = layout_char(lay, c, sh);
			uint32_t v;
			if (s && utf8_decode(s, &v) == strlen(s) && v == cp) {
				*code = c;
				*shift = sh;
				return 1;
			}
		}
	return 0;
}

int cp_is_cyr(uint32_t c) { return (c >= 0x410 && c <= 0x44f) || c == 0x401 || c == 0x451; }
int cp_is_lat(uint32_t c) { return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z'); }
static int cp_is_upper(uint32_t c) { return (c >= 'A' && c <= 'Z') || (c >= 0x410 && c <= 0x42f) || c == 0x401; }

static uint32_t cp_lower(uint32_t c)
{
	if (c >= 'A' && c <= 'Z') return c + 32;
	if (c >= 0x410 && c <= 0x42f) return c + 0x20;
	if (c == 0x401) return 0x451;
	return c;
}

static uint32_t cp_upper(uint32_t c)
{
	if (c >= 'a' && c <= 'z') return c - 32;
	if (c >= 0x430 && c <= 0x44f) return c - 0x20;
	if (c == 0x451) return 0x401;
	return c;
}

uint32_t cp_swapcase(uint32_t c) { return cp_is_upper(c) ? cp_lower(c) : cp_upper(c); }

/* Small bounded string builder. */
struct sb { char *p; size_t len, cap; int err; };
static void sb_cp(struct sb *b, uint32_t cp)
{
	char t[4];
	int n = utf8_encode(cp, t);
	if (b->len + n + 1 > b->cap) { b->err = 1; return; }
	memcpy(b->p + b->len, t, n);
	b->len += n;
	b->p[b->len] = 0;
}
static void sb_str(struct sb *b, const char *s)
{
	uint32_t cp;
	size_t k;
	while (*s && (k = utf8_decode(s, &cp))) { sb_cp(b, cp); s += k; }
}

int text_convert(const char *in, char *out, size_t outsz, int *target)
{
	int lat = 0, cyr = 0;
	uint32_t cp;
	size_t k;
	for (const char *s = in; *s && (k = utf8_decode(s, &cp)); s += k) {
		lat += cp_is_lat(cp);
		cyr += cp_is_cyr(cp);
	}
	if (!lat && !cyr)
		return -1;
	int src = lat >= cyr ? L_EN : L_RU, dst = OTHER(src);
	struct sb b = { out, 0, outsz, 0 };
	out[0] = 0;
	for (const char *s = in; *s && (k = utf8_decode(s, &cp)); s += k) {
		int code, sh;
		const char *t;
		if (cp != ' ' && cp != '\n' && cp != '\t' && layout_find(src, cp, &code, &sh) &&
		    (t = layout_char(dst, code, sh)))
			sb_str(&b, t);
		else
			sb_cp(&b, cp);
	}
	*target = dst;
	return b.err ? -1 : 0;
}

int text_swapcase(const char *in, char *out, size_t outsz)
{
	struct sb b = { out, 0, outsz, 0 };
	uint32_t cp;
	size_t k;
	out[0] = 0;
	for (const char *s = in; *s && (k = utf8_decode(s, &cp)); s += k)
		sb_cp(&b, cp_swapcase(cp));
	return b.err ? -1 : 0;
}

/* а..я → latin, index cp - 0x430 */
static const char *const ru2lat[32] = {
	"a", "b", "v", "g", "d", "e", "zh", "z", "i", "j", "k", "l", "m", "n", "o", "p",
	"r", "s", "t", "u", "f", "kh", "ts", "ch", "sh", "shch", "", "y", "'", "e", "yu", "ya",
};

static const struct { const char *lat; uint32_t cyr; } lat2ru[] = {
	{"shch", 0x449}, {"sch", 0x449}, {"zh", 0x436}, {"kh", 0x445}, {"ts", 0x446},
	{"ch", 0x447}, {"sh", 0x448}, {"yu", 0x44e}, {"ya", 0x44f}, {"yo", 0x451},
	{"a", 0x430}, {"b", 0x431}, {"v", 0x432}, {"g", 0x433}, {"d", 0x434}, {"e", 0x435},
	{"z", 0x437}, {"i", 0x438}, {"j", 0x439}, {"k", 0x43a}, {"l", 0x43b}, {"m", 0x43c},
	{"n", 0x43d}, {"o", 0x43e}, {"p", 0x43f}, {"r", 0x440}, {"s", 0x441}, {"t", 0x442},
	{"u", 0x443}, {"f", 0x444}, {"h", 0x445}, {"c", 0x43a}, {"q", 0x43a}, {"w", 0x432},
	{"y", 0x44b}, {"'", 0x44c},
};

int text_translit(const char *in, char *out, size_t outsz)
{
	struct sb b = { out, 0, outsz, 0 };
	uint32_t cp, nx;
	size_t k;
	int has_cyr = 0;
	out[0] = 0;
	for (const char *s = in; *s && (k = utf8_decode(s, &cp)); s += k)
		has_cyr |= cp_is_cyr(cp);

	if (has_cyr) {
		for (const char *s = in; *s && (k = utf8_decode(s, &cp)); s += k) {
			if (!cp_is_cyr(cp)) { sb_cp(&b, cp); continue; }
			uint32_t lo = cp_lower(cp);
			const char *t = lo == 0x451 ? "yo" : ru2lat[lo - 0x430];
			int up = cp_is_upper(cp);
			int allcaps = up && s[k] && utf8_decode(s + k, &nx) && cp_is_upper(nx);
			for (int i = 0; t[i]; i++)
				sb_cp(&b, (up && (i == 0 || allcaps)) ? cp_upper((uint8_t)t[i]) : (uint8_t)t[i]);
		}
		return b.err ? -1 : 0;
	}

	for (const char *s = in; *s;) {
		size_t best = 0;
		uint32_t res = 0;
		for (size_t i = 0; i < sizeof lat2ru / sizeof lat2ru[0]; i++) {
			size_t n = strlen(lat2ru[i].lat);
			if (n > best && strncasecmp(s, lat2ru[i].lat, n) == 0) { best = n; res = lat2ru[i].cyr; }
		}
		if (best) {
			if (cp_is_upper((uint8_t)s[0])) res = cp_upper(res);
			sb_cp(&b, res);
			s += best;
		} else if (*s == 'x' || *s == 'X') {
			sb_cp(&b, *s == 'X' ? 0x41a : 0x43a);
			sb_cp(&b, 0x441);
			s++;
		} else {
			k = utf8_decode(s, &cp);
			sb_cp(&b, cp);
			s += k ? k : 1;
		}
	}
	return b.err ? -1 : 0;
}

int word_text(const struct key *w, int n, int lay, char *out, size_t outsz)
{
	struct sb b = { out, 0, outsz, 0 };
	out[0] = 0;
	for (int i = 0; i < n; i++) {
		const char *t = layout_char(lay, w[i].code, w[i].shift);
		if (t) sb_str(&b, t);
	}
	return b.err ? -1 : (int)b.len;
}
