#include <unistd.h>
#include <stdlib.h>
/* Unit tests: layouts, text transforms, detector decisions. Run via `make test`. */
#include <stdio.h>
#include <string.h>
#include "../src/punto.h"

static int fails, total;

#define CHECK(cond, ...) do { \
	total++; \
	if (!(cond)) { fails++; printf("FAIL %s:%d: ", __FILE__, __LINE__); printf(__VA_ARGS__); printf("\n"); } \
} while (0)

static int keys_of(const char *s, int lay, struct key *w)
{
	int n = 0;
	uint32_t cp;
	size_t k;
	for (; *s && (k = utf8_decode(s, &cp)); s += k) {
		int code, sh;
		if (!layout_find(lay, cp, &code, &sh)) return -1;
		w[n++] = (struct key){ code, sh };
	}
	return n;
}

static int verdict(const char *typed, int lay)
{
	struct key w[MAXWORD];
	struct why y;
	int n = keys_of(typed, lay, w);
	return n > 0 ? decide_word(w, n, lay, &y) : -1;
}

static int early_at(const char *typed, int lay)
{
	struct key w[MAXWORD];
	struct why y;
	int n = keys_of(typed, lay, w);
	for (int j = 1; j <= n; j++)
		if (decide_early(w, j, lay, &y) == V_SWITCH) return j;
	return 0;
}

static void test_layouts(void)
{
	/* Every letter key maps both ways in both layouts. */
	for (int lay = 0; lay < NLAYOUT; lay++)
		for (int c = 1; c < NKEYS; c++)
			for (int sh = 0; sh < 2; sh++) {
				const char *t = layout_char(lay, c, sh);
				uint32_t cp;
				int code, s2;
				if (!t) continue;
				utf8_decode(t, &cp);
				CHECK(layout_find(lay, cp, &code, &s2), "find %s", t);
				if (is_word_key(c)) CHECK(code == c && s2 == sh, "roundtrip %s", t);
			}
	int idx[TRI_DIM] = { 0 }, cnt = 0;
	for (int c = 0; c < NKEYS; c++)
		if (key_index(c)) { idx[key_index(c)]++; cnt++; }
	CHECK(cnt == 33, "33 word keys, got %d", cnt);
	for (int i = 1; i < TRI_DIM; i++) CHECK(idx[i] == 1, "index %d used %d times", i, idx[i]);

	struct key w[MAXWORD];
	char out[256];
	int n = keys_of("Ghbdtn", L_EN, w);
	word_text(w, n, L_RU, out, sizeof out);
	CHECK(!strcmp(out, "Привет"), "word_text: %s", out);
}

static void test_transforms(void)
{
	char out[512];
	int target;
	CHECK(!text_convert("ghbdtn? rfr ltkf&", out, sizeof out, &target) && target == L_RU &&
	      !strcmp(out, "привет, как дела?"), "convert en->ru: %s", out);
	CHECK(!text_convert("руддщ цщкдв", out, sizeof out, &target) && target == L_EN &&
	      !strcmp(out, "hello world"), "convert ru->en: %s", out);
	CHECK(!text_swapcase("пРИВЕТ World", out, sizeof out) && !strcmp(out, "Привет wORLD"),
	      "swapcase: %s", out);
	CHECK(!text_translit("Щука и ЖУК", out, sizeof out) && !strcmp(out, "Shchuka i ZHUK"),
	      "translit ru->lat: %s", out);
	CHECK(!text_translit("Privet, shchuka", out, sizeof out) && !strcmp(out, "Привет, щука"),
	      "translit lat->ru: %s", out);
	CHECK(text_convert("123 !?", out, sizeof out, &target) < 0, "convert without letters");
}

static void test_decisions(void)
{
	/* Russian typed with the English layout active, and vice versa. */
	const char *ru_in_en[] = { "ghbdtn", "vbh", "rfr", "ltkf", "cgfcb,j", "rjvgm.nth", ";bpym",
	                           "ytn", "yt", "lf", "ns", "Ghbdtn", NULL };
	for (int i = 0; ru_in_en[i]; i++)
		CHECK(verdict(ru_in_en[i], L_EN) == V_SWITCH, "should switch: %s", ru_in_en[i]);
	const char *en_in_ru[] = { "руддщ", "цщкдв", "еру", "рш", "ызгвщ", NULL };
	for (int i = 0; en_in_ru[i]; i++)
		CHECK(verdict(en_in_ru[i], L_RU) == V_SWITCH, "should switch: %s", en_in_ru[i]);

	/* Correct words stay. */
	const char *en_ok[] = { "hello", "the", "you", "ok", "here", "git", "sudo", "http", "pdf",
	                        "vscode", "hyprland", "omarchy", "kubernetes", "teh", "a", "i", "hello,", NULL };
	for (int i = 0; en_ok[i]; i++)
		CHECK(verdict(en_ok[i], L_EN) == V_KEEP, "should keep: %s", en_ok[i]);
	const char *ru_ok[] = { "привет", "мир", "да", "ты", "компьютер", "я", "в", NULL };
	for (int i = 0; ru_ok[i]; i++)
		CHECK(verdict(ru_ok[i], L_RU) == V_KEEP, "should keep: %s", ru_ok[i]);

	/* Early switching kicks in mid-word, but not on real prefixes. */
	CHECK(early_at("ghbdtn", L_EN) > 0 && early_at("ghbdtn", L_EN) <= 4, "early ghbdtn at %d",
	      early_at("ghbdtn", L_EN));
	CHECK(early_at("hello", L_EN) == 0, "no early for hello");
	CHECK(early_at("привет", L_RU) == 0, "no early for привет");

	/* Lone letters before a switched word. */
	struct key z = { 44, 0 }, a = { 30, 0 };   /* z → я, a stays a */
	CHECK(decide_single(&z, L_EN) == V_SWITCH, "z -> я");
	CHECK(decide_single(&a, L_EN) == V_KEEP, "a stays");

	/* Exceptions from a file are honoured. */
	char ef[] = "/tmp/punto_excXXXXXX";
	int fd = mkstemp(ef);
	if (fd >= 0 && write(fd, "ghbdtn\n", 7) == 7) close(fd);
	exc_load(ef);
	unlink(ef);
	CHECK(verdict("ghbdtn", L_EN) == V_KEEP, "exception respected");
	CHECK(early_at("ghbdtn", L_EN) == 0, "exception prefix blocks early");
}

int main(void)
{
	cfg_defaults();
	if (det_load(data_dir()) < 0) return 1;
	test_layouts();
	test_transforms();
	test_decisions();
	printf("%d/%d checks passed\n", total - fails, total);
	return fails != 0;
}
