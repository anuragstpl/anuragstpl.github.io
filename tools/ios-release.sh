#!/usr/bin/env bash
# iOS test + App Store upload for Anurag's apps (Tauri 2, Rust core).
#
#   bash ios-release.sh                  test every app on the iPhone simulator (nothing is uploaded)
#   bash ios-release.sh --upload         test, then build a signed release and upload the ones that pass
#   bash ios-release.sh tiffinrun lull   only these apps (works with --upload too)
#
# Uploading puts a build in App Store Connect / TestFlight. It does NOT submit anything for review.
# Before --upload: open Xcode > Settings > Accounts and sign in with the Apple ID of team TWNT2B8W54.
# Everything lands in ~/ios-release (repos, logs, simulator screenshots, IPAs, summary.txt).
set -uo pipefail

TEAM="TWNT2B8W54"
OWNER="anuragstpl"
ALL_APPS="tiffinrun lostproperty signalbox gullpoint walkies elevatorrush firelookout snowplow beatkeeper lull fieldstamp folio earmark grain inkspread snowball stave stopframe tagsmith kept roomwright"
ROOT="$HOME/ios-release"
UPLOAD=0
APPS=""
for a in "$@"; do
  case "$a" in
    --upload) UPLOAD=1 ;;
    -h|--help) sed -n '2,11p' "$0"; exit 0 ;;
    *) APPS="$APPS $a" ;;
  esac
done
[ -z "$APPS" ] && APPS="$ALL_APPS"

bold() { printf "\033[1m%s\033[0m\n" "$*"; }
# the lines of a log that say what went wrong (shown in the terminal so they can be copied)
why() { grep -iE "error|fail|not installed|no space|denied|cannot|could not|unable" "$1" 2>/dev/null | grep -viE "warning:|0 errors|error\.rs|errors\.rs" | tail -n 8 | sed 's/^/      /'; }
ok()   { printf "  \033[32m✓\033[0m %s\n" "$*"; }
warn() { printf "  \033[33m!\033[0m %s\n" "$*"; }
die()  { printf "\n\033[31m✗ %s\033[0m\n" "$*"; exit 1; }

[ "$(uname)" = "Darwin" ] || die "Run this on the Mac."
mkdir -p "$ROOT/repos" "$ROOT/logs" "$ROOT/sim" "$ROOT/ipas"
STAMP=$(date +%Y%m%d-%H%M)
SUMMARY="$ROOT/summary-$STAMP.txt"

# keep the Mac awake while this runs
caffeinate -dimsu -w $$ &

bold "1/3  Checking the Mac"
if ! xcodebuild -version >/dev/null 2>&1; then
  die "Xcode is missing or not selected. Install Xcode from the App Store, open it once, then run:
   sudo xcode-select -s /Applications/Xcode.app && sudo xcodebuild -license accept"
fi
ok "$(xcodebuild -version | head -1)"
if ! xcodebuild -checkFirstLaunchStatus >/dev/null 2>&1; then
  warn "Xcode needs its first-launch setup. Running it (may ask for your Mac password)…"
  sudo xcodebuild -runFirstLaunch || die "Open Xcode once and accept the licence, then run this again."
fi
FREE_GB=$(df -g "$HOME" | awk 'NR==2{print $4}')
if [ "${FREE_GB:-0}" -lt 25 ]; then
  die "Only ${FREE_GB} GB free on this Mac. The builds need about 25 GB. Free some space (for example:
   rm -rf ~/Library/Developer/Xcode/DerivedData ~/ios-release/repos
   xcrun simctl delete unavailable) and run this again."
fi
ok "${FREE_GB} GB free"
# Xcode builds for the simulator only when the iOS platform of its own SDK is installed
SDK_VER=$(xcrun --sdk iphonesimulator --show-sdk-version 2>/dev/null)
SDK_MAJOR=${SDK_VER%%.*}
if ! xcrun simctl list runtimes 2>/dev/null | grep -E "^iOS ${SDK_MAJOR}\." > /dev/null; then
  warn "The iOS ${SDK_MAJOR} simulator platform that Xcode ${SDK_VER} needs is not installed. Downloading it (about 8 GB, takes a while)…"
  xcodebuild -downloadPlatform iOS || die "Could not download it. In Xcode: Settings > Components > iOS ${SDK_MAJOR}, then run this again."
fi
ok "iOS simulator: $(xcrun simctl list runtimes | grep -E "^iOS ${SDK_MAJOR}\." | tail -1 | sed 's/ (.*//') (SDK ${SDK_VER})"

if ! command -v brew >/dev/null 2>&1; then
  for p in /opt/homebrew/bin/brew /usr/local/bin/brew; do [ -x "$p" ] && eval "$("$p" shellenv)"; done
fi
command -v brew >/dev/null 2>&1 || die "Homebrew is needed. Install it with the command on https://brew.sh, then run this again."
for tool in xcodegen node git; do
  if ! command -v $tool >/dev/null 2>&1; then warn "installing $tool"; brew install $tool >/dev/null || die "brew install $tool failed"; fi
done
ok "xcodegen $(xcodegen --version 2>/dev/null | tail -1 | awk '{print $NF}'), node $(node -v)"

[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"
if ! command -v rustup >/dev/null 2>&1; then
  warn "installing Rust"
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y >/dev/null || die "Rust install failed"
  . "$HOME/.cargo/env"
fi
if [ "$(uname -m)" = "arm64" ]; then SIM_TARGET="aarch64-sim"; SIM_TRIPLE="aarch64-apple-ios-sim"; else SIM_TARGET="x86_64"; SIM_TRIPLE="x86_64-apple-ios"; fi
rustup target add aarch64-apple-ios "$SIM_TRIPLE" >/dev/null 2>&1
ok "$(rustc --version)"

if [ "$UPLOAD" = 1 ]; then
  if security find-identity -v -p codesigning 2>/dev/null | grep "$TEAM\|Apple" > /dev/null; then
    ok "signing identities found in the keychain"
  else
    warn "No signing certificate yet. That's fine if Xcode > Settings > Accounts is signed in: Xcode creates one."
  fi
fi

UPLOAD_PLIST="$ROOT/upload-options.plist"
cat > "$UPLOAD_PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>upload</string>
  <key>teamID</key><string>$TEAM</string>
  <key>signingStyle</key><string>automatic</string>
  <key>uploadSymbols</key><true/>
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict></plist>
PLIST

bold "2/3  Apps:$APPS"
[ "$UPLOAD" = 1 ] && echo "     (test, then build and upload the ones that pass)" || echo "     (simulator test only, nothing is uploaded; add --upload to upload)"
printf "%-13s %-6s %-9s %s\n" APP SIM UPLOAD NOTE > "$SUMMARY"
open -a Simulator >/dev/null 2>&1 || true

for app in $APPS; do
  repo="$ROOT/repos/$app-app"; log="$ROOT/logs/$app"
  bold "── $app"
  SIM="-"; UP="-"; NOTE=""

  if [ -d "$repo/.git" ]; then
    git -C "$repo" fetch -q origin main && git -C "$repo" reset -q --hard origin/main
  else
    git clone -q "https://github.com/$OWNER/$app-app.git" "$repo" || { printf "%-13s %-6s %-9s %s\n" $app FAIL - "clone failed" >> "$SUMMARY"; warn "clone failed"; continue; }
  fi
  cd "$repo"
  ok "code at $(git rev-parse --short HEAD)"

  ICONSET=src-tauri/gen/apple/Assets.xcassets/AppIcon.appiconset
  # the generated project starts with Tauri's default icon: put the app's own icon set in
  if ! { npm ci && rm -rf src-tauri/gen/apple && npm run tauri ios init -- --ci \
         && cp src-tauri/icons/ios/*.png "$ICONSET/" \
         && ruby "$( [ -f scripts/ios-setup.rb ] && echo scripts/ios-setup.rb || echo scripts/ios-add-admob.rb )" \
         && (cd src-tauri/gen/apple && xcodegen generate); } > "$log-prep.log" 2>&1; then
    warn "project setup failed — see $log-prep.log"; why "$log-prep.log"
    printf "%-13s %-6s %-9s %s\n" $app FAIL - "setup failed (logs/$app-prep.log)" >> "$SUMMARY"; continue
  fi
  if ! cmp -s src-tauri/icons/ios/AppIcon-512@2x.png "$ICONSET/AppIcon-512@2x.png"; then
    warn "the app icon did not get into the Xcode project"
    printf "%-13s %-6s %-9s %s\n" $app FAIL - "app icon not in the project" >> "$SUMMARY"; continue
  fi
  ok "Xcode project ready (with the app's own icon)"

  # ---- simulator test ------------------------------------------------------
  rm -rf src-tauri/gen/apple/build
  if npm run tauri ios build -- --debug --target "$SIM_TARGET" --ci > "$log-sim-build.log" 2>&1; then
    rm -rf "$ROOT/sim/$app"
    if bash scripts/ios-sim-test.sh "$ROOT/sim/$app" > "$log-sim-test.log" 2>&1; then
      SIM="PASS"; ok "simulator: launched and kept running (screenshots in sim/$app)"
      # walk through the screens, the same steps as the Android emulator test
      APPDIR=$(find src-tauri/gen/apple/build -maxdepth 4 -type d -name "*.app" | head -1)
      WALK=scripts/smoke/ios-smoke.sh; [ -f "$WALK" ] || WALK=scripts/smoke/smoke.sh
      if [ -f scripts/smoke/ios-head.sh ] && [ -n "$APPDIR" ]; then
        SMOKE_HEAD=ios-head.sh bash "$WALK" "$APPDIR" "$ROOT/sim/$app/walk" > "$log-walk.log" 2>&1
        W=$(cat "$ROOT/sim/$app/walk/result.txt" 2>/dev/null)
        case "$W" in PASS*) ok "walkthrough: $W (screens in sim/$app/walk)" ;;
          *) SIM="FAIL"; NOTE="walkthrough: ${W:-no result} (logs/$app-walk.log)"; warn "walkthrough FAILED — see $log-walk.log" ;; esac
      fi
    else
      SIM="FAIL"; NOTE="sim test failed (logs/$app-sim-test.log)"; warn "simulator test FAILED — see $log-sim-test.log"; tail -n 4 "$log-sim-test.log" | sed 's/^/      /'
    fi
  else
    SIM="FAIL"; NOTE="sim build failed (logs/$app-sim-build.log)"; warn "simulator build FAILED — see $log-sim-build.log"; why "$log-sim-build.log"
  fi

  # ---- release build + upload ---------------------------------------------
  if [ "$UPLOAD" = 1 ] && [ "$SIM" = "PASS" ]; then
    # CFBundleVersion must go up with every upload: 1.0.YYMMDDHH (three integers, as Apple requires).
    # Apps that set one build number for both stores (scripts/version.mjs) keep theirs, so the
    # App Store build matches the Play build of the same commit.
    VER=$(node -p "require('./src-tauri/tauri.conf.json').version")
    BV=$(node -p "const c=require('./src-tauri/tauri.conf.json'); (c.bundle && c.bundle.android && c.bundle.android.versionCode && c.bundle.iOS && c.bundle.iOS.bundleVersion) || ''")
    [ -n "$BV" ] || BV="${VER%.*}.$(date +%y%m%d%H)"
    node -e "const f='./src-tauri/tauri.conf.json',c=require(f);c.bundle=c.bundle||{};c.bundle.iOS=c.bundle.iOS||{};c.bundle.iOS.bundleVersion='$BV';c.bundle.iOS.developmentTeam='$TEAM';require('fs').writeFileSync(f,JSON.stringify(c,null,2))"
    rm -rf src-tauri/gen/apple/build
    if APPLE_DEVELOPMENT_TEAM="$TEAM" npm run tauri ios build -- --export-method app-store-connect --ci > "$log-release.log" 2>&1 \
       && cmp -s src-tauri/icons/ios/AppIcon-512@2x.png "$ICONSET/AppIcon-512@2x.png"; then
      IPA=$(find src-tauri/gen/apple/build -name "*.ipa" | head -1)
      ARCHIVE=$(find src-tauri/gen/apple/build -maxdepth 2 -name "*.xcarchive" | head -1)
      [ -n "$IPA" ] && cp "$IPA" "$ROOT/ipas/$app-$BV.ipa"
      ok "release build $VER ($BV) signed"
      if [ -n "$ARCHIVE" ] && xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportOptionsPlist "$UPLOAD_PLIST" \
           -exportPath "$ROOT/logs/$app-export" -allowProvisioningUpdates > "$log-upload.log" 2>&1; then
        UP="UPLOADED"; ok "uploaded to App Store Connect (shows under TestFlight after processing)"
      else
        UP="IPA ONLY"; NOTE="upload failed; drag ipas/$app-$BV.ipa into Transporter (logs/$app-upload.log)"
        warn "upload failed — the IPA is in $ROOT/ipas; open it in Apple's Transporter app"
      fi
    else
      UP="FAIL"
      if grep -q "No Accounts\|No account for team\|requires a development team\|No profiles for" "$log-release.log"; then
        NOTE="signing: sign in to Xcode > Settings > Accounts with team $TEAM, then rerun"
      else NOTE="release build failed (logs/$app-release.log)"; fi
      warn "release build FAILED — $NOTE"; why "$log-release.log"
    fi
    git checkout -q -- src-tauri/tauri.conf.json
  elif [ "$UPLOAD" = 1 ]; then
    UP="SKIPPED"
  fi
  printf "%-13s %-6s %-9s %s\n" "$app" "$SIM" "$UP" "$NOTE" >> "$SUMMARY"
  cd "$ROOT"
  # free the space this app's build took (Rust and Xcode build files); logs, screenshots and IPAs stay
  rm -rf "$repo/src-tauri/target" "$repo/node_modules" "$repo/src-tauri/gen/apple/build"
  find "$HOME/Library/Developer/Xcode/DerivedData" -maxdepth 1 -iname "${app}*" -exec rm -rf {} + 2>/dev/null
done

bold "3/3  Done"
cat "$SUMMARY"
cp "$SUMMARY" "$ROOT/summary.txt"
echo
echo "Screenshots: $ROOT/sim/<app>/   Logs: $ROOT/logs/   Summary: $ROOT/summary.txt"
open "$ROOT/sim" >/dev/null 2>&1 || true
