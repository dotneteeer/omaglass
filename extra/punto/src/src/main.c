/* punto — Punto Switcher for Hyprland.
 *
 *   punto daemon [--debug] [--dry-run]   run the switcher
 *   punto <command>                      talk to the running daemon:
 *         convert-word | convert-selection | case | translit |
 *         toggle | on | off | status | reload
 *   punto check [-l en|ru] WORD...       show what the detector thinks
 *   punto bench en|ru [--wrong]          detector stats over stdin word list
 */
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <unistd.h>
#include "punto.h"

static int client(const char *cmd)
{
	const char *rt = getenv("XDG_RUNTIME_DIR");
	struct sockaddr_un a = { .sun_family = AF_UNIX };
	snprintf(a.sun_path, sizeof a.sun_path, "%s/punto.sock", rt ? rt : "/tmp");
	int fd = socket(AF_UNIX, SOCK_STREAM, 0);
	if (fd < 0 || connect(fd, (struct sockaddr *)&a, sizeof a) < 0) {
		fprintf(stderr, "punto: daemon not running (systemctl --user start punto)\n");
		return 1;
	}
	if (write(fd, cmd, strlen(cmd)) < 0 || write(fd, "\n", 1) < 0) return 1;
	shutdown(fd, SHUT_WR);
	char buf[512];
	ssize_t n;
	while ((n = read(fd, buf, sizeof buf)) > 0) fwrite(buf, 1, n, stdout);
	close(fd);
	return 0;
}

/* Turn text into the keystrokes that type it in layout lay. */
static int text_keys(const char *s, int lay, struct key *w)
{
	int n = 0;
	uint32_t cp;
	size_t k;
	for (; *s && (k = utf8_decode(s, &cp)) && n < MAXWORD; s += k) {
		int code, sh;
		if (!layout_find(lay, cp, &code, &sh) || !is_word_key(code)) return -1;
		w[n++] = (struct key){ code, sh };
	}
	return n;
}

static int guess_layout(const char *s)
{
	uint32_t cp;
	utf8_decode(s, &cp);
	return cp_is_cyr(cp) ? L_RU : L_EN;
}

static int check(int argc, char **argv)
{
	int force = -1;
	for (int i = 0; i < argc; i++) {
		if (!strcmp(argv[i], "-l") && i + 1 < argc) {
			force = !strcmp(argv[++i], "ru") ? L_RU : L_EN;
			continue;
		}
		int lay = force >= 0 ? force : guess_layout(argv[i]);
		struct key w[MAXWORD];
		struct why y;
		char other[MAXWORD * 4 + 1];
		int n = text_keys(argv[i], lay, w);
		if (n <= 0) { printf("%s: not typeable in %s\n", argv[i], lay ? "ru" : "en"); continue; }
		word_text(w, n, OTHER(lay), other, sizeof other);
		int early_at = 0;
		for (int j = 1; j <= n && !early_at; j++)
			if (decide_early(w, j, lay, &y) == V_SWITCH) early_at = j;
		int v = decide_word(w, n, lay, &y);
		printf("%-16s (typed in %s, other: %s)\n  at space: %s — %s [in dict %d/%d, cost %d/%d]\n",
		       argv[i], lay ? "ru" : "en", other, v ? "SWITCH" : "keep", y.reason,
		       y.in_cur, y.in_oth, y.cost_cur, y.cost_oth);
		if (early_at) printf("  early switch after %d keys\n", early_at);
	}
	return 0;
}

/* Feed a word list typed in layout lay (or, with --wrong, the same keystrokes
 * while the other layout is active) and count how often we'd switch. */
static int bench(int argc, char **argv)
{
	if (argc < 1) return 2;
	int lay = !strcmp(argv[0], "ru") ? L_RU : L_EN;
	int wrong = 0, verbose = 0;
	for (int i = 1; i < argc; i++) {
		if (!strcmp(argv[i], "--wrong")) wrong = 1;
		if (!strcmp(argv[i], "-v")) verbose = 1;
	}
	int active = wrong ? OTHER(lay) : lay;
	long total = 0, sw = 0, early = 0;
	char line[512];
	while (fgets(line, sizeof line, stdin)) {
		char *word = strtok(line, " \t\r\n");
		if (!word) continue;
		struct key w[MAXWORD];
		struct why y;
		int n = text_keys(word, lay, w);
		if (n < 2) continue;
		total++;
		int e = 0;
		for (int j = 1; j <= n && !e; j++) e = decide_early(w, j, active, &y) == V_SWITCH;
		/* An early switch is re-checked at the end of the word, so the final
		 * outcome is decide_word(); "early" counts temporary flips. */
		int s = decide_word(w, n, active, &y) == V_SWITCH;
		early += e && !s;
		sw += s;
		if (verbose && s != wrong) printf("%s %s (%s)\n", s ? "switched:" : "missed:", word, y.reason);
	}
	printf("%ld words, switched %ld (%.2f%%), early flip-flops %ld (%.2f%%)\n", total, sw,
	       total ? 100.0 * sw / total : 0, early, total ? 100.0 * early / total : 0);
	return 0;
}

int main(int argc, char **argv)
{
	if (argc < 2) {
		fprintf(stderr, "usage: punto daemon [--debug] [--dry-run] | punto <command> | punto check WORD...\n");
		return 2;
	}
	if (!strcmp(argv[1], "daemon")) {
		int debug = 0, dry = 0;
		for (int i = 2; i < argc; i++) {
			if (!strcmp(argv[i], "--debug")) debug = 1;
			else if (!strcmp(argv[i], "--dry-run")) dry = 1;
		}
		return daemon_run(debug, dry);
	}
	if (!strcmp(argv[1], "check") || !strcmp(argv[1], "bench")) {
		cfg_defaults();
		cfg_load(config_path());
		if (det_load(data_dir()) < 0) return 1;
		return argv[1][0] == 'c' ? check(argc - 2, argv + 2) : bench(argc - 2, argv + 2);
	}
	return client(argv[1]);
}
