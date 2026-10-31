/* Small helpers shared by the daemon, the CLI and the tests. */
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/wait.h>
#include <unistd.h>
#include "punto.h"

int g_debug;

void dbg(const char *fmt, ...)
{
	if (!g_debug) return;
	va_list ap;
	va_start(ap, fmt);
	fputs("punto: ", stderr);
	vfprintf(stderr, fmt, ap);
	fputc('\n', stderr);
	va_end(ap);
}

static const char *home_sub(const char *env, const char *fallback, const char *leaf, char *buf, size_t n)
{
	const char *base = getenv(env);
	if (base && *base) snprintf(buf, n, "%s/%s", base, leaf);
	else snprintf(buf, n, "%s/%s/%s", getenv("HOME") ? getenv("HOME") : "", fallback, leaf);
	return buf;
}

const char *data_dir(void)
{
	static char buf[512];
	if (getenv("PUNTO_DATA")) return getenv("PUNTO_DATA");
	return home_sub("XDG_DATA_HOME", ".local/share", "punto", buf, sizeof buf);
}

const char *config_path(void)
{
	static char buf[512];
	return home_sub("XDG_CONFIG_HOME", ".config", "punto/config", buf, sizeof buf);
}

void spawn_detached(char *const argv[])
{
	pid_t pid = fork();
	if (pid == 0) {
		if (fork() == 0) {
			execvp(argv[0], argv);
			_exit(127);
		}
		_exit(0);
	}
	if (pid > 0) waitpid(pid, NULL, 0);
}
