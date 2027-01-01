#!/bin/bash
# Installs or updates lazyNotch:  curl -fsSL https://harshaannihal.github.io/lazynotch/install.sh | bash
# It downloads one zip from GitHub, checks it, and puts the app in /Applications. Nothing about you is sent anywhere.
# Testing only: LAZYNOTCH_INSTALL_DIR installs into another folder (the installed app is then not quit or opened) and
# LAZYNOTCH_SOURCE_DIR reads the zip from a local folder. Neither one skips any check of the download.
set -u

# Written by scripts/release.sh. Empty until the first release.
VERSION="0.36.0"
SHA256="5307ce70fcf49132827964af8f0bdf1b6da746add2f571708244bd99db285b9a"
URL="https://github.com/harshaanNihal/lazynotch/releases/download/v0.36.0/lazynotch-0.36.0.zip"

# The certificate every lazyNotch release is signed with.
CERT_SHA1="dc51561ee4ef4028da747f723a5673deaebb0fe7"

say() { printf '%s\n' "$*"; }
fail() { printf 'lazyNotch was not installed: %s\n' "$*" >&2; exit 1; }

is_real_install() { [ -z "${LAZYNOTCH_INSTALL_DIR:-}" ]; }
has_python() { xcode-select -p >/dev/null 2>&1 && /usr/bin/python3 -c pass >/dev/null 2>&1; }
# Only the copy being replaced counts, not a test build running from another folder.
is_running() { pgrep -f -U "$(id -u)" "^$target/Contents/MacOS/" >/dev/null 2>&1; }
ask_quit() {
  osascript -e 'ignoring application responses' -e 'tell application id "com.lazynotch.app" to quit' \
    -e 'end ignoring' >/dev/null 2>&1
}
# The app finds the Claude folder itself, so a one-off CLAUDE_CONFIG_DIR is not passed on.
open_app() { (unset CLAUDE_CONFIG_DIR; open -a "$target"); }

# PlistBuddy reports a missing file on stdout, where it would be read as a version.
app_version() {
  [ -f "$1/Contents/Info.plist" ] &&
    /usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$1/Contents/Info.plist" 2>/dev/null
}
signed_by_us() {
  codesign --verify --deep --strict \
    -R="identifier \"com.lazynotch.app\" and certificate leaf = H\"$CERT_SHA1\"" "$1" >/dev/null 2>&1
}

check_mac() {
  local os
  os="$(sw_vers -productVersion)"
  [ "${os%%.*}" -ge 15 ] 2>/dev/null || fail "it needs macOS 15 or later, and this Mac has $os. Update macOS in System Settings."
  [ "$(sysctl -n hw.optional.arm64 2>/dev/null)" = 1 ] || fail "it needs a Mac with Apple silicon. Intel Macs are not supported."
  has_python || fail "Apple's Command Line Tools are missing, and lazyNotch needs their python3.
Run  xcode-select --install  , wait for it to finish, then run this command again."
  [ -d "$dir" ] && [ -w "$dir" ] || fail "you cannot write to $dir. Sign in as an administrator of this Mac and try again."
}

# One install at a time. The lock folder holds a file named after the owner's process id, so a lock left by a dead
# run is taken over, and rmdir cannot remove a lock that a live run has just made.
take_lock() {
  local holder busy="another install is running. If there is none, delete $dir/.lazyNotch-lock and try again."
  lock="$dir/.lazyNotch-lock"
  if ! mkdir "$lock" 2>/dev/null; then
    for holder in $(ls "$lock" 2>/dev/null); do
      ps -p "$holder" >/dev/null 2>&1 && fail "$busy"
      rm -f "${lock:?}/${holder:?}"
    done
    rmdir "$lock" 2>/dev/null
    mkdir "$lock" 2>/dev/null || fail "$busy"
  fi
  : >"$lock/$$" && [ "$(ls "$lock")" = "$$" ] || fail "$busy"
}

# What a killed run left behind. Only called while holding the lock, so no running install owns these.
recover() {
  local left
  for left in "$dir"/.lazyNotch-old-*; do
    [ -e "$left" ] || continue
    if [ -e "$target" ]; then
      rm -rf "${left:?}"
    else
      mv "$left" "$target" || fail "your previous lazyNotch is at $left. Rename it to $target."
      say "Put back the lazyNotch that an interrupted install had moved aside."
    fi
  done
  rm -rf "${dir:?}"/.lazyNotch-new-*
}

download() {
  local zip="$1"
  case "$URL" in
    "https://github.com/harshaanNihal/lazynotch/releases/download/v$VERSION/"*.zip) ;;
    *) fail "the download address in this script is wrong." ;;
  esac
  if [ -n "${LAZYNOTCH_SOURCE_DIR:-}" ]; then
    cp "$LAZYNOTCH_SOURCE_DIR/${URL##*/}" "$zip" || fail "${URL##*/} is not in $LAZYNOTCH_SOURCE_DIR."
  else
    curl -fsSL --proto '=https' --proto-redir '=https' --retry 2 -o "$zip" "$URL" ||
      fail "the download failed. Check your internet connection and run this command again."
  fi
}

# Runs on every exit, Ctrl-C included. If the old app was moved aside and the new one is not in place, put it back.
cleanup() {
  trap '' INT TERM HUP
  if [ -n "$old" ] && [ -e "$old" ]; then
    if [ -e "$target" ]; then
      rm -rf "$old" || say "An old copy is left at $old. You can delete it."
    elif mv "$old" "$target"; then
      say "Your previous lazyNotch is back in place." >&2
    else
      say "Your previous lazyNotch is at $old. Rename it to $target." >&2
    fi
  fi
  if [ "$reopen" = 1 ] && [ -d "$target" ]; then open_app; fi
  [ -n "$staged" ] && rm -rf "$staged"
  [ -n "$tmp" ] && rm -rf "$tmp"
  if [ -n "$lock" ]; then
    rm -f "${lock:?}/$$"
    rmdir "$lock" 2>/dev/null
  fi
  return 0
}

main() {
  PATH=/usr/bin:/bin:/usr/sbin:/sbin
  [ -n "$VERSION" ] && [ -n "$SHA256" ] && [ -n "$URL" ] ||
    fail "there is no release to download yet. You can build it yourself: https://github.com/harshaanNihal/lazynotch"

  dir="${LAZYNOTCH_INSTALL_DIR:-/Applications}"
  target="$dir/lazyNotch.app"
  tmp="" staged="" old="" lock="" reopen=0
  check_mac

  trap cleanup EXIT
  trap 'exit 130' INT TERM HUP
  take_lock
  recover

  local have
  have="$(app_version "$target")"
  if [ "$have" != "$VERSION" ] &&
    [ "$(printf '%s\n%s\n' "$have" "$VERSION" | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1)" = "$have" ]; then
    fail "a newer lazyNotch ($have) is already in $dir. Nothing was changed."
  fi
  if signed_by_us "$target"; then
    if [ "$have" = "$VERSION" ]; then
      say "lazyNotch $have is already up to date."
      return 0
    fi
  elif [ -e "$target" ]; then
    say "Replacing a copy of lazyNotch from another source (not signed by this project's release certificate)."
  fi

  tmp="$(mktemp -d "${TMPDIR:-/tmp}/lazynotch.XXXXXX")" || fail "could not make a temporary folder."

  say "Downloading lazyNotch $VERSION..."
  download "$tmp/lazyNotch.zip"
  [ "$(shasum -a 256 "$tmp/lazyNotch.zip" | cut -d ' ' -f 1)" = "$SHA256" ] ||
    fail "the download does not match its checksum. Run this command again in a few minutes."
  ditto -x -k "$tmp/lazyNotch.zip" "$tmp/unpacked" || fail "the download could not be unpacked."
  local new="$tmp/unpacked/lazyNotch.app"
  signed_by_us "$new" || fail "the app's signature is not lazyNotch's. Please report this:
https://github.com/harshaanNihal/lazynotch/security/advisories/new"
  [ "$(app_version "$new")" = "$VERSION" ] || fail "the download holds a different version than $VERSION."

  # Copy next to the target first, so that the swap below is two renames on one volume.
  staged="$dir/.lazyNotch-new-$$"
  ditto "$new" "$staged" || fail "could not copy the app into $dir. Is the disk full?"

  if is_real_install && is_running; then
    say "Quitting lazyNotch..."
    ask_quit
    local tries=0
    while is_running; do
      tries=$((tries + 1))
      [ "$tries" -le 20 ] || fail "lazyNotch did not quit. Quit it yourself, then run this command again."
      sleep 0.5
    done
    reopen=1
  fi

  signed_by_us "$staged" || fail "the copy made in $dir failed the signature check. Run this command again."

  if [ -e "$target" ]; then
    old="$dir/.lazyNotch-old-$$"
    mv "$target" "$old" || fail "could not move the old app aside. If macOS asked about App Management, allow it and run this again."
  fi
  mv "$staged" "$target" || fail "could not put the new app in $dir."

  reopen=0
  say "Installed lazyNotch $VERSION in $dir."
  if is_real_install; then
    open_app || say "Open lazyNotch from your Applications folder."
    say "Look at the notch at the top of your screen. Run the same command again to update."
  fi
}

main "$@"
