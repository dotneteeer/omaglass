/* ~/.config/punto/config — "key = value" lines, '#' comments. */
#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include "punto.h"

struct cfg cfg;

void cfg_defaults(void)
{
	memset(&cfg, 0, sizeof cfg);
	cfg.auto_switch = 1;
	cfg.early_switch = 1;
	cfg.early_min = 3;
	cfg.margin = 16;
	cfg.early_margin = 16;
	cfg.short_tier = 10;
	cfg.fix_two_caps = 1;
	cfg.notify = 1;
	cfg.key_delay_us = 300;
	cfg.grab = 1;
	static const char *const excl[] = { "keepassxc", "1password", "bitwarden" };
	for (size_t i = 0; i < sizeof excl / sizeof *excl; i++)
		snprintf(cfg.excl[cfg.nexcl++], sizeof cfg.excl[0], "%s", excl[i]);
}

static char *trim(char *s)
{
	while (isspace((unsigned char)*s)) s++;
	char *e = s + strlen(s);
	while (e > s && isspace((unsigned char)e[-1])) *--e = 0;
	return s;
}

static int yes(const char *v)
{
	return !strcasecmp(v, "yes") || !strcasecmp(v, "true") || !strcasecmp(v, "on") || !strcmp(v, "1");
}

int cfg_load(const char *path)
{
	FILE *f = fopen(path, "re");
	if (!f) return -1;
	char line[512];
	int user_excl = 0;
	while (fgets(line, sizeof line, f)) {
		char *s = trim(line);
		if (!*s || *s == '#') continue;
		char *eq = strchr(s, '=');
		if (!eq) continue;
		*eq = 0;
		char *k = trim(s), *v = trim(eq + 1);
		if (!strcmp(k, "auto_switch")) cfg.auto_switch = yes(v);
		else if (!strcmp(k, "early_switch")) cfg.early_switch = yes(v);
		else if (!strcmp(k, "early_min")) cfg.early_min = atoi(v) < 2 ? 2 : atoi(v);
		else if (!strcmp(k, "margin")) cfg.margin = atoi(v);
		else if (!strcmp(k, "early_margin")) cfg.early_margin = atoi(v);
		else if (!strcmp(k, "short_tier")) cfg.short_tier = atoi(v);
		else if (!strcmp(k, "fix_two_caps")) cfg.fix_two_caps = yes(v);
		else if (!strcmp(k, "notify")) cfg.notify = yes(v);
		else if (!strcmp(k, "key_delay_us")) cfg.key_delay_us = atoi(v);
		else if (!strcmp(k, "grab")) cfg.grab = !strcmp(v, "yes") || !strcmp(v, "1");
		else if (!strcmp(k, "exclude")) {
			if (!user_excl) { cfg.nexcl = 0; user_excl = 1; }  /* user list replaces defaults */
			if (cfg.nexcl < MAXEXCL && *v)
				snprintf(cfg.excl[cfg.nexcl++], sizeof cfg.excl[0], "%s", v);
		} else if (!strcmp(k, "replace")) {
			/* replace = abbr => expansion */
			char *arrow = strstr(v, "=>");
			if (!arrow) continue;
			*arrow = 0;
			char *from = trim(v), *to = trim(arrow + 2);
			if (cfg.nrepl < MAXREPL && *from && *to) {
				snprintf(cfg.repl_from[cfg.nrepl], sizeof cfg.repl_from[0], "%s", from);
				snprintf(cfg.repl_to[cfg.nrepl], sizeof cfg.repl_to[0], "%s", to);
				cfg.nrepl++;
			}
		}
	}
	fclose(f);
	return 0;
}
