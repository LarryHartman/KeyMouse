#!/bin/bash
# Run with sudo from any profile. Updates the network watcher for EVERY
# profile on this Mac: installs the current watcher script and makes it
# re-check the wired link every 30 seconds (not only on plug/unplug), so a
# dock whose Ethernet stops passing traffic is abandoned for Wi-Fi.
LABEL="org.deskflow.keymouse.netwatch"
DEST="/Applications/Deskflow.app/Contents/Resources/keymouse-netwatch.sh"
curl -fsSL "https://raw.githubusercontent.com/LarryHartman/KeyMouse/v1/scripts/keymouse-netwatch.sh" -o "$DEST.new" && mv "$DEST.new" "$DEST" && chmod 755 "$DEST" || { echo "could not download watcher"; exit 1; }
for plist in /Users/*/Library/LaunchAgents/$LABEL.plist; do
  [ -f "$plist" ] || continue
  u=$(echo "$plist" | cut -d/ -f3); uid=$(id -u "$u")
  /usr/libexec/PlistBuddy -c "Delete :StartInterval" "$plist" 2>/dev/null
  /usr/libexec/PlistBuddy -c "Add :StartInterval integer 30" "$plist"
  chown "$u" "$plist"
  launchctl bootout "gui/$uid/$LABEL" 2>/dev/null
  sleep 1
  if launchctl bootstrap "gui/$uid" "$plist" 2>/dev/null; then echo "updated and reloaded: $u"; else echo "updated: $u (takes effect at that profile's next login)"; fi
done
