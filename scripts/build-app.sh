#!/bin/zsh
# Builds "build/Task Tracker.app". Options: --debug, --install (copies it to /Applications).
set -euo pipefail
cd "${0:A:h}/.."
config=release
install=false
for arg in "$@"; do
  case $arg in
    --debug) config=debug ;;
    --install) install=true ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

swift build -c $config --product TaskTracker
app="build/Task Tracker.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c $config --show-bin-path)/TaskTracker" "$app/Contents/MacOS/TaskTracker"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/Anybody.ttf Resources/Anybody-OFL.txt "$app/Contents/Resources/"
if [[ ! -f build/BoardIcon.icns ]]; then
  swift scripts/make-icon.swift build/BoardIcon.iconset
  iconutil -c icns build/BoardIcon.iconset -o build/BoardIcon.icns
fi
cp build/BoardIcon.icns "$app/Contents/Resources/"

# A stable signature keeps macOS permissions across rebuilds.
identity=$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')
codesign --force --sign "${identity:--}" "$app"
echo "Built $app"

if $install; then
  osascript -e 'if application id "local.tasktracker" is running then tell application id "local.tasktracker" to quit' || true
  sleep 1
  rm -rf "/Applications/Task Tracker.app"
  ditto "$app" "/Applications/Task Tracker.app"
  # Tells macOS to pick up a changed icon.
  touch "/Applications/Task Tracker.app"
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "/Applications/Task Tracker.app"
  echo "Installed to /Applications"
fi
