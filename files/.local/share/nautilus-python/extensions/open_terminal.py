import subprocess
from gi.repository import GObject, Nautilus


class OpenTerminal(GObject.GObject, Nautilus.MenuProvider):
    def _open(self, _item, path):
        subprocess.Popen(["xdg-terminal-exec", f"--dir={path}"], start_new_session=True)

    def _item(self, name, path):
        item = Nautilus.MenuItem(name=name, label="Open in Terminal")
        item.connect("activate", self._open, path)
        return [item]

    def get_background_items(self, current_folder):
        return self._item("OpenTerminal::bg", current_folder.get_location().get_path())

    def get_file_items(self, files):
        if len(files) == 1 and files[0].is_directory():
            return self._item("OpenTerminal::dir", files[0].get_location().get_path())
        return []
