/* The event loop: read keyboards passively, track the current word, fix it. */
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/inotify.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <unistd.h>
#include <linux/input.h>
#include "punto.h"

#define VKBD_NAME "punto-virtual-keyboard"
#define MAXDEV 32
#define BIT(arr, b) ((arr)[(b) / 8] & (1 << ((b) % 8)))

enum { P_INOTIFY, P_HYPR, P_CTL, P_DEV0 };

struct dev { int fd; int num; int kbd; int grabbed; };
static struct dev devs[MAXDEV];
static int ndev;
static struct pollfd pfd[P_DEV0 + MAXDEV];

struct word {
	struct key k[MAXWORD];
	int n;
	int lay;          /* layout the word is currently displayed in */
	int autoed;       /* displayed form was changed automatically */
	int noauto;       /* user intervened: leave this word alone */
	int overflow;
	struct key tail;  /* trailing "/" key ("." in ru), retyped with the word; code 0 = none */
	struct key head[4];   /* punctuation right before the word, retyped with it (".ьщвуд" -> "/model") */
	int nhead;
};

static struct word tok, ltok;         /* every printable key since the last space: for manual convert */
static int ltok_spaces;
static struct word cur, last, prev;   /* prev: word before cur, if only spaces between */
static int last_spaces, prev_spaces;
static int cur_lay = L_EN;
static int enabled = 1, excluded, dry_run;
static unsigned mods;   /* bit per modifier key */
static char win_class[128];
static char pending[64];
static char ctl_path[108];

static const int modkeys[] = {
	KEY_LEFTSHIFT, KEY_RIGHTSHIFT, KEY_LEFTCTRL, KEY_RIGHTCTRL,
	KEY_LEFTALT, KEY_RIGHTALT, KEY_LEFTMETA, KEY_RIGHTMETA,
};
#define M_SHIFT 0x03u
#define M_CHORD 0xfcu

static int modbit(int code)
{
	for (unsigned i = 0; i < sizeof modkeys / sizeof *modkeys; i++)
		if (modkeys[i] == code) return 1 << i;
	return 0;
}

/* ---------------- devices ---------------- */

static void set_mask(int fd, int type, const uint8_t *bits, size_t len)
{
	struct input_mask m = { .type = type, .codes_size = len, .codes_ptr = (uintptr_t)bits };
	ioctl(fd, EVIOCSMASK, &m);
}

static void open_dev(int num)
{
	char path[64], name[256] = "";
	uint8_t keys[KEY_MAX / 8 + 1] = { 0 };
	if (ndev >= MAXDEV) return;
	for (int i = 0; i < ndev; i++) if (devs[i].num == num) return;
	snprintf(path, sizeof path, "/dev/input/event%d", num);
	int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
	if (fd < 0) return;
	ioctl(fd, EVIOCGNAME(sizeof name), name);
	ioctl(fd, EVIOCGBIT(EV_KEY, sizeof keys), keys);
	int kbd = BIT(keys, KEY_A) && BIT(keys, KEY_Z) && BIT(keys, KEY_SPACE);
	int mouse = BIT(keys, BTN_LEFT);
	if (!strcmp(name, VKBD_NAME) || (!kbd && !mouse)) { close(fd); return; }

	/* Let the kernel drop everything we don't need: no wakeups on mouse motion. */
	static const int types[] = { EV_REL, EV_ABS, EV_MSC, EV_SW, EV_LED, EV_SND, EV_REP, EV_FF };
	for (unsigned i = 0; i < sizeof types / sizeof *types; i++) set_mask(fd, types[i], NULL, 0);
	if (!kbd) {
		uint8_t btn[KEY_MAX / 8 + 1] = { 0 };
		btn[BTN_LEFT / 8] |= 1 << (BTN_LEFT % 8);
		btn[BTN_RIGHT / 8] |= 1 << (BTN_RIGHT % 8);
		btn[BTN_MIDDLE / 8] |= 1 << (BTN_MIDDLE % 8);
		set_mask(fd, EV_KEY, btn, sizeof btn);
	}
	/* Own the keyboard: every key then reaches apps through our virtual keyboard,
	 * in order with our corrections. A real key pressed during a correction is no
	 * longer lost, and the held trigger key no longer collides with its own replay. */
	int grabbed = kbd && !mouse && !dry_run && cfg.grab && ioctl(fd, EVIOCGRAB, 1) == 0;
	devs[ndev] = (struct dev){ fd, num, kbd, grabbed };
	pfd[P_DEV0 + ndev] = (struct pollfd){ .fd = fd, .events = POLLIN };
	ndev++;
	dbg("device event%d %s (%s)%s", num, kbd ? "keyboard" : "mouse", name, grabbed ? " [grabbed]" : "");
}

static void close_dev(int i)
{
	dbg("device event%d removed", devs[i].num);
	close(devs[i].fd);
	ndev--;
	devs[i] = devs[ndev];
	pfd[P_DEV0 + i] = pfd[P_DEV0 + ndev];
	mods = 0;
}

static void scan_devs(void)
{
	DIR *d = opendir("/dev/input");
	struct dirent *e;
	if (!d) return;
	while ((e = readdir(d)))
		if (!strncmp(e->d_name, "event", 5)) open_dev(atoi(e->d_name + 5));
	closedir(d);
}

/* Real modifier state straight from the kernel (in case a release was missed). */
static unsigned query_mods(void)
{
	unsigned m = 0;
	for (int i = 0; i < ndev; i++) {
		uint8_t st[KEY_MAX / 8 + 1] = { 0 };
		if (!devs[i].kbd || ioctl(devs[i].fd, EVIOCGKEY(sizeof st), st) < 0) continue;
		for (unsigned j = 0; j < sizeof modkeys / sizeof *modkeys; j++)
			if (BIT(st, modkeys[j])) m |= 1u << j;
	}
	return m;
}

/* Any key down on a keyboard, per the kernel. */
static int keys_held(void)
{
	for (int i = 0; i < ndev; i++) {
		uint8_t st[KEY_MAX / 8 + 1] = { 0 };
		if (!devs[i].kbd || ioctl(devs[i].fd, EVIOCGKEY(sizeof st), st) < 0) continue;
		for (unsigned j = 0; j < sizeof st; j++) if (st[j]) return 1;
	}
	return 0;
}

/* ---------------- word handling ---------------- */

static int can_auto(void) { return cfg.auto_switch && enabled && !excluded && cur_lay >= 0; }

static void reset_words(void)
{
	cur.n = 0;
	cur.nhead = 0;
	cur.tail.code = 0;
	cur.overflow = 0;
	last.n = 0;
	last_spaces = 0;
	prev.n = 0;
}

/* Forget everything, including the manual-convert token. */
static void reset_all(void)
{
	tok.n = tok.overflow = 0;
	ltok.n = ltok_spaces = 0;
	reset_words();
}

static void set_layout(int lay)
{
	if (lay == cur_lay) return;
	if (hypr_switch(lay) == 0) cur_lay = lay;
}

static void spaces_out(int n)
{
	while (n-- > 0) inj_key(KEY_SPACE, 0);
	inj_replay(NULL, 0);
}

/* Delete the word (+ trailing spaces) and retype the same keys in target layout. */
static void retype(struct word *w, int spaces, int target)
{
	dbg("retype len=%d spaces=%d -> %s", w->n, spaces, target == L_RU ? "ru" : "en");
	if (dry_run) { w->lay = target; return; }
	inj_backspace(w->nhead + w->n + !!w->tail.code + spaces);
	if (hypr_switch(target) == 0) cur_lay = target;
	inj_replay(w->head, w->nhead);
	inj_replay(w->k, w->n);
	if (w->tail.code) inj_replay(&w->tail, 1);
	spaces_out(spaces);
	w->lay = cur_lay;
	if (w == &last || w == &ltok) ltok.lay = cur_lay;
	else tok.lay = cur_lay;
}

/* Switch cur; take a lone preceding letter along if it reads better there too
 * ("z nt,z" → "я тебя"). */
static void switch_cur(int spaces, int target)
{
	if (prev.n == 1 && !cur.nhead && !prev.noauto && prev.lay == OTHER(target) &&
	    decide_single(&prev.k[0], prev.lay) == V_SWITCH) {
		dbg("taking single letter along");
		if (!dry_run) {
			inj_backspace(cur.n + !!cur.tail.code + spaces + prev_spaces + 1);
			if (hypr_switch(target) == 0) cur_lay = target;
			inj_replay(prev.k, 1);
			spaces_out(prev_spaces);
			inj_replay(cur.k, cur.n);
			if (cur.tail.code) inj_replay(&cur.tail, 1);
			spaces_out(spaces);
		}
		prev.n = 0;
		cur.lay = target;
		tok.lay = cur_lay;
		return;
	}
	retype(&cur, spaces, target);
}

/* "ПРивет" -> "Привет", judged in the layout the word will end up in. */
static int two_caps(struct word *w, int lay)
{
	if (!cfg.fix_two_caps || w->n < 3 || !w->k[0].shift || !w->k[1].shift) return 0;
	for (int i = 2; i < w->n; i++) if (w->k[i].shift) return 0;
	for (int i = 0; i < w->n; i++) if (!is_letter(lay, w->k[i].code)) return 0;
	if (!word_known(w->k, w->n, lay)) return 0;   /* leaves "IDs", "MBps" alone */
	w->k[1].shift = 0;
	return 1;
}

static void autoreplace(struct word *w)
{
	char text[MAXWORD * 4 + 1], buf[200];
	if (!cfg.nrepl || w->tail.code || w->nhead || word_text(w->k, w->n, w->lay, text, sizeof text) < 0) return;
	for (int i = 0; i < cfg.nrepl; i++) {
		if (strcmp(text, cfg.repl_from[i])) continue;
		dbg("autoreplace #%d", i);
		if (dry_run) return;
		snprintf(buf, sizeof buf, "%s ", cfg.repl_to[i]);
		int lay = w->lay;
		inj_backspace(w->n + 1);
		inj_text(buf, lay, &cur_lay);
		set_layout(lay);
		w->n = 0;   /* nothing left to convert */
		return;
	}
}

static void on_letter(int code, int shift)
{
	struct why y;
	if (cur.tail.code) reset_words();   /* "/" was mid-word, not trailing */
	if (cur.n == 0) {
		struct key head[4];
		int nhead = cur.nhead;
		memcpy(head, cur.head, sizeof head);
		memset(&cur, 0, sizeof cur);
		memcpy(cur.head, head, sizeof head);
		cur.nhead = nhead;
		prev = last;
		prev_spaces = last_spaces;
		if (!prev_spaces) prev.n = 0;
		last.n = 0;
		last_spaces = 0;
	}
	if (cur.overflow) return;
	if (cur.n >= MAXWORD) { cur.overflow = 1; return; }
	cur.k[cur.n++] = (struct key){ code, shift };
	cur.lay = cur_lay;
	if (!can_auto() || !cfg.early_switch || cur.autoed || cur.noauto) return;
	if (decide_early(cur.k, cur.n, cur_lay, &y) == V_SWITCH) {
		dbg("early: len=%d cost %d/%d (%s)", cur.n, y.cost_cur, y.cost_oth, y.reason);
		switch_cur(0, OTHER(cur_lay));
		cur.autoed = 1;
	}
}

static void on_space(void)
{
	struct why y;
	if (cur.n == 0 || cur.overflow) {
		cur.nhead = 0;
		if (last.n > 0) last_spaces++;
		if (cur.overflow) reset_words();
		return;
	}
	int v = V_KEEP;
	if (can_auto() && !cur.noauto) {
		if (cur.autoed) {
			/* Early switch: confirm it now that the whole word is known. */
			v = decide_word(cur.k, cur.n, OTHER(cur.lay), &y) == V_SWITCH ? V_KEEP : V_SWITCH;
		} else {
			v = decide_word(cur.k, cur.n, cur.lay, &y);
		}
		dbg("word: len=%d in=%d/%d cost=%d/%d -> %s (%s)", cur.n, y.in_cur, y.in_oth,
		    y.cost_cur, y.cost_oth, v ? "switch" : "keep", y.reason);
	}
	if (v == V_SWITCH) {
		int target = OTHER(cur.lay);
		two_caps(&cur, target);
		if (cur.autoed) retype(&cur, 1, target);
		else switch_cur(1, target);
		cur.autoed ^= 1;
	} else if (can_auto() && !cur.noauto && two_caps(&cur, cur.lay)) {
		retype(&cur, 1, cur.lay);
	}
	if (can_auto()) autoreplace(&cur);
	last = cur;
	last_spaces = last.n ? 1 : 0;
	cur.n = cur.nhead = 0;
}

static void on_backspace(void)
{
	if (cur.overflow) { reset_words(); return; }
	if (cur.tail.code) { cur.tail.code = 0; return; }
	if (cur.n > 0) { cur.n--; return; }
	if (cur.nhead > 0) { cur.nhead--; return; }
	if (last_spaces > 0 && --last_spaces == 0 && last.n > 0) {
		cur = last;      /* back inside the previous word */
		last.n = 0;
		prev.n = 0;
	}
}

static void run_cmd(const char *cmd);

static void on_key(int code, int val)
{
	int mb = modbit(code);
	if (mb) {
		if (val) mods |= mb;
		else mods &= ~mb;
	}
	if (!val && pending[0] && !keys_held()) {
		char c[sizeof pending];
		memcpy(c, pending, sizeof c);
		pending[0] = 0;
		run_cmd(c);
	}
	if (mb || val == 0) return;
	switch (code) {
	case KEY_PAUSE: case KEY_SCROLLLOCK: case KEY_CAPSLOCK: case KEY_NUMLOCK:
	case KEY_SYSRQ: case KEY_FN:
		return;
	case BTN_LEFT: case BTN_RIGHT: case BTN_MIDDLE:
		reset_all();
		return;
	}
	if (mods & M_CHORD) { reset_all(); return; }
	if (code == KEY_SPACE) {
		if (tok.n > 0 && !tok.overflow) { ltok = tok; ltok_spaces = 1; }
		else if (ltok.n > 0 && !tok.overflow) ltok_spaces++;
		else ltok.n = ltok_spaces = 0;
		tok.n = tok.overflow = 0;
	} else if (code == KEY_BACKSPACE) {
		if (tok.overflow) tok.n = tok.overflow = 0;
		else if (tok.n > 0) tok.n--;
		else if (ltok_spaces > 0 && --ltok_spaces == 0 && ltok.n > 0) { tok = ltok; ltok.n = 0; }
	} else if (layout_char(L_EN, code, 0)) {
		if (tok.n == 0) tok.lay = cur_lay;
		if (tok.n >= MAXWORD) tok.overflow = 1;
		else if (!tok.overflow) tok.k[tok.n++] = (struct key){ code, !!(mods & M_SHIFT) };
	} else {
		tok.n = tok.overflow = 0;
		ltok.n = ltok_spaces = 0;
	}
	if (code == KEY_SLASH && cur.n > 0 && !cur.overflow && !cur.tail.code) {
		cur.tail = (struct key){ code, !!(mods & M_SHIFT) };   /* "ghbdtn/" -> "привет." */
		return;
	}
	if (is_word_key(code)) on_letter(code, !!(mods & M_SHIFT));
	else if (code == KEY_SPACE) on_space();
	else if (code == KEY_BACKSPACE) on_backspace();
	else if (layout_char(L_EN, code, 0)) {   /* digits/punctuation end the auto word, not the manual token */
		int h = cur.n || cur.tail.code ? 0 : cur.nhead;
		reset_words();
		if (h < (int)(sizeof cur.head / sizeof *cur.head)) {
			cur.nhead = h;
			cur.head[cur.nhead++] = (struct key){ code, !!(mods & M_SHIFT) };
		}
	} else reset_all();
}

/* ---------------- selection commands ---------------- */

static int read_primary(char *buf, size_t sz)
{
	int p[2];
	if (pipe2(p, O_CLOEXEC) < 0) return -1;
	pid_t pid = fork();
	if (pid < 0) { close(p[0]); close(p[1]); return -1; }
	if (pid == 0) {
		dup2(p[1], 1);
		int nul = open("/dev/null", O_WRONLY);
		if (nul >= 0) dup2(nul, 2);
		execlp("wl-paste", "wl-paste", "--primary", "--no-newline", (char *)NULL);
		_exit(127);
	}
	close(p[1]);
	size_t got = 0;
	struct pollfd q = { .fd = p[0], .events = POLLIN };
	while (got + 1 < sz && poll(&q, 1, 1000) > 0) {
		ssize_t r = read(p[0], buf + got, sz - 1 - got);
		if (r <= 0) break;
		got += r;
	}
	buf[got] = 0;
	close(p[0]);
	kill(pid, SIGTERM);
	waitpid(pid, NULL, 0);
	if (got + 1 >= sz) return -1;   /* too large: refuse rather than truncate */
	return (int)got;
}

static void notify(const char *msg)
{
	if (!cfg.notify) return;
	char *argv[] = { "notify-send", "-a", "Punto", "-t", "1500", (char *)msg, NULL };
	spawn_detached(argv);
}

static const char *selection_op(const char *op)
{
	static char in[4096], out[16384];
	int target = cur_lay, start = cur_lay, r;
	if (cur_lay < 0) return "unsupported layout";
	if (read_primary(in, sizeof in) <= 0) return "no selection";
	if (!strcmp(op, "convert-selection")) r = text_convert(in, out, sizeof out, &target);
	else if (!strcmp(op, "case")) r = text_swapcase(in, out, sizeof out);
	else r = text_translit(in, out, sizeof out);
	if (r < 0) return "nothing to convert";
	if (!inj_text_ok(out)) { notify("Selection has characters that can't be typed"); return "untypeable"; }
	if (dry_run) return "ok (dry run)";
	if (inj_text(out, target, &cur_lay) < 0) return "typing failed";
	set_layout(strcmp(op, "convert-selection") ? start : target);
	reset_all();
	return "ok";
}

static const char *convert_word(void)
{
	struct word *w;
	int spaces;
	/* Letters-only words go through the auto-switch state (undo + exceptions);
	 * anything with digits/punctuation is converted key by key from tok/ltok. */
	if (cur.n > 0 && !cur.overflow && tok.n == cur.nhead + cur.n + !!cur.tail.code) { w = &cur; spaces = 0; }
	else if (tok.n > 0 && !tok.overflow) { w = &tok; spaces = 0; }
	else if (last.n > 0 && ltok.n == last.nhead + last.n + !!last.tail.code) { w = &last; spaces = last_spaces; }
	else if (ltok.n > 0) { w = &ltok; spaces = ltok_spaces; }
	else return "nothing to convert";
	if (w->lay < 0) return "unsupported layout";
	retype(w, spaces, OTHER(w->lay));
	w->autoed = 0;
	w->noauto = 1;
	return "ok";
}

static const char *do_cmd(const char *cmd)
{
	static char status[256];
	if (!strcmp(cmd, "convert-word")) return convert_word();
	if (!strcmp(cmd, "convert-selection") || !strcmp(cmd, "case") || !strcmp(cmd, "translit"))
		return selection_op(cmd);
	if (!strcmp(cmd, "toggle") || !strcmp(cmd, "on") || !strcmp(cmd, "off")) {
		enabled = !strcmp(cmd, "toggle") ? !enabled : !strcmp(cmd, "on");
		reset_all();
		notify(enabled ? "Auto-switch on" : "Auto-switch off");
		return enabled ? "auto-switch on" : "auto-switch off";
	}
	if (!strcmp(cmd, "reload")) {
		cfg_defaults();
		cfg_load(config_path());
		return "config reloaded";
	}
	if (!strcmp(cmd, "status")) {
		snprintf(status, sizeof status,
		         "auto-switch: %s%s\nlayout: %s\nwindow: %s\nkeyboards/mice: %d\n",
		         enabled && cfg.auto_switch ? "on" : "off", excluded ? " (excluded app)" : "",
		         cur_lay == L_RU ? "ru" : cur_lay == L_EN ? "en" : "other",
		         win_class[0] ? win_class : "?", ndev);
		return status;
	}
	return "unknown command";
}

static void run_cmd(const char *cmd)
{
	const char *r = do_cmd(cmd);
	dbg("command %s: %s", cmd, r);
}

static int is_hotkey_cmd(const char *c)
{
	return !strcmp(c, "convert-word") || !strcmp(c, "convert-selection") ||
	       !strcmp(c, "case") || !strcmp(c, "translit");
}

static void on_ctl(int lfd)
{
	int c = accept4(lfd, NULL, NULL, SOCK_CLOEXEC);
	if (c < 0) return;
	struct timeval tv = { 0, 200000 };
	setsockopt(c, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof tv);
	char buf[64];
	ssize_t n = read(c, buf, sizeof buf - 1);
	if (n <= 0) { close(c); return; }
	buf[n] = 0;
	buf[strcspn(buf, "\r\n ")] = 0;
	const char *reply;
	/* Hotkeys fire while the bind keys (Pause, Shift, Alt) are still held: wait
	 * until they're released. Hyprland drops the first key injected while the
	 * bind key is down, so "lf" + Pause gave "lда". */
	if (is_hotkey_cmd(buf) && ((mods = query_mods()) | keys_held())) {
		snprintf(pending, sizeof pending, "%s", buf);
		reply = "queued";
	} else {
		reply = do_cmd(buf);
	}
	if (write(c, reply, strlen(reply)) < 0 || write(c, "\n", 1) < 0) {}
	close(c);
}

static int ctl_listen(void)
{
	const char *rt = getenv("XDG_RUNTIME_DIR");
	if (!rt) return -1;
	snprintf(ctl_path, sizeof ctl_path, "%s/punto.sock", rt);
	int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0);
	struct sockaddr_un a = { .sun_family = AF_UNIX };
	snprintf(a.sun_path, sizeof a.sun_path, "%s", ctl_path);
	unlink(ctl_path);
	if (fd < 0 || bind(fd, (struct sockaddr *)&a, sizeof a) < 0 || listen(fd, 4) < 0) return -1;
	return fd;
}

/* ---------------- Hyprland events ---------------- */

static void on_hypr_line(char *l)
{
	if (!strncmp(l, "activelayout>>", 14)) {
		char *dev = l + 14, *comma = strchr(dev, ',');   /* device names have no commas */
		if (!comma) return;
		*comma = 0;
		/* IME keyboards (fcitx5) re-announce their own keymap on focus changes and
		 * on the next key, not the user's layout. Trusting them flipped cur_lay and
		 * reset the word right after its first letter: Pause then converted all
		 * but that letter. */
		if (!strncmp(dev, "hl-virtual-keyboard", 19)) return;
		int lay, grab = 0;
		for (int i = 0; i < ndev; i++) grab |= devs[i].grabbed;
		if (grab) {
			/* Every key reaches apps through our keyboard (Alt+Shift included), so
			 * its layout is the truth. Read it now: events from our own switches
			 * arrive late and would be stale. */
			if (strcmp(dev, VKBD_NAME) || hypr_device_layout(VKBD_NAME, &lay) < 0) return;
		} else {
			if (!strcmp(dev, VKBD_NAME)) return;
			lay = hypr_layout_from_name(comma + 1);
		}
		if (lay != cur_lay) { cur_lay = lay; reset_all(); }
	} else if (!strncmp(l, "activewindow>>", 14)) {
		char *cls = l + 14, *comma = strchr(cls, ',');
		if (comma) *comma = 0;
		/* Title changes (e.g. an animated terminal title) also fire this
		 * event; only a different window class should end the word. */
		if (!strcmp(win_class, cls)) return;
		snprintf(win_class, sizeof win_class, "%s", cls);
		excluded = 0;
		for (int i = 0; i < cfg.nexcl; i++)
			if (strcasestr(win_class, cfg.excl[i])) excluded = 1;
		reset_all();
	}
}

static int on_hypr(int fd)
{
	static char buf[8192];
	static size_t len;
	ssize_t r = read(fd, buf + len, sizeof buf - 1 - len);
	if (r <= 0) return r == 0 || errno != EAGAIN ? -1 : 0;
	len += r;
	buf[len] = 0;
	char *s = buf, *nl;
	while ((nl = strchr(s, '\n'))) {
		*nl = 0;
		on_hypr_line(s);
		s = nl + 1;
	}
	len = buf + len - s;
	memmove(buf, s, len);
	if (len == sizeof buf - 1) len = 0;   /* absurdly long line: drop */
	return 0;
}

/* ---------------- main loop ---------------- */

static volatile sig_atomic_t quit;
static void on_signal(int s) { (void)s; quit = 1; }

int daemon_run(int debug, int dry)
{
	g_debug = debug;
	dry_run = dry;
	cfg_defaults();
	cfg_load(config_path());

	char p[512];
	if (det_load(data_dir()) < 0) return 1;
	snprintf(p, sizeof p, "%s/exceptions", data_dir());
	exc_load(p);

	if (hypr_init() < 0 || hypr_query(&cur_lay) < 0) {
		fprintf(stderr, "punto: cannot talk to Hyprland\n");
		return 1;
	}
	int hfd = hypr_events_connect();
	if (hfd < 0) { fprintf(stderr, "punto: cannot open Hyprland event socket\n"); return 1; }
	fcntl(hfd, F_SETFL, O_NONBLOCK);

	if (!dry_run && inj_init() < 0) {
		fprintf(stderr, "punto: cannot open /dev/uinput: %s (see install.sh)\n", strerror(errno));
		return 1;
	}
	int lfd = ctl_listen();
	if (lfd < 0) { fprintf(stderr, "punto: cannot create control socket\n"); return 1; }

	int ifd = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);
	if (ifd >= 0) inotify_add_watch(ifd, "/dev/input", IN_CREATE | IN_ATTRIB);
	scan_devs();
	if (!ndev) {
		fprintf(stderr, "punto: no readable keyboards — is your user in the 'input' group?\n");
		return 1;
	}

	struct sigaction sa = { .sa_handler = on_signal };
	sigaction(SIGINT, &sa, NULL);
	sigaction(SIGTERM, &sa, NULL);
	signal(SIGPIPE, SIG_IGN);
	signal(SIGCHLD, SIG_DFL);

	pfd[P_INOTIFY] = (struct pollfd){ .fd = ifd, .events = POLLIN };
	pfd[P_HYPR] = (struct pollfd){ .fd = hfd, .events = POLLIN };
	pfd[P_CTL] = (struct pollfd){ .fd = lfd, .events = POLLIN };
	dbg("running: %d devices, layout %s", ndev, cur_lay == L_RU ? "ru" : "en");

	while (!quit) {
		if (poll(pfd, P_DEV0 + ndev, -1) < 0) {
			if (errno == EINTR) continue;
			break;
		}
		if (pfd[P_HYPR].revents) {
			if (on_hypr(hfd) < 0) { fprintf(stderr, "punto: Hyprland went away\n"); break; }
		}
		if (pfd[P_CTL].revents & POLLIN) on_ctl(lfd);
		if (pfd[P_INOTIFY].revents & POLLIN) {
			char ib[4096] __attribute__((aligned(__alignof__(struct inotify_event))));
			ssize_t n = read(ifd, ib, sizeof ib);
			for (char *q = ib; n > 0 && q < ib + n;) {
				struct inotify_event *e = (struct inotify_event *)q;
				if (e->len && !strncmp(e->name, "event", 5)) open_dev(atoi(e->name + 5));
				q += sizeof *e + e->len;
			}
		}
		for (int i = ndev - 1; i >= 0; i--) {
			short re = pfd[P_DEV0 + i].revents;
			if (!re) continue;
			if (re & (POLLERR | POLLHUP | POLLNVAL)) { close_dev(i); continue; }
			struct input_event ev[64];
			ssize_t n;
			while ((n = read(devs[i].fd, ev, sizeof ev)) > 0)
				for (size_t j = 0; j < n / sizeof *ev; j++)
					if (ev[j].type == EV_KEY) {
						if (devs[i].grabbed) inj_forward(ev[j].code, ev[j].value);
						on_key(ev[j].code, ev[j].value);
					}
			if (n < 0 && errno != EAGAIN) close_dev(i);
		}
	}
	unlink(ctl_path);
	return quit ? 0 : 1;
}
