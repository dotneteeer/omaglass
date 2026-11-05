import subprocess
from gi.repository import GObject, Nautilus


class OpenVSCode(GObject.GObject, Nautilus.MenuProvider):
    def _open(self, _item, paths):
        subprocess.Popen(["code", *paths], start_new_session=True)

    def _item(self, name, paths):
        item = Nautilus.MenuItem(name=name, label="Open with VS Code")
        item.connect("activate", self._open, paths)
        return [item]

    def get_background_items(self, current_folder):
        return self._item("OpenVSCode::bg", [current_folder.get_location().get_path()])

    def get_file_items(self, files):
        paths = [f.get_location().get_path() for f in files]
        return self._item("OpenVSCode::sel", paths) if all(paths) else []
