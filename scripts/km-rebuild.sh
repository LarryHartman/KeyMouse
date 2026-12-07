#!/bin/bash
# Run with sudo from ANY profile on a Mac that has the KeyMouse build tree.
# Pulls the latest code, rebuilds, reinstalls the app, and restarts the
# background client in every profile. No need to open the other profile's
# Terminal.
REPO=$(ls -d /Users/*/Claude/keymouse 2>/dev/null | head -1)
[ -d "$REPO/build" ] || { echo "No build tree found under /Users/*/Claude/keymouse"; exit 1; }
OWNER=$(stat -f%Su "$REPO")
echo "==> Rebuilding $REPO as $OWNER (takes a few minutes)"
sudo -u "$OWNER" -H zsh -lic "cd '$REPO' && git pull && cmake --build build && bash scripts/macos-deploy.sh" 2>&1 | grep -vE "compdef|^\[[0-9]+/[0-9]+\] (Building|Automatic|Linking)" | tail -25
[ "${PIPESTATUS[0]}" = "0" ] || { echo "!! build or deploy failed; paste the lines above"; exit 1; }
for plist in /Users/*/Library/LaunchAgents/org.deskflow.keymouse.plist; do
  [ -f "$plist" ] || continue
  u=$(echo "$plist" | cut -d/ -f3); uid=$(id -u "$u")
  launchctl kickstart -k "gui/$uid/org.deskflow.keymouse" 2>/dev/null && echo "restarted client: $u"
done
echo "==> Done. binary: $(ls -l /Applications/Deskflow.app/Contents/MacOS/deskflow-core | awk '{print $6,$7,$8}')"
echo "    The app was re-signed: re-approve Accessibility and Input Monitoring in EACH profile if the mouse does not cross."
