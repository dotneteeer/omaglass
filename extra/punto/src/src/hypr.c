/* Hyprland IPC over its UNIX sockets (no hyprctl process spawns). */
#include <dirent.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>
#include "punto.h"

static char sock1[108], sock2[108];
static int lay_index[NLAYOUT] = { -1, -1 };   /* our layout -> Hyprland index */

int hypr_init(void)
{
	const char *rt = getenv("XDG_RUNTIME_DIR");
	const char *sig = getenv("HYPRLAND_INSTANCE_SIGNATURE");
	char dir[512], best[256] = "";
	if (!rt) return -1;
	if (!sig || !*sig) {
		/* Fall back to the newest instance directory. */
		snprintf(dir, sizeof dir, "%s/hypr", rt);
		DIR *d = opendir(dir);
		if (!d) return -1;
		time_t newest = 0;
		struct dirent *e;
		while ((e = readdir(d))) {
			char p[800];
			struct stat st;
			if (e->d_name[0] == '.') continue;
			snprintf(p, sizeof p, "%s/%s/.socket.sock", dir, e->d_name);
			if (stat(p, &st) == 0 && st.st_mtime >= newest) {
				newest = st.st_mtime;
				snprintf(best, sizeof best, "%s", e->d_name);
			}
		}
		closedir(d);
		if (!best[0]) return -1;
		sig = best;
	}
	snprintf(sock1, sizeof sock1, "%s/hypr/%s/.socket.sock", rt, sig);
	snprintf(sock2, sizeof sock2, "%s/hypr/%s/.socket2.sock", rt, sig);
	return 0;
}

static int connect_unix(const char *path)
{
	int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
	if (fd < 0) return -1;
	struct sockaddr_un a = { .sun_family = AF_UNIX };
	snprintf(a.sun_path, sizeof a.sun_path, "%s", path);
	if (connect(fd, (struct sockaddr *)&a, sizeof a) < 0) { close(fd); return -1; }
	return fd;
}

int hypr_request(const char *cmd, char *out, size_t outsz)
{
	int fd = connect_unix(sock1);
	if (fd < 0) return -1;
	size_t len = strlen(cmd), got = 0;
	if (write(fd, cmd, len) != (ssize_t)len) { close(fd); return -1; }
	if (out && outsz) {
		ssize_t r;
		while (got + 1 < outsz && (r = read(fd, out + got, outsz - 1 - got)) > 0) got += r;
		out[got] = 0;
	} else {
		char tmp[64];
		while (read(fd, tmp, sizeof tmp) > 0) {}
	}
	close(fd);
	return (int)got;
}

int hypr_events_connect(void) { return connect_unix(sock2); }

int hypr_layout_from_name(const char *name)
{
	if (strstr(name, "Russian")) return L_RU;
	if (strstr(name, "English")) return L_EN;
	return -1;
}

/* Copy the JSON string value of "key" found before position lim into out. */
static int json_str_before(const char *buf, const char *lim, const char *key, char *out, size_t n)
{
	const char *hit = NULL;
	for (const char *p = buf; (p = strstr(p, key)) && p < lim; p++) hit = p;
	if (!hit) return -1;
	const char *v = strchr(hit + strlen(key), '"');
	if (!v) return -1;
	v++;
	size_t i = 0;
	while (v[i] && v[i] != '"' && i + 1 < n) { out[i] = v[i]; i++; }
	out[i] = 0;
	return 0;
}

int hypr_query(int *cur_lay)
{
	static char buf[32768];
	if (hypr_request("j/devices", buf, sizeof buf) <= 0) return -1;
	const char *kb = strstr(buf, "\"keyboards\"");
	const char *mainkb = kb ? strstr(kb, "\"main\": true") : NULL;
	if (!mainkb) return -1;
	char layouts[128], keymap[128];
	if (json_str_before(kb, mainkb, "\"layout\":", layouts, sizeof layouts) < 0 ||
	    json_str_before(kb, mainkb, "\"active_keymap\":", keymap, sizeof keymap) < 0)
		return -1;
	lay_index[L_EN] = lay_index[L_RU] = -1;
	int idx = 0;
	for (char *tok = strtok(layouts, ","); tok; tok = strtok(NULL, ","), idx++) {
		if (!strcmp(tok, "us")) lay_index[L_EN] = idx;
		else if (!strcmp(tok, "ru")) lay_index[L_RU] = idx;
	}
	if (lay_index[L_EN] < 0 || lay_index[L_RU] < 0) {
		fprintf(stderr, "punto: kb_layout must contain both \"us\" and \"ru\" (got \"%s\")\n", layouts);
		return -1;
	}
	*cur_lay = hypr_layout_from_name(keymap);
	return 0;
}

/* Current layout of one keyboard, by its Hyprland name. */
int hypr_device_layout(const char *dev, int *lay)
{
	static char buf[32768];
	char key[160], keymap[128];
	if (hypr_request("j/devices", buf, sizeof buf) <= 0) return -1;
	snprintf(key, sizeof key, "\"name\": \"%s\"", dev);
	const char *p = strstr(buf, key), *end;
	if (!p || !(end = strchr(p, '}'))) return -1;
	if (json_str_before(p, end, "\"active_keymap\":", keymap, sizeof keymap) < 0) return -1;
	*lay = hypr_layout_from_name(keymap);
	return *lay < 0 ? -1 : 0;
}

int hypr_switch(int lay)
{
	char cmd[64], out[64];
	snprintf(cmd, sizeof cmd, "switchxkblayout all %d", lay_index[lay]);
	if (hypr_request(cmd, out, sizeof out) < 0) return -1;
	if (strncmp(out, "ok", 2)) return -1;
	/* An input method (fcitx5) picks up the new group asynchronously: keys typed
	 * right away still come out in the old layout ("ghbdtn" -> "gривет"). */
	struct timespec ts = { 0, 30 * 1000000L };
	nanosleep(&ts, NULL);
	return 0;
}
