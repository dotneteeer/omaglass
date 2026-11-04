import subprocess
from gi.repository import GObject, Nautilus


class OpenClaude(GObject.GObject, Nautilus.MenuProvider):
    def _open(self, _item, path):
        subprocess.Popen(
            ["xdg-terminal-exec", f"--dir={path}", "claude", "--dangerously-skip-permissions"],
            start_new_session=True,
        )

    def _item(self, name, path):
        item = Nautilus.MenuItem(name=name, label="Open with Claude")
        item.connect("activate", self._open, path)
        return [item]

    def get_background_items(self, current_folder):
        return self._item("OpenClaude::bg", current_folder.get_location().get_path())

    def get_file_items(self, files):
        if len(files) == 1 and files[0].is_directory():
            return self._item("OpenClaude::dir", files[0].get_location().get_path())
        return []
