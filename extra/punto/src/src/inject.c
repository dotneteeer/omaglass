/* Virtual keyboard via /dev/uinput. */
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <linux/uinput.h>
#include "punto.h"

#define VKBD_NAME "punto-virtual-keyboard"

static int ufd = -1;

/* Keys currently held down on the virtual keyboard (forwarded or injected). */
static unsigned char vdn[0x300];

int inj_init(void)
{
	ufd = open("/dev/uinput", O_WRONLY | O_NONBLOCK | O_CLOEXEC);
	if (ufd < 0) return -1;
	ioctl(ufd, UI_SET_EVBIT, EV_KEY);
	ioctl(ufd, UI_SET_EVBIT, EV_SYN);
	/* Every real key, so grabbed keyboards can be forwarded whole (skip BTN_* 0x100-0x15f). */
	for (int k = 1; k < 0x100; k++) ioctl(ufd, UI_SET_KEYBIT, k);
	for (int k = 0x160; k < 0x300; k++) ioctl(ufd, UI_SET_KEYBIT, k);
	ioctl(ufd, UI_SET_KEYBIT, KEY_LEFTSHIFT);
	struct uinput_setup us = { .id = { .bustype = BUS_VIRTUAL, .vendor = 0x7075, .product = 0x6e74 } };
	snprintf(us.name, sizeof us.name, VKBD_NAME);
	if (ioctl(ufd, UI_DEV_SETUP, &us) < 0 || ioctl(ufd, UI_DEV_CREATE) < 0) {
		close(ufd);
		ufd = -1;
		return -1;
	}
	return 0;
}

static void emit(int type, int code, int val)
{
	struct input_event ev = { .type = type, .code = code, .value = val };
	if (write(ufd, &ev, sizeof ev) < 0) {}
}

static void pause_us(int us)
{
	if (us <= 0) return;
	struct timespec ts = { 0, us * 1000L };
	nanosleep(&ts, NULL);
}

static int shift_down;

static int shift_mine;   /* we pressed LEFTSHIFT ourselves */

static void set_shift(int on)
{
	if (on == shift_down) return;
	if (on && !vdn[KEY_LEFTSHIFT]) {
		emit(EV_KEY, KEY_LEFTSHIFT, 1);
		emit(EV_SYN, SYN_REPORT, 0);
		vdn[KEY_LEFTSHIFT] = shift_mine = 1;
	} else if (!on && shift_mine) {
		emit(EV_KEY, KEY_LEFTSHIFT, 0);
		emit(EV_SYN, SYN_REPORT, 0);
		vdn[KEY_LEFTSHIFT] = shift_mine = 0;
	}
	shift_down = on;
	pause_us(cfg.key_delay_us);
}

/* Pass a physical key event through (grabbed keyboards). */
void inj_forward(int code, int val)
{
	if (ufd < 0 || code <= 0 || code >= (int)sizeof vdn) return;
	if (val == 1 && !vdn[code]) vdn[code] = 1;
	else if (val == 0 && vdn[code]) vdn[code] = 0;
	else return;
	emit(EV_KEY, code, val);
	emit(EV_SYN, SYN_REPORT, 0);
}

void inj_key(int code, int shift)
{
	if (ufd < 0) return;
	set_shift(shift);
	if (vdn[code]) {   /* the user still holds it: let go first, or the press is a no-op */
		emit(EV_KEY, code, 0);
		emit(EV_SYN, SYN_REPORT, 0);
		vdn[code] = 0;
	}
	emit(EV_KEY, code, 1);
	emit(EV_SYN, SYN_REPORT, 0);
	emit(EV_KEY, code, 0);
	emit(EV_SYN, SYN_REPORT, 0);
	pause_us(cfg.key_delay_us);
}

static void done(void) { set_shift(0); }

void inj_backspace(int n)
{
	while (n-- > 0) inj_key(KEY_BACKSPACE, 0);
}

void inj_replay(const struct key *w, int n)
{
	for (int i = 0; i < n; i++) inj_key(w[i].code, w[i].shift);
	done();
}

/* Find how to type cp: preferred layout first. Returns layout or -1. */
static int plan_cp(uint32_t cp, int pref, int *code, int *shift)
{
	if (cp == '\n') { *code = KEY_ENTER; *shift = 0; return pref; }
	if (cp == '\t') { *code = KEY_TAB; *shift = 0; return pref; }
	if (layout_find(pref, cp, code, shift)) return pref;
	if (layout_find(OTHER(pref), cp, code, shift)) return OTHER(pref);
	return -1;
}

int inj_text_ok(const char *s)
{
	uint32_t cp;
	size_t k;
	int code, sh;
	for (; *s && (k = utf8_decode(s, &cp)); s += k)
		if (plan_cp(cp, L_EN, &code, &sh) < 0) return 0;
	return 1;
}

/* Type UTF-8 text, switching layout per run. Updates *cur_lay. */
int inj_text(const char *s, int pref, int *cur_lay)
{
	uint32_t cp;
	size_t k;
	if (ufd < 0 || !inj_text_ok(s)) return -1;
	for (; *s && (k = utf8_decode(s, &cp)); s += k) {
		int code, sh;
		/* Neutral chars (space, digits) stay in whatever layout is active. */
		int lay = plan_cp(cp, *cur_lay, &code, &sh);
		if (cp_is_lat(cp) || cp_is_cyr(cp)) lay = plan_cp(cp, pref, &code, &sh);
		if (lay != *cur_lay) {
			done();
			if (hypr_switch(lay) < 0) return -1;
			*cur_lay = lay;
		}
		inj_key(code, sh);
	}
	done();
	return 0;
}
