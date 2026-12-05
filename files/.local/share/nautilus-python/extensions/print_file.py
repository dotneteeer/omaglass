import subprocess
from gi.repository import GObject, Nautilus


class PrintFile(GObject.GObject, Nautilus.MenuProvider):
    def _print(self, _item, paths):
        subprocess.Popen(["print-file", *paths], start_new_session=True)

    def get_file_items(self, files):
        paths = [f.get_location().get_path() for f in files if not f.is_directory()]
        if not paths or len(paths) != len(files) or None in paths:
            return []
        item = Nautilus.MenuItem(name="PrintFile::print", label="Print…")
        item.connect("activate", self._print, paths)
        return [item]
