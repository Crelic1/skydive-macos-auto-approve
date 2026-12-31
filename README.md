# Skydive macOS Auto Approve

A tiny, source-only menu-bar helper that presses Skydive's approval button when enabled.

## Build

Run these commands from this repository:

```sh
app="$HOME/Applications/Skydive Auto Approve.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
clang -fobjc-arc -O2 -Wall -framework Cocoa -framework ApplicationServices SkydiveApprover.m -o "$app/Contents/MacOS/SkydiveApprover"
cp Info.plist "$app/Contents/Info.plist"
cp Config.plist "$app/Contents/Resources/Config.plist"
codesign --force --sign - "$app"
open "$app" --args --enable
```

Enable **Skydive Auto Approve** in **System Settings → Privacy & Security → Accessibility**.

`SA ✓` in the menu bar means automatic approval is enabled. Use the menu to disable it or quit.

If a Skydive update changes its dialog, edit `Config.plist` and rebuild. macOS may require you to remove and re-add the rebuilt app in Accessibility settings.
