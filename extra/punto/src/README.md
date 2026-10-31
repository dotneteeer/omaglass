# Punto Switcher for Omarchy / Hyprland

Types `ghbdtn` → gets `привет`. A tiny daemon that watches what you type, notices when a word
came out in the wrong keyboard layout (us ↔ ru), erases it, switches the layout and retypes it.
It's a native Wayland/Hyprland take on Yandex's Punto Switcher.

**Footprint:** one 60 KB C binary with no runtime dependencies. It uses ~120 KB of private memory,
plus 1.3 MB of dictionaries that are memory-mapped and read-only. Idle CPU is 0%: it sleeps in `poll()`,
and the kernel filters out mouse motion before it reaches the daemon.

## Features

| | |
|---|---|
| Auto-switch | Wrong-layout words are fixed when you press Space, or mid-word after 3–4 "impossible" letters (re-checked at Space). |
| `Pause` | Convert the last word to the other layout. Right after an auto-switch, it **undoes** it. |
| `Shift+Pause` | Convert the selected text (`ghbdtn? rfr ltkf&` → `привет, как дела?`). |
| `Alt+Pause` | Swap case of the selection (`пРИВЕТ` → `Привет`). |
| `Alt+Scroll_Lock` | Transliterate the selection (`Щука` ↔ `Shchuka`). |
| Two capitals | `ПРивет` → `Привет`. |
| Lone letters | `z nt,z k.,k.` → `я тебя люблю`. |
| Per-app off | Disabled in password managers by default; configurable by window class. |
| Autoreplace | Optional `abbr => expansion` list. |
| `punto toggle` | Turn auto-switching on/off (notification shown). |

Detection uses 50k-word frequency dictionaries for each language, plus key-trigram statistics for
words not in the dictionaries. On held-out rare words: ~0.2% of correctly typed words are wrongly
switched, and ~93% of wrong-layout words get fixed. Common words do better, since they are in the dictionaries.

## Install

```sh
./install.sh
```

This builds the binary, downloads the word lists, runs the tests and installs to `~/.local`. It then:
- adds you to the `input` group and allows that group to use `/dev/uinput` (asks for sudo once),
- appends the four key bindings to `~/.config/hypr/bindings.lua`,
- enables the `punto` systemd user service.

**Log out and back in once** afterwards so the group membership applies.

Requirements: `kb_layout` must contain `us` and `ru` (e.g. `kb_layout = "us,ru"`).

## Use

```sh
punto status             # state, layout, focused window
punto toggle             # auto-switch on/off
punto reload             # re-read ~/.config/punto/config
punto check ghbdtn       # what the detector thinks of a word
journalctl --user -u punto
```

Config: `~/.config/punto/config` (see `config.example`).
Exceptions (words never converted; edited by hand only, never auto-added): `~/.local/share/punto/exceptions`, one per line, in us-layout letters.

## How it works

- Reads key events from `/dev/input/event*` passively (no grab). Only the current word is kept in
  memory, and nothing is logged or written to disk.
- Words are stored as **keycode sequences**, so a typed word is looked up in both dictionaries
  directly, without converting it to text first.
- A correction is: N × Backspace through a uinput virtual keyboard, `switchxkblayout all <n>` over
  Hyprland's IPC socket, then the same physical keys replayed with their Shift state.
- Selection commands read the primary selection (`wl-paste --primary`) and type the result over it.
- Hotkeys are Hyprland binds that run `punto <command>`, which talks to the daemon over
  `$XDG_RUNTIME_DIR/punto.sock`.

## Notes and limits

- Being in the `input` group lets *any* program you run read keyboards. That is inherent to how
  every Linux key remapper or switcher works (keyd, kmonad, xneur).
- Detection runs on Space. Enter, Tab, arrows, clicks, focus changes and Ctrl/Alt/Super shortcuts
  reset the word, so a message is never edited after you send it.
- Selection commands use the *primary* selection (the last highlighted text).
- If an app drops synthetic keys, raise `key_delay_us`.

## Uninstall

```sh
./uninstall.sh           # keep config + udev rule
./uninstall.sh --purge   # also remove config, udev rule and input group membership
```

## Development

```sh
make && make test
punto daemon --debug --dry-run     # log decisions (lengths only) without typing anything
punto bench en < words.txt         # false-positive rate on a word list (--wrong for recall)
```
