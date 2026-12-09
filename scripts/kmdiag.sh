#!/bin/bash
# KeyMouse one-shot diagnostic. Run with sudo from ANY profile on a Mac; it
# reports on EVERY profile on that Mac, so there is no need to open Terminal
# in the other profile.
#
#   curl -fsSL https://raw.githubusercontent.com/LarryHartman/KeyMouse/v1/scripts/kmdiag.sh | sudo bash | pbcopy
#
# Read-only: it changes nothing.

echo "===== KeyMouse diag: $(scutil --get LocalHostName 2>/dev/null) $(date '+%Y-%m-%d %H:%M:%S') ====="
echo "macOS $(sw_vers -productVersion)   on-screen profile: $(stat -f%Su /dev/console)"
echo "binary: $(ls -l /Applications/Deskflow.app/Contents/MacOS/deskflow-core 2>/dev/null | awk '{print $6,$7,$8}')"

echo; echo "== deskflow processes (all profiles)"
ps -axo user,pid,lstart,command | grep "[d]eskflow" | sed 's#/Applications/Deskflow.app/Contents/MacOS/##'

echo; echo "== connections on port 24800 (owner pid state)"
lsof -nP -iTCP:24800 2>/dev/null | awk 'NR>1{print $3, $2, $9, $10}'

echo; echo "== network"
ifconfig | awk '/^[a-z]/{i=$1} /inet 192\.168|inet 10\./{print i, $2}'
SERVER_IP=""
for d in /Users/*/Library/Deskflow; do
  ip=$(grep -E "^remoteHost=" "$d/Deskflow.conf" 2>/dev/null | head -1 | cut -d= -f2)
  [ -n "$ip" ] && SERVER_IP="$ip"
done
if [ -n "$SERVER_IP" ]; then
  echo "role: client of $SERVER_IP"
  echo "route to server: $(route -n get "$SERVER_IP" 2>/dev/null | awk '/interface/{print $2}')"
  for src in $(ifconfig | awk '/inet 192\.168/{print $2}'); do
    r=$(ping -c 3 -t 3 -S "$src" "$SERVER_IP" 2>/dev/null | tail -1)
    echo "ping from $src: ${r:-NO REPLY}"
  done
  if nc -z -G 3 "$SERVER_IP" 24800 >/dev/null 2>&1; then echo "port 24800 on server: reachable"; else echo "port 24800 on server: NOT reachable"; fi
else
  echo "role: server"
fi

echo; echo "== secure input (blocks the keyboard on a server)"
si=$(ioreg -l -w 0 | grep -oE '"kCGSSession(UserNameKey|OnConsoleKey|SecureInputPID)"=[^,}]*' | sort -u | tr '\n' ' ')
echo "${si:-none}"
for p in $(ioreg -l -w 0 | grep -o 'SecureInputPID"=[0-9]*' | cut -d= -f2 | sort -u); do
  echo "held by pid $p: $(ps -p "$p" -o user=,comm=)"
done

for d in /Users/*/Library/Deskflow; do
  u=$(echo "$d" | cut -d/ -f3)
  echo; echo "=================== profile: $u ==================="
  grep -E "^(computerName|remoteHost|tlsEnabled)=" "$d/Deskflow.conf" 2>/dev/null
  echo "agents: $(ls /Users/$u/Library/LaunchAgents 2>/dev/null | grep -i deskflow | tr '\n' ' ')"
  [ -f "$d/netwatch.state" ] && echo "netwatch state: $(cat "$d/netwatch.state")"
  if [ -f "$d/deskflow-server.conf" ]; then
    echo "-- server layout:"; sed -n '/section: links/,/^end/p' "$d/deskflow-server.conf" | tr -s '\t' ' '
  fi
  if [ -f "$d/keymouse-netwatch.log" ]; then
    echo "-- netwatch log (last 14):"; tail -14 "$d/keymouse-netwatch.log"
  fi
  for f in "$d"/keymouse-client.log "$d"/deskflow.log; do
    if [ -f "$f" ]; then
      echo "-- $(basename "$f"), modified $(stat -f '%Sm' -t '%m-%d %H:%M' "$f") (last 45):"
      tail -45 "$f"
    fi
  done
  c=$(ls -t /Users/$u/Library/Logs/DiagnosticReports 2>/dev/null | grep -i deskflow | head -3 | tr '\n' ' ')
  echo "-- crash reports: ${c:-none}"
  nf=$(ls -t /Users/$u/Library/Logs/DiagnosticReports/deskflow-core-*.ips 2>/dev/null | head -1)
  if [ -n "$nf" ]; then
    echo "-- newest crash, top frames:"
    tail -n +2 "$nf" | python3 -c '
import json,sys
try:
    d=json.load(sys.stdin); t=d["threads"][d.get("faultingThread",0)]
    print("  ", d.get("exception",{}).get("type"), d.get("exception",{}).get("signal"))
    for fr in t["frames"][:10]: print("  ", d["usedImages"][fr["imageIndex"]].get("name","?"), fr.get("symbol","?"))
except Exception as e: print("   (could not parse:", e, ")")
'
  fi
done
echo; echo "===== end ====="
echo "KeyMouse diag copied to the clipboard if you piped to pbcopy. Paste it into the chat." >&2
