#!/bin/bash
# user.lock is a clone of omarchy.lock that only restyles LockView.qml.
# Keep the authentication logic (Service.qml) identical to upstream after every update,
# so security fixes in Omarchy's lock are never lost to the clone.
src=/usr/share/omarchy/shell/plugins/lock/Service.qml
dst=~/.config/omarchy/plugins/user.lock/Service.qml
[[ -f $src && -d ${dst%/*} ]] || exit 0
cmp -s "$src" "$dst" || { cp "$src" "$dst" && omarchy restart shell; }
