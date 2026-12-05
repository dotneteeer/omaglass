// LD_PRELOAD for xdg-desktop-portal-gtk (GTK3 file chooser):
//  - preview comes from the freedesktop thumbnail cache instead of decoding
//    the full file on every click; big files without a thumbnail are skipped
//  - Space opens the file in sushi (GNOME Files quick look)
#define _GNU_SOURCE
#include <dlfcn.h>
#include <sys/stat.h>
#include <gtk/gtk.h>

#define BIG (2 * 1024 * 1024)

GdkPixbuf *gdk_pixbuf_new_from_file_at_size(const char *file, int w, int h, GError **err) {
  static GdkPixbuf *(*real)(const char *, int, int, GError **);
  if (!real) real = dlsym(RTLD_NEXT, "gdk_pixbuf_new_from_file_at_size");

  char *uri = g_filename_to_uri(file, NULL, NULL);
  if (uri) {
    char *md5 = g_compute_checksum_for_string(G_CHECKSUM_MD5, uri, -1);
    char *name = g_strconcat(md5, ".png", NULL);
    const char *dirs[] = {"normal", "large", "x-large", "xx-large"};
    GdkPixbuf *pb = NULL;
    for (int i = 0; i < 4 && !pb; i++) {
      char *p = g_build_filename(g_get_user_cache_dir(), "thumbnails", dirs[i], name, NULL);
      if (g_file_test(p, G_FILE_TEST_EXISTS)) pb = real(p, w, h, NULL);
      g_free(p);
    }
    g_free(name); g_free(md5); g_free(uri);
    if (pb) return pb;
  }

  struct stat st;
  if (stat(file, &st) == 0 && st.st_size > BIG) {
    g_set_error_literal(err, GDK_PIXBUF_ERROR, GDK_PIXBUF_ERROR_FAILED, "skipped");
    return NULL;
  }
  return real(file, w, h, err);
}

static gboolean on_key(GtkWidget *win, GdkEventKey *e, gpointer _) {
  if (e->keyval != GDK_KEY_space || (e->state & gtk_accelerator_get_default_mod_mask()))
    return FALSE;
  if (GTK_IS_EDITABLE(gtk_window_get_focus(GTK_WINDOW(win)))) return FALSE;
  char *uri = gtk_file_chooser_get_preview_uri(GTK_FILE_CHOOSER(win));
  if (!uri) uri = gtk_file_chooser_get_uri(GTK_FILE_CHOOSER(win));
  if (!uri) return FALSE;
  GDBusConnection *bus = g_bus_get_sync(G_BUS_TYPE_SESSION, NULL, NULL);
  if (bus)
    g_dbus_connection_call(bus, "org.gnome.NautilusPreviewer", "/org/gnome/NautilusPreviewer",
                           "org.gnome.NautilusPreviewer2", "ShowFile",
                           g_variant_new("(ssbs)", uri, "", TRUE, ""),
                           NULL, G_DBUS_CALL_FLAGS_NONE, -1, NULL, NULL, NULL);
  g_free(uri);
  return TRUE;
}

void gtk_file_chooser_set_preview_widget(GtkFileChooser *fc, GtkWidget *w) {
  static void (*real)(GtkFileChooser *, GtkWidget *);
  if (!real) real = dlsym(RTLD_NEXT, "gtk_file_chooser_set_preview_widget");
  real(fc, w);
  if (GTK_IS_WINDOW(fc)) g_signal_connect(fc, "key-press-event", G_CALLBACK(on_key), NULL);
}
