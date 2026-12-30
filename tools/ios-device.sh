#!/usr/bin/env bash
# Builds one of Anurag's apps in release mode, signed for development, installs it on a connected
# iPhone, launches it with its console output captured, and pulls any crash report off the phone.
#
#   bash ios-device.sh stave artalosiphone
#
# Before running: plug the iPhone into the Mac with a cable, unlock it, tap Trust if asked, and turn on
# Settings > Privacy & Security > Developer Mode if iOS asks (the phone restarts once).
# The App Store / TestFlight copy of the app is removed first (a development build can't install over it).
# Everything lands in ~/ios-release/device/<app>/. The short report is also copied to the clipboard.
set -uo pipefail
APP="${1:-stave}"; DEVNAME="${2:-artalosiphone}"
TEAM="TWNT2B8W54"; OWNER="anuragstpl"
ROOT="$HOME/ios-release"; OUT="$ROOT/device/$APP"; repo="$ROOT/repos/$APP-app"
bold() { printf "\033[1m%s\033[0m\n" "$*"; }
ok()   { printf "  \033[32m✓\033[0m %s\n" "$*"; }
warn() { printf "  \033[33m!\033[0m %s\n" "$*"; }
die()  { printf "\n\033[31m✗ %s\033[0m\n" "$*"; exit 1; }
[ "$(uname)" = "Darwin" ] || die "Run this on the Mac."
rm -rf "$OUT"; mkdir -p "$OUT" "$ROOT/repos"
caffeinate -dimsu -w $$ &

# the same tools ios-release.sh sets up: Homebrew, Rust (cargo), xcodegen, node
for p in /opt/homebrew/bin/brew /usr/local/bin/brew; do [ -x "$p" ] && eval "$("$p" shellenv)" && break; done
[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"
export PATH="$HOME/.cargo/bin:$PATH"
command -v brew >/dev/null 2>&1 || die "Homebrew is needed (https://brew.sh)."
for tool in xcodegen node git; do command -v $tool >/dev/null 2>&1 || brew install $tool >/dev/null || die "brew install $tool failed"; done
if ! command -v cargo >/dev/null 2>&1; then
  warn "installing Rust"
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y >/dev/null || die "Rust install failed"
  . "$HOME/.cargo/env"
fi
rustup target add aarch64-apple-ios >/dev/null 2>&1
ok "$(cargo --version), node $(node -v)"

bold "1/5  Finding the iPhone \"$DEVNAME\""
xcrun devicectl list devices --json-output "$OUT/devices.json" > "$OUT/devices.txt" 2>&1
UDID=$(python3 - "$OUT/devices.json" "$DEVNAME" <<'PY'
import json,sys
d=json.load(open(sys.argv[1])); want=sys.argv[2].lower().replace(" ","").replace("’","").replace("'","")
for dev in d.get("result",{}).get("devices",[]):
    name=dev.get("deviceProperties",{}).get("name","")
    norm=name.lower().replace(" ","").replace("’","").replace("'","")
    if want in norm or norm in want:
        print(dev.get("identifier","")); break
PY
)
HWID=$(python3 -c "
import json,sys
d=json.load(open('$OUT/devices.json'))
for dev in d.get('result',{}).get('devices',[]):
    if dev.get('identifier')=='$UDID': print(dev.get('hardwareProperties',{}).get('udid',''))" 2>/dev/null)
if [ -z "$UDID" ]; then cat "$OUT/devices.txt"; die "No iPhone named like \"$DEVNAME\". Plug it in, unlock it, tap Trust, then run this again."; fi
ok "found $(grep -i "${DEVNAME:0:6}" "$OUT/devices.txt" | head -1 | xargs)"

bold "2/5  Getting the code"
if [ -d "$repo/.git" ]; then git -C "$repo" fetch -q origin main && git -C "$repo" reset -q --hard origin/main
else git clone -q "https://github.com/$OWNER/$APP-app.git" "$repo" || die "clone failed"; fi
cd "$repo" || die "no code folder"; ok "code at $(git rev-parse --short HEAD)"
ICONSET=src-tauri/gen/apple/Assets.xcassets/AppIcon.appiconset
{ npm ci && rm -rf src-tauri/gen/apple && npm run tauri ios init -- --ci \
  && cp src-tauri/icons/ios/*.png "$ICONSET/" \
  && ruby "$( [ -f scripts/ios-setup.rb ] && echo scripts/ios-setup.rb || echo scripts/ios-add-admob.rb )" && (cd src-tauri/gen/apple && xcodegen generate); } > "$OUT/prep.log" 2>&1 \
  || { tail -20 "$OUT/prep.log"; die "project setup failed (log: $OUT/prep.log)"; }
ok "Xcode project ready"

bold "3/5  Building (release, signed for your phone)"
# Make sure the phone is registered with team $TEAM: an Xcode build aimed at the phone registers it.
# That build stops at the Rust step (it needs the Tauri CLI), which is fine: registration happens first.
PROJ=$(ls -d src-tauri/gen/apple/*.xcodeproj | head -1)
SCHEME=$(xcodebuild -list -json -project "$PROJ" 2>/dev/null | python3 -c "import json,sys;s=json.load(sys.stdin)['project']['schemes'];print(next((x for x in s if x.endswith('_iOS')),s[0]))")
if [ -n "$HWID" ]; then
  xcodebuild -project "$PROJ" -scheme "$SCHEME" -configuration release -destination "id=$HWID" \
    -allowProvisioningUpdates -allowProvisioningDeviceRegistration DEVELOPMENT_TEAM="$TEAM" build > "$OUT/register.log" 2>&1 || true
  if grep -qi "no devices\|not registered\|isn't registered\|is not available" "$OUT/register.log"; then
    warn "Xcode could not register the phone. Its ID is $HWID: paste that into the chat if the build below fails."
  else ok "phone registered with team $TEAM"; fi
fi
node -e "const f='./src-tauri/tauri.conf.json',c=require(f);c.bundle=c.bundle||{};c.bundle.iOS=c.bundle.iOS||{};c.bundle.iOS.developmentTeam='$TEAM';require('fs').writeFileSync(f,JSON.stringify(c,null,2))"
rm -rf src-tauri/gen/apple/build
if ! APPLE_DEVELOPMENT_TEAM="$TEAM" npm run tauri ios build -- --export-method debugging --ci > "$OUT/build.log" 2>&1; then
  grep -iE "error|fail|profile|signing|device" "$OUT/build.log" | grep -vi "warning:" | tail -12
  git checkout -q -- src-tauri/tauri.conf.json
  die "build failed (log: $OUT/build.log). If it mentions a provisioning profile or device, open
   src-tauri/gen/apple/*.xcodeproj in Xcode once with the phone plugged in, pick the phone at the top, press Run, then run this again."
fi
git checkout -q -- src-tauri/tauri.conf.json
IPA=$(find src-tauri/gen/apple/build -name "*.ipa" | head -1)
[ -n "$IPA" ] || die "no .ipa produced (log: $OUT/build.log)"
rm -rf "$OUT/ipa" && mkdir -p "$OUT/ipa" && (cd "$OUT/ipa" && unzip -q "$repo/$IPA")
APPDIR=$(find "$OUT/ipa/Payload" -maxdepth 1 -name "*.app" | head -1)
BUNDLE=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$APPDIR/Info.plist")
ok "built $(basename "$APPDIR") ($BUNDLE)"

bold "4/5  Installing and launching on the phone (keep it unlocked)"
xcrun devicectl device uninstall app --device "$UDID" "$BUNDLE" > /dev/null 2>&1 || true
xcrun devicectl device install app --device "$UDID" "$APPDIR" > "$OUT/install.log" 2>&1 \
  || { tail -8 "$OUT/install.log"; die "install failed. Is Developer Mode on (Settings > Privacy & Security)? Log: $OUT/install.log"; }
ok "installed"
EXE=$(/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$APPDIR/Info.plist")
command -v idevicesyslog >/dev/null 2>&1 || { echo "     installing libimobiledevice (reads the phone's log)…"; brew install libimobiledevice > /dev/null 2>&1; }
SYSLOG_PID=""
if command -v idevicesyslog >/dev/null 2>&1; then
  idevicesyslog ${HWID:+-u "$HWID"} --no-colors -p "$EXE" > "$OUT/phone-log.txt" 2>&1 & SYSLOG_PID=$!
  sleep 2
fi
# --console streams the app's stdout/stderr until it exits; stop after 75 s if it keeps running
( xcrun devicectl device process launch --device "$UDID" --console --terminate-existing "$BUNDLE" > "$OUT/console.log" 2>&1 ) &
LP=$!
echo "     The app is open on the phone: answer the tracking prompt, then turn the phone sideways and back."
for i in $(seq 1 75); do sleep 1; kill -0 $LP 2>/dev/null || break; done
if kill -0 $LP 2>/dev/null; then RESULT="KEPT RUNNING for 75 s"; kill $LP 2>/dev/null; else RESULT="EXITED after ${i} s"; fi
ok "app $RESULT"
[ -n "$SYSLOG_PID" ] && { sleep 2; kill $SYSLOG_PID 2>/dev/null; }

bold "5/5  Collecting crash reports from the phone"
mkdir -p "$OUT/crashes"
sleep 5   # iOS writes the crash report a few seconds after the crash
xcrun devicectl device copy from --device "$UDID" --domain-type systemCrashLogs --source / --destination "$OUT/crashes/devicectl" > "$OUT/crashcopy.log" 2>&1 || true
if command -v idevicecrashreport >/dev/null 2>&1; then
  idevicecrashreport ${HWID:+-u "$HWID"} -k -e "$OUT/crashes/imd" > "$OUT/crashcopy2.log" 2>&1 || true
fi
CRASH=$(grep -rl "$EXE" "$OUT/crashes" 2>/dev/null | xargs ls -t 2>/dev/null | head -1)

REPORT="$OUT/report.txt"
{
  echo "=== $APP on $DEVNAME: $RESULT"
  echo "--- console (last 40 lines)"; tail -40 "$OUT/console.log"
  echo "--- phone log for $EXE (errors and the last 60 lines)"
  grep -iE "error|fault|exception|crash|panic|terminat|abort|signal|jetsam|watchdog" "$OUT/phone-log.txt" 2>/dev/null | tail -40
  echo "..."; tail -60 "$OUT/phone-log.txt" 2>/dev/null
  if [ -n "$CRASH" ]; then
    echo "--- crash report: $(basename "$CRASH")"
    python3 - "$CRASH" <<'PY'
import json,sys,re
p=sys.argv[1]; t=open(p,errors='replace').read()
try:
    hdr,body=t.split('\n',1); j=json.loads(body)
    e=j.get('exception',{}); print('exception:',e.get('type'),e.get('signal'),e.get('codes'),'|',j.get('termination',{}).get('indicator',''))
    asi=j.get('asi') or {}
    for k,v in asi.items(): print('asi:',k,v)
    imgs=j.get('usedImages',[])
    ft=j.get('faultingThread',0); th=j.get('threads',[])[ft] if j.get('threads') else {}
    print('faulting thread',ft, th.get('name',''), th.get('queue',''))
    for f in th.get('frames',[])[:25]:
        im=imgs[f['imageIndex']]['name'] if f.get('imageIndex') is not None and f['imageIndex']<len(imgs) else '?'
        print('  ',im, f.get('symbol','?'), '+', f.get('symbolLocation',''))
    if j.get('lastExceptionBacktrace'):
        print('last exception backtrace:')
        for f in j['lastExceptionBacktrace'][:20]:
            im=imgs[f['imageIndex']]['name'] if f.get('imageIndex') is not None and f['imageIndex']<len(imgs) else '?'
            print('  ',im, f.get('symbol','?'))
except Exception as ex:
    print(t[:4000])
PY
  else
    echo "--- no crash report for $EXE found on the phone"
  fi
} > "$REPORT" 2>&1
cat "$REPORT"
pbcopy < "$REPORT" 2>/dev/null && echo && bold "The report above is on your clipboard: paste it into the chat."
echo "Everything is in $OUT"
