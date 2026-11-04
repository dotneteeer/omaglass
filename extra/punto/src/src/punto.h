/* Omarchy Punto Switcher — shared declarations. */
#ifndef PUNTO_H
#define PUNTO_H

#include <stddef.h>
#include <stdint.h>

enum { L_EN = 0, L_RU = 1, NLAYOUT = 2 };
#define OTHER(l) ((l) ^ 1)

#define MAXWORD 48      /* longer "words" are not tracked */
#define NKEYS   58      /* keycodes 0..KEY_SPACE */
#define TRI_DIM 34      /* 0 = word boundary, 1..33 = letter keys */

struct key {
	uint8_t code;
	uint8_t shift;
};

/* ---- layouts.c ---- */
const char *layout_char(int lay, int code, int shift);   /* UTF-8 or NULL */
int  is_word_key(int code);          /* letter key in either layout */
int  is_letter(int lay, int code);   /* produces a letter in this layout */
int  key_index(int code);            /* 1..33 for word keys, else 0 */
int  layout_find(int lay, uint32_t cp, int *code, int *shift);
size_t utf8_decode(const char *s, uint32_t *cp);
int  utf8_encode(uint32_t cp, char *out);
int  cp_is_cyr(uint32_t cp);
int  cp_is_lat(uint32_t cp);
uint32_t cp_swapcase(uint32_t cp);
int  text_convert(const char *in, char *out, size_t outsz, int *target);
int  text_swapcase(const char *in, char *out, size_t outsz);
int  text_translit(const char *in, char *out, size_t outsz);
int  word_text(const struct key *w, int n, int lay, char *out, size_t outsz);

/* ---- config.c ---- */
#define MAXEXCL 32
#define MAXREPL 64
struct cfg {
	int auto_switch;
	int early_switch;
	int early_min;
	int margin;          /* trigram margin at word end, 1/8 bit */
	int early_margin;    /* trigram margin mid-word, 1/8 bit */
	int short_tier;      /* 2-letter words switch only if rank < tier*200 */
	int fix_two_caps;
	int notify;
	int key_delay_us;
	int grab;
	int nexcl;
	char excl[MAXEXCL][64];
	int nrepl;
	char repl_from[MAXREPL][32];
	char repl_to[MAXREPL][160];
};
extern struct cfg cfg;
void cfg_defaults(void);
int  cfg_load(const char *path);

/* ---- detect.c ---- */
struct dict {
	const uint8_t *map;
	size_t size;
	uint32_t n;
	const uint32_t *off;
	const uint8_t *tri;
	const uint8_t *blob;
};
int  dict_load(struct dict *d, const char *path);
int  dict_lookup(const struct dict *d, const uint8_t *k, int n);  /* 0 or tier+1 */
int  dict_has_prefix(const struct dict *d, const uint8_t *k, int n);
int  tri_cost(const struct dict *d, const uint8_t *k, int n);

enum { V_KEEP = 0, V_SWITCH = 1 };
struct why {
	int len_cur, len_oth;
	int in_cur, in_oth;      /* tier+1 or 0 */
	int cost_cur, cost_oth;
	const char *reason;
};
extern struct dict dicts[NLAYOUT];
int  det_load(const char *datadir);
int  decide_word(const struct key *w, int n, int cur, struct why *why);
int  decide_early(const struct key *w, int n, int cur, struct why *why);
int  decide_single(const struct key *k, int cur);
int  word_known(const struct key *w, int n, int lay);
int  exc_load(const char *path);
int  exc_match(const struct key *w, int n, int prefix_ok);

/* ---- hypr.c ---- */
int  hypr_init(void);
int  hypr_request(const char *cmd, char *out, size_t outsz);
int  hypr_events_connect(void);
int  hypr_query(int *cur_lay);               /* fills index map, cur layout */
int  hypr_switch(int lay);
int  hypr_device_layout(const char *dev, int *lay);
int  hypr_layout_from_name(const char *name); /* "Russian" -> L_RU, -1 unknown */

/* ---- inject.c ---- */
int  inj_init(void);
void inj_key(int code, int shift);
void inj_forward(int code, int val);
void inj_backspace(int n);
void inj_replay(const struct key *w, int n);
int  inj_text(const char *utf8, int pref_lay, int *cur_lay);
int  inj_text_ok(const char *utf8);

/* ---- daemon.c ---- */
int  daemon_run(int debug, int dry_run);

/* ---- helpers (main.c) ---- */
const char *data_dir(void);
const char *config_path(void);
void spawn_detached(char *const argv[]);
void dbg(const char *fmt, ...);
extern int g_debug;

#endif
