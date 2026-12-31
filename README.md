# Skydive macOS Auto Approve

Use Skydive the way you choose. When automatic approval is enabled, this tiny menu-bar helper presses Skydive's configured approval button so unattended workflows can continue without someone waiting to click it.

The repository is source-only. Read the 168-line helper, build it yourself, and grant Accessibility only to your own build.

## Build and run

Requires macOS and Apple's command-line developer tools.

```sh
git clone https://github.com/Crelic1/skydive-macos-auto-approve.git
cd skydive-macos-auto-approve

app="$HOME/Applications/Skydive Auto Approve.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
clang -fobjc-arc -O2 -Wall \
  -framework Cocoa -framework ApplicationServices \
  SkydiveApprover.m -o "$app/Contents/MacOS/SkydiveApprover"
cp Info.plist "$app/Contents/Info.plist"
cp Config.plist "$app/Contents/Resources/Config.plist"
codesign --force --sign - "$app"
open "$app" --args --enable
```

Enable both entries in **System Settings → Privacy & Security → Accessibility**.

![Skydive and Skydive Auto Approve enabled in Accessibility](assets/accessibility.webp)

`SA ✓` in the menu bar means automatic approval is enabled. Use the menu to disable it or quit at any time. The helper does not install a login item or modify Skydive.

## Change what matches

All matching behavior lives in `Config.plist`. It currently requires Skydive's bundle identifier and the exact enabled button attributes observed on macOS, including the help text `Send approval for this action immediately` and action `AXPress`.

![The tracked Config.plist](assets/config.webp)

If a Skydive update changes the dialog, edit `Config.plist` and rebuild. macOS may ask you to remove and re-add the rebuilt app in Accessibility settings because a local ad-hoc signature changes with the binary.
