#!/bin/sh
if [ -z "${BASH_VERSION:-}" ]; then exec bash "$0" "$@"; fi

set -u

VERSION="2.1"
LOG="${THERMOSCOPE_LOG:-${HOME:-.}/thermoscope.log}"
MODE="report"
WATCH_MIN=5
TARGET_ARG=""
LANG_ARG=""
HELP=0
SHOW_VERSION=0
ARGS_ERROR=""

while [ $# -gt 0 ]; do
  case "$1" in
    --clean) MODE="clean" ;;
    --watch)
      MODE="watch"
      if [ $# -ge 2 ] && [[ "${2:-}" =~ ^[0-9]+$ ]]; then WATCH_MIN="$2"; shift; fi
      ;;
    --target) TARGET_ARG="${2:-}"; shift ;;
    --lang) LANG_ARG="${2:-}"; shift ;;
    --lang=*) LANG_ARG="${1#*=}" ;;
    -h|--help) HELP=1 ;;
    --version) SHOW_VERSION=1 ;;
    *) ARGS_ERROR="${ARGS_ERROR:+$ARGS_ERROR }$1" ;;
  esac
  shift
done

case "${LANG_ARG:-}" in
  ""|id|en) ;;
  *)
    echo "Invalid --lang: $LANG_ARG (use: id | en)"
    exit 2
    ;;
esac

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
  echo "thermoscope.sh requires bash 4+ (butuh bash 4+)."
  echo "  Termux : pkg install bash"
  echo "  Linux  : sudo apt install bash"
  echo "  macOS  : brew install bash"
  echo "Then run: bash thermoscope.sh"
  exit 1
fi

LANG_EXPLICIT=0
[ -n "$LANG_ARG" ] && LANG_EXPLICIT=1
[ -n "${THERMOSCOPE_LANG:-}" ] && LANG_EXPLICIT=1

detect_lang() {
  local raw loc
  raw="${LANG_ARG:-${THERMOSCOPE_LANG:-}}"
  case "$raw" in
    id) echo id; return ;;
    en) echo en; return ;;
  esac
  if command -v getprop >/dev/null 2>&1; then
    loc=$(getprop persist.sys.locale 2>/dev/null || true)
    [ -z "$loc" ] && loc=$(getprop ro.product.locale 2>/dev/null || true)
    case "$loc" in id*|in*) echo id; return ;; esac
  fi
  raw="${LC_ALL:-${LANG:-}}"
  case "$raw" in
    id*|in*) echo id ;;
    en*) echo en ;;
    *) echo en ;;
  esac
}

LANG_CODE=$(detect_lang)

declare -A M
build_messages() {
  if [ "$LANG_CODE" = "id" ]; then
    M[devices_hdr]="Perangkat ADB yang terdeteksi:"
    M[target_prompt]="IP:port ADB (contoh 192.168.1.10:5555; kosongkan untuk device yang sudah terhubung)"
    M[connecting]="Menghubungkan ke %s ..."
    M[connect_fail]="Gagal terhubung ke %s."
    M[connect_help]="Cek IP:port. Android 11+: aktifkan Wireless debugging, atau pairing dulu: adb pair IP:PORT"
    M[no_target]="Tidak ada target ADB. Sambungkan USB (aktifkan USB debugging) atau masukkan IP:port wireless."
    M[adb_missing]="adb tidak ditemukan."
    M[adb_install]="Install dulu: pkg install android-tools (Termux) / apt install adb (Linux)."
    M[unknown_opt]="Opsi tidak dikenal"
    M[sec_device]="Perangkat & baterai"
    M[device_line]="  Model      : %s %s (Android %s, SDK %s)"
    M[uptime_line]="  Uptime     : %s"
    M[battery_line]="  Baterai    : %s%%  %s C  health=%s  status=%s"
    M[charge_counter_line]="  Charge counter: %s mAh"
    M[charger_line]="  Charger    : AC=%s USB=%s"
    M[screen_line]="  Layar      : mScreenOn=%s  mWakefulness=%s"
    M[charging_note]="  Catatan    : HP sedang dicas; panas wajar, angka CPU tetap dipakai."
    M[temp_warn]="  PERINGATAN : suhu >= 42 C. Cek app CPU tinggi / wakelock di bawah."
    M[sec_cpu]="CPU teratas (snapshot)"
    M[termux_note]="  Catatan: com.termux (Termux/opencode, alat ini) %s%% CPU - bukan tersangka."
    M[face_note]="  Catatan: com.miui.face (face unlock) total %s%% CPU - coba matikan face unlock sementara."
    M[sec_power]="Konsumsi daya per app (sejak charge terakhir)"
    M[power_note]="  Sumber: dumpsys batterystats --charged. App inti sistem tampil tapi tidak masuk skor."
    M[no_power]="  (data batterystats tidak tersedia di perangkat ini)"
    M[sec_wakelock]="Wakelock aktif"
    M[no_wakelock]="  (tidak ada wakelock yang dipegang saat ini)"
    M[sec_alarm]="Alarm / wakeup teratas"
    M[no_alarm]="  (tidak ada data alarm)"
    M[sec_doze]="Whitelist Doze (user apps)"
    M[doze_empty]="  (kosong / tidak tersedia di perangkat ini)"
    M[sec_crash]="Crash / ANR terakhir"
    M[crash_line]="  Crash di buffer : %s"
    M[anr_line]="  ANR di log      : %s"
    M[sec_suspects]="Tersangka panas (skor)"
    M[no_suspects]="  Tidak ada app yang menonjol di sampel ini."
    M[points]="poin"
    M[reason_cpu]="CPU %s%%"
    M[reason_power]="pakai %s mAh"
    M[reason_wakelock]="pegang wakelock"
    M[reason_alarm]="%sx wakeup (%s/hari)"
    M[reason_doze]="exempt Doze"
    M[reason_screenoff]="aktif saat layar mati"
    M[watch_sec]="Mode pantau: %s menit (sampel tiap 30 detik)"
    M[watch_result]="Hasil pantau"
    M[no_watch_hits]="  Tidak ada app yang konsisten tinggi."
    M[sample_line]="  %2d/%d sampel  %s"
    M[temp_max]="  Suhu tertinggi selama pantau: %s C"
    M[temp_na]="  Suhu tidak tersedia saat pantau."
    M[watch_tip]="  Kalau ada app yang muncul terus, jalankan: ./thermoscope.sh --clean"
    M[clean_sec]="Pembersihan (force-stop per app)"
    M[clean_note]="  App inti sistem, WhatsApp, dan Termux otomatis dilewati. Force-stop hanya sementara; app bisa restart."
    M[clean_none]="  Tidak ada tersangka untuk dibersihkan."
    M[skip_protected]="  lewati %s (dilindungi)"
    M[force_prompt]="Force-stop %s? [y/N/q] "
    M[stopped]="  OK: %s dihentikan"
    M[stop_failed]="  GAGAL: %s"
    M[quit]="  berhenti."
    M[skipped]="  lewati %s"
    M[done_log]="Selesai. Log: %s"
  else
    M[devices_hdr]="Detected ADB devices:"
    M[target_prompt]="ADB IP:port (e.g. 192.168.1.10:5555; leave empty for an already-connected device)"
    M[connecting]="Connecting to %s ..."
    M[connect_fail]="Failed to connect to %s."
    M[connect_help]="Check the IP:port. Android 11+: enable Wireless debugging, or pair first: adb pair IP:PORT"
    M[no_target]="No ADB target. Connect via USB (enable USB debugging) or enter a wireless IP:port."
    M[adb_missing]="adb not found."
    M[adb_install]="Install it first: pkg install android-tools (Termux) / apt install adb (Linux)."
    M[unknown_opt]="Unknown option"
    M[sec_device]="Device & battery"
    M[device_line]="  Model      : %s %s (Android %s, SDK %s)"
    M[uptime_line]="  Uptime     : %s"
    M[battery_line]="  Battery    : %s%%  %s C  health=%s  status=%s"
    M[charge_counter_line]="  Charge counter: %s mAh"
    M[charger_line]="  Charger    : AC=%s USB=%s"
    M[screen_line]="  Screen     : mScreenOn=%s  mWakefulness=%s"
    M[charging_note]="  Note       : Device is charging; heat is expected, CPU figures still apply."
    M[temp_warn]="  WARNING    : temperature >= 42 C. Check high-CPU apps / wakelocks below."
    M[sec_cpu]="Top CPU (snapshot)"
    M[termux_note]="  Note: com.termux (Termux/opencode, this tool) %s%% CPU - not a suspect."
    M[face_note]="  Note: com.miui.face (face unlock) total %s%% CPU - try disabling face unlock temporarily."
    M[sec_power]="Per-app power use (since last charge)"
    M[power_note]="  Source: dumpsys batterystats --charged. Core system apps are shown but not scored."
    M[no_power]="  (batterystats data not available on this device)"
    M[sec_wakelock]="Active wakelocks"
    M[no_wakelock]="  (no wakelocks currently held)"
    M[sec_alarm]="Top alarms / wakeups"
    M[no_alarm]="  (no alarm data)"
    M[sec_doze]="Doze whitelist (user apps)"
    M[doze_empty]="  (empty / not available on this device)"
    M[sec_crash]="Recent crashes / ANRs"
    M[crash_line]="  Crashes in buffer : %s"
    M[anr_line]="  ANRs in log       : %s"
    M[sec_suspects]="Heat suspects (score)"
    M[no_suspects]="  No app stands out in this sample."
    M[points]="pts"
    M[reason_cpu]="CPU %s%%"
    M[reason_power]="used %s mAh"
    M[reason_wakelock]="holds wakelock"
    M[reason_alarm]="%sx wakeups (%s/day)"
    M[reason_doze]="Doze-exempt"
    M[reason_screenoff]="active while screen off"
    M[watch_sec]="Watch mode: %s minutes (sample every 30s)"
    M[watch_result]="Watch result"
    M[no_watch_hits]="  No app was consistently high."
    M[sample_line]="  %2d/%d samples  %s"
    M[temp_max]="  Highest temperature during watch: %s C"
    M[temp_na]="  Temperature unavailable during watch."
    M[watch_tip]="  If an app keeps appearing, run: ./thermoscope.sh --clean"
    M[clean_sec]="Cleanup (force-stop per app)"
    M[clean_note]="  Core system apps, WhatsApp, and Termux are skipped automatically. Force-stop is temporary; apps may restart."
    M[clean_none]="  No suspects to clean."
    M[skip_protected]="  skip %s (protected)"
    M[force_prompt]="Force-stop %s? [y/N/q] "
    M[stopped]="  OK: %s stopped"
    M[stop_failed]="  FAILED: %s"
    M[quit]="  stopped."
    M[skipped]="  skip %s"
    M[done_log]="Done. Log: %s"
  fi
}
build_messages

usage() {
  if [ "$LANG_CODE" = "id" ]; then
    cat <<'EOF'
ThermoScope 2.1 - diagnosis suhu & beban perangkat Android via ADB

Pakai: ./thermoscope.sh [opsi]

  (tanpa opsi)      Laporan read-only: suhu, CPU, konsumsi daya, wakelock, alarm, Doze, crash
  --clean           Pembersihan interaktif (force-stop per app, minta izin)
  --watch [menit]   Pantau terus, cari app yang konsisten tinggi (default 5 menit)
  --target IP:PORT  Langsung pakai alamat ADB ini (tanpa ditanya)
  --lang id|en      Pilih bahasa (default: ikut bahasa HP target)
  -h, --help        Bantuan
  --version         Versi

Contoh:
  ./thermoscope.sh
  ./thermoscope.sh --lang en --target 192.168.1.10:5555
  ./thermoscope.sh --watch 10
  ./thermoscope.sh --clean

Target bisa USB (serial dari adb devices) atau wireless IP:port.
Kalau tanpa --target, script menanyakan IP:port ADB lebih dulu.
Android 11+: pairing wireless debugging dengan: adb pair IP:PORT

Butuh: bash 4+, adb. Bisa jalan di Termux, Linux, atau macOS.
Opsional: aapt/aapt2 + python3 untuk nama app otomatis (fallback: package).
Cache nama app: ~/.thermoscope_labels (override: THERMOSCOPE_LABEL_CACHE=/path/file).
Default READ-ONLY. Force-stop hanya di --clean, dan selalu minta izin
per app. Force-stop bersifat sementara; app bisa jalan lagi.
Tidak ada uninstall, disable, clear data, atau ubah setting.
Log: ~/thermoscope.log (bisa diubah lewat THERMOSCOPE_LOG=/path/file).
EOF
  else
    cat <<'EOF'
ThermoScope 2.1 - Android thermal & power diagnostics over ADB

Usage: ./thermoscope.sh [options]

  (no options)      Read-only report: temperature, CPU, power use, wakelocks, alarms, Doze, crashes
  --clean           Interactive cleanup (force-stop per app, asks permission)
  --watch [min]     Keep sampling to find consistently high apps (default 5 minutes)
  --target IP:PORT  Use this ADB address directly (skip the prompt)
  --lang id|en      Language (default: follow the target phone's language)
  -h, --help        Help
  --version         Version

Examples:
  ./thermoscope.sh
  ./thermoscope.sh --lang id --target 192.168.1.10:5555
  ./thermoscope.sh --watch 10
  ./thermoscope.sh --clean

Target can be USB (serial from adb devices) or wireless IP:port.
Without --target, the script asks for the ADB IP:port first.
Android 11+: pair wireless debugging with: adb pair IP:PORT

Requires: bash 4+, adb. Runs on Termux, Linux, or macOS.
Optional: aapt/aapt2 + python3 for automatic app names (fallback: package).
App-name cache: ~/.thermoscope_labels (override: THERMOSCOPE_LABEL_CACHE=/path/file).
READ-ONLY by default. Force-stop only in --clean, and always asks
per app. Force-stop is temporary; apps may restart.
No uninstall, disable, clear data, or settings changes.
Log: ~/thermoscope.log (override with THERMOSCOPE_LOG=/path/file).
EOF
  fi
}

if [ "$SHOW_VERSION" = "1" ]; then
  echo "thermoscope.sh $VERSION"
  exit 0
fi
if [ "$HELP" = "1" ]; then
  usage
  exit 0
fi
if [ -n "$ARGS_ERROR" ]; then
  echo "${M[unknown_opt]}: $ARGS_ERROR" >&2
  usage >&2
  exit 2
fi

command -v adb >/dev/null 2>&1 || {
  echo "${M[adb_missing]}"
  echo "${M[adb_install]}"
  exit 1
}

touch "$LOG" 2>/dev/null || true
out() { printf '%s\n' "$*" | tee -a "$LOG"; }
sec() { out ""; out "== $* =="; }

if [ -z "$TARGET_ARG" ]; then
  out "${M[devices_hdr]}"
  adb devices | sed '1d' | sed '/^$/d' | sed 's/^/  /'
  DEFAULT_TARGET=$(adb devices | awk 'NR>1 && $2=="device"{print $1; exit}')
  printf '%s%s: ' "${M[target_prompt]}" "${DEFAULT_TARGET:+ [$DEFAULT_TARGET]}"
  read -r TARGET || true
  TARGET="${TARGET:-$DEFAULT_TARGET}"
else
  TARGET="$TARGET_ARG"
fi

if [ -z "${TARGET:-}" ]; then
  echo "${M[no_target]}"
  exit 1
fi

is_connected() {
  adb devices | awk -v t="$TARGET" '$1==t && $2=="device"{f=1} END{exit !f}'
}

if ! is_connected; then
  case "$TARGET" in
    *:*)
      out "$(printf "${M[connecting]}" "$TARGET")"
      if command -v timeout >/dev/null 2>&1; then
        timeout 20 adb connect "$TARGET" >/dev/null 2>&1 </dev/null || true
      else
        adb connect "$TARGET" >/dev/null 2>&1 </dev/null || true
      fi
      sleep 1
      ;;
  esac
fi

if ! is_connected; then
  out "$(printf "${M[connect_fail]}" "$TARGET")"
  out "${M[connect_help]}"
  adb devices
  exit 1
fi

if command -v timeout >/dev/null 2>&1; then
  ADB=(timeout 30 adb -s "$TARGET")
else
  ADB=(adb -s "$TARGET")
fi
run() { "${ADB[@]}" "$@" </dev/null 2>/dev/null; }
runs() { run "$@" | tr -d '\r'; }

declare -A APP_LABELS=(
  ["com.termux"]="Termux"
  ["com.termux.api"]="Termux:API"
  ["com.termux.boot"]="Termux:Boot"
  ["com.termux.styling"]="Termux:Styling"
  ["com.termux.widget"]="Termux:Widget"
  ["com.termux.window"]="Termux:Float"
  ["com.whatsapp"]="WhatsApp"
  ["com.whatsapp.w4b"]="WhatsApp Business"
  ["com.facebook.katana"]="Facebook"
  ["com.facebook.lite"]="Facebook Lite"
  ["com.facebook.orca"]="Messenger"
  ["com.facebook.mlite"]="Messenger Lite"
  ["com.facebook.services"]="Facebook Services"
  ["com.facebook.system"]="Facebook App Manager"
  ["com.facebook.appmanager"]="Facebook App Manager"
  ["com.facebook.work"]="Workplace"
  ["com.instagram.android"]="Instagram"
  ["com.instagram.barcelona"]="Threads"
  ["com.ss.android.ugc.trill"]="TikTok"
  ["com.zhiliaoapp.musically"]="TikTok"
  ["com.ss.android.ugc.aweme"]="Douyin"
  ["com.snapchat.android"]="Snapchat"
  ["com.twitter.android"]="X"
  ["com.x.android"]="X"
  ["com.linkedin.android"]="LinkedIn"
  ["com.reddit.frontpage"]="Reddit"
  ["com.pinterest"]="Pinterest"
  ["com.quora.android"]="Quora"
  ["com.tumblr"]="Tumblr"
  ["com.bereal.ft"]="BeReal"
  ["org.telegram.messenger"]="Telegram"
  ["org.telegram.messenger.web"]="Telegram"
  ["org.thunderdog.challegram"]="Telegram X"
  ["tw.nekomimi.nekogram"]="Nekogram"
  ["com.discord"]="Discord"
  ["com.slack"]="Slack"
  ["com.microsoft.teams"]="Microsoft Teams"
  ["us.zoom.videomeetings"]="Zoom"
  ["com.skype.raider"]="Skype"
  ["com.viber.voip"]="Viber"
  ["com.linecorp.line"]="LINE"
  ["jp.naver.line.android"]="LINE"
  ["com.kakao.talk"]="KakaoTalk"
  ["com.tencent.mm"]="WeChat"
  ["com.spotify.music"]="Spotify"
  ["com.netflix.mediaclient"]="Netflix"
  ["com.disney.disneyplus"]="Disney+"
  ["com.amazon.avod.thirdpartyclient"]="Prime Video"
  ["com.google.android.youtube"]="YouTube"
  ["com.google.android.apps.youtube.music"]="YouTube Music"
  ["com.google.android.apps.youtube.kids"]="YouTube Kids"
  ["com.google.android.videos"]="Google TV"
  ["com.hotstar.android"]="Hotstar"
  ["com.vidio.android"]="Vidio"
  ["com.viu.phone"]="Viu"
  ["com.iqiyi.i18n"]="iQIYI"
  ["com.apple.android.music"]="Apple Music"
  ["com.soundcloud.android"]="SoundCloud"
  ["com.google.android.gm"]="Gmail"
  ["com.google.android.apps.photos"]="Google Photos"
  ["com.google.android.apps.maps"]="Google Maps"
  ["com.google.android.googlequicksearchbox"]="Google"
  ["com.google.android.inputmethod.latin"]="Gboard"
  ["com.google.android.gms"]="Google Play Services"
  ["com.google.android.gsf"]="Google Services Framework"
  ["com.android.vending"]="Play Store"
  ["com.android.chrome"]="Chrome"
  ["com.android.systemui"]="System UI"
  ["com.android.settings"]="Settings"
  ["com.android.phone"]="Phone"
  ["com.android.bluetooth"]="Bluetooth"
  ["com.android.nfc"]="NFC"
  ["com.android.shell"]="Shell"
  ["com.android.providers.media.module"]="Media Storage"
  ["com.android.providers.contacts"]="Contacts Storage"
  ["com.android.providers.telephony"]="Phone/Messaging Storage"
  ["com.android.providers.downloads"]="Downloads"
  ["com.android.providers.calendar"]="Calendar Storage"
  ["com.android.providers.settings"]="Settings Storage"
  ["com.android.providers.userdictionary"]="User Dictionary"
  ["com.android.providers.blockednumber"]="Blocked Numbers"
  ["com.android.documentsui"]="Files"
  ["com.google.android.apps.nbu.files"]="Files"
  ["com.google.android.apps.messaging"]="Messages"
  ["com.google.android.dialer"]="Phone"
  ["com.google.android.contacts"]="Contacts"
  ["com.google.android.calendar"]="Calendar"
  ["com.google.android.deskclock"]="Clock"
  ["com.google.android.calculator"]="Calculator"
  ["com.google.android.keep"]="Keep Notes"
  ["com.google.android.apps.docs"]="Drive"
  ["com.google.android.apps.docs.editors.docs"]="Google Docs"
  ["com.google.android.apps.docs.editors.sheets"]="Google Sheets"
  ["com.google.android.apps.docs.editors.slides"]="Google Slides"
  ["com.google.android.apps.wellbeing"]="Digital Wellbeing"
  ["com.google.android.apps.turbo"]="Device Health Services"
  ["com.google.android.apps.tachyon"]="Google Meet"
  ["com.google.android.apps.meetings"]="Google Meet"
  ["com.google.android.apps.walletnfcrel"]="Google Wallet"
  ["com.google.android.apps.authenticator2"]="Authenticator"
  ["com.google.android.apps.translate"]="Translate"
  ["com.google.android.tts"]="Speech Services"
  ["com.google.android.webview"]="Android System WebView"
  ["com.android.webview"]="Android System WebView"
  ["com.android.packageinstaller"]="Package Installer"
  ["com.google.android.packageinstaller"]="Package Installer"
  ["com.android.permissioncontroller"]="Permission Controller"
  ["com.google.android.permissioncontroller"]="Permission Controller"
  ["com.android.networkstack"]="Network Stack"
  ["com.google.android.networkstack"]="Network Stack"
  ["com.android.captiveportallogin"]="Captive Portal Login"
  ["com.google.android.captiveportallogin"]="Captive Portal Login"
  ["com.android.cellbroadcastreceiver"]="Cell Broadcast"
  ["com.google.android.cellbroadcastreceiver"]="Cell Broadcast"
  ["com.android.cellbroadcastservice"]="Cell Broadcast Service"
  ["com.google.android.cellbroadcastservice"]="Cell Broadcast Service"
  ["com.google.android.setupwizard"]="Setup Wizard"
  ["com.google.android.partnersetup"]="Partner Setup"
  ["com.google.android.syncadapters.contacts"]="Contacts Sync"
  ["com.google.android.syncadapters.calendar"]="Calendar Sync"
  ["com.google.android.backuptransport"]="Backup Transport"
  ["com.google.android.feedback"]="Feedback"
  ["com.google.android.apps.restore"]="Restore"
  ["com.miui.home"]="System Launcher"
  ["com.miui.securitycenter"]="Security"
  ["com.miui.face"]="Face Unlock"
  ["com.miui.powerkeeper"]="Power Keeper"
  ["com.miui.player"]="Mi Music"
  ["com.miui.videoplayer"]="Mi Video"
  ["com.miui.gallery"]="Gallery"
  ["com.miui.calculator"]="Calculator"
  ["com.miui.notes"]="Notes"
  ["com.miui.weather2"]="Weather"
  ["com.miui.analytics"]="MIUI Analytics"
  ["com.miui.msa.global"]="MSA"
  ["com.miui.securitycenter.remote"]="Security (remote)"
  ["com.miui.securitycenter.power"]="Security (power)"
  ["com.miui.cloudservice"]="Mi Cloud"
  ["com.miui.mishare.connectivity"]="Mi Share"
  ["com.miui.misound"]="Mi Sound"
  ["com.miui.android.fashiongallery"]="Wallpaper Carousel"
  ["com.miui.miwallpaper"]="Wallpaper"
  ["com.miui.aod"]="Always-on display"
  ["com.miui.notification"]="MIUI Notifications"
  ["com.miui.packageinstaller"]="Package Installer"
  ["com.mi.globalbrowser"]="Mi Browser"
  ["com.mi.android.globallauncher"]="Mi Launcher"
  ["com.xiaomi.xmsf"]="Xiaomi Push"
  ["com.xiaomi.mipicks"]="GetApps"
  ["com.xiaomi.account"]="Mi Account"
  ["com.xiaomi.finddevice"]="Find My Device"
  ["com.xiaomi.discover"]="Mi Discover"
  ["com.xiaomi.simactivate.service"]="SIM Activation"
  ["com.milink.service"]="Mi Share"
  ["com.lbe.security.miui"]="MIUI Security"
  ["com.mobilelegends.mi"]="Mobile Legends"
  ["com.mobile.legends"]="Mobile Legends"
  ["com.tencent.ig"]="PUBG Mobile"
  ["com.dts.freefireth"]="Free Fire"
  ["com.dts.freefiremax"]="Free Fire MAX"
  ["com.mojang.minecraftpe"]="Minecraft"
  ["com.roblox.client"]="Roblox"
  ["com.openai.chatgpt"]="ChatGPT"
  ["com.anthropic.claude"]="Claude"
  ["com.google.android.apps.bard"]="Gemini"
  ["com.microsoft.edge"]="Microsoft Edge"
  ["com.opera.browser"]="Opera"
  ["com.brave.browser"]="Brave"
  ["org.mozilla.firefox"]="Firefox"
  ["com.mozilla.firefox"]="Firefox"
  ["com.sec.android.app.sbrowser"]="Samsung Internet"
  ["com.gojek.app"]="Gojek"
  ["com.grabtaxi.passenger"]="Grab"
  ["com.shopee.id"]="Shopee"
  ["com.tokopedia.tkpd"]="Tokopedia"
  ["com.lazada.android"]="Lazada"
  ["com.bukalapak.android"]="Bukalapak"
  ["com.traveloka.android"]="Traveloka"
  ["com.tiket.gits"]="tiket.com"
  ["com.dana"]="DANA"
  ["com.ovo.id"]="OVO"
  ["com.gopaymobile.android"]="GoPay"
  ["com.linkaja.android"]="LinkAja"
  ["id.co.bri.brimo"]="BRImo"
  ["id.co.bca.mobile"]="BCA mobile"
  ["id.co.bni.mobile"]="BNI Mobile"
  ["id.co.mandiri"]="Mandiri"
  ["com.telkomsel.telkomselcm"]="MyTelkomsel"
  ["com.indosatooredoo.myim3"]="MyIM3"
  ["com.indomaret.klikindomaret"]="Klik Indomaret"
  ["com.alfamart.alfamart"]="Alfamart"
  ["com.jd.id"]="JD.ID"
)

LABEL_CACHE_FILE="${THERMOSCOPE_LABEL_CACHE:-${HOME:-.}/.thermoscope_labels}"
declare -A LABEL_CACHE
load_label_cache() {
  local pkg label
  [ -f "$LABEL_CACHE_FILE" ] || return 0
  while IFS=$'\t' read -r pkg label; do
    [ -n "$pkg" ] && [ -n "$label" ] || continue
    label="${label%$'\r'}"
    LABEL_CACHE["$pkg"]="$label"
  done < "$LABEL_CACHE_FILE"
}
load_label_cache

AAPT_BIN=""
PY_BIN=""
LABEL_AUTO=0
LABEL_AUTO_LEFT="${THERMOSCOPE_LABEL_BUDGET:-12}"
case "$LABEL_AUTO_LEFT" in ''|*[!0-9]*) LABEL_AUTO_LEFT=12 ;; esac
if command -v aapt >/dev/null 2>&1; then AAPT_BIN="aapt"
elif command -v aapt2 >/dev/null 2>&1; then AAPT_BIN="aapt2"
fi
if command -v python3 >/dev/null 2>&1; then PY_BIN="python3"
elif command -v python >/dev/null 2>&1; then PY_BIN="python"
fi
[ -n "$AAPT_BIN" ] && [ -n "$PY_BIN" ] && LABEL_AUTO=1
AUTO_LABEL=""
DEVICE_UNZIP=""

cache_label() {
  local pkg="$1" label="$2" dir
  [ -n "$pkg" ] && [ -n "$label" ] || return 0
  LABEL_CACHE["$pkg"]="$label"
  dir="${LABEL_CACHE_FILE%/*}"
  [ "$dir" = "$LABEL_CACHE_FILE" ] && dir="."
  [ -d "$dir" ] || mkdir -p "$dir" 2>/dev/null || true
  printf '%s\t%s\n' "$pkg" "$label" >> "$LABEL_CACHE_FILE" 2>/dev/null || true
}

resolve_app_label_auto() {
  AUTO_LABEL=""
  local pkg="$1" base dir label
  [ -n "$pkg" ] || return 1
  base=$(runs shell pm path "$pkg" | awk -F: '/base.apk$/{print $2; exit}')
  [ -n "$base" ] || return 1
  dir=$(mktemp -d 2>/dev/null || { dir="${TMPDIR:-${HOME:-.}}/thermoscope_label.$$"; mkdir -p "$dir" 2>/dev/null && printf '%s' "$dir"; })
  [ -n "$dir" ] || return 1
  run exec-out "unzip -p '$base' AndroidManifest.xml" > "$dir/AndroidManifest.xml" 2>/dev/null || true
  if [ ! -s "$dir/AndroidManifest.xml" ]; then rm -rf "$dir"; return 1; fi
  run exec-out "unzip -p '$base' resources.arsc" > "$dir/resources.arsc" 2>/dev/null || true
  if [ ! -s "$dir/resources.arsc" ]; then rm -rf "$dir"; return 1; fi
  if ! "$PY_BIN" - "$dir/AndroidManifest.xml" "$dir/resources.arsc" "$dir/mini.apk" <<'PY'
import os
import sys
import zipfile

manifest, resources, out = sys.argv[1], sys.argv[2], sys.argv[3]
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    z.write(manifest, "AndroidManifest.xml")
    if os.path.getsize(resources) > 0:
        z.write(resources, "resources.arsc")
PY
  then
    rm -rf "$dir"
    return 1
  fi
  label=$("$AAPT_BIN" dump badging "$dir/mini.apk" 2>/dev/null | sed -n "s/^application-label:'\(.*\)'$/\1/p" | head -n 1)
  rm -rf "$dir"
  label=$(printf '%s' "$label" | sed 's/[[:cntrl:]]/ /g; s/^[[:space:]]*//; s/[[:space:]]*$//')
  case "$label" in ""|"$pkg") return 1 ;; esac
  AUTO_LABEL="${label:0:60}"
  return 0
}

ensure_label() {
  local pkg="$1"
  [ -n "$pkg" ] || return 0
  case "$pkg" in *.*) ;; *) return 0 ;; esac
  [ -n "${APP_LABELS[$pkg]:-}" ] && return 0
  [ -n "${LABEL_CACHE[$pkg]:-}" ] && return 0
  [ "$LABEL_AUTO" = "1" ] || return 0
  [ "$LABEL_AUTO_LEFT" -gt 0 ] || return 0
  [ -n "${PKG_INSTALLED[$pkg]:-}" ] || return 0
  is_user_app "$pkg" || return 0
  if [ -z "${DEVICE_UNZIP:-}" ]; then
    if [ -n "$(runs shell command -v unzip)" ]; then DEVICE_UNZIP=1; else DEVICE_UNZIP=0; fi
  fi
  [ "$DEVICE_UNZIP" = "1" ] || return 0
  LABEL_AUTO_LEFT=$(( LABEL_AUTO_LEFT - 1 ))
  if resolve_app_label_auto "$pkg"; then
    cache_label "$pkg" "$AUTO_LABEL"
  fi
}

app_label() {
  local pkg="$1"
  [ -n "$pkg" ] || { printf '?'; return; }
  printf '%s' "${APP_LABELS[$pkg]:-${LABEL_CACHE[$pkg]:-$pkg}}"
}

app_display() {
  local pkg="$1" label
  [ -n "$pkg" ] || { printf '?'; return; }
  label=$(app_label "$pkg")
  if [ "$label" = "$pkg" ]; then
    printf '%s' "$pkg"
  else
    printf '%s (%s)' "$label" "$pkg"
  fi
}

if [ "$LANG_EXPLICIT" = "0" ]; then
  TLOC=$(runs shell getprop persist.sys.locale)
  [ -z "$TLOC" ] && TLOC=$(runs shell getprop ro.product.locale)
  case "$TLOC" in
    id*|in*) NEW_LANG=id ;;
    "") NEW_LANG="$LANG_CODE" ;;
    *) NEW_LANG=en ;;
  esac
  if [ "$NEW_LANG" != "$LANG_CODE" ]; then
    LANG_CODE="$NEW_LANG"
    build_messages
  fi
fi

out ""
out "############################################################"
out "# ThermoScope $VERSION  $(date '+%Y-%m-%d %H:%M:%S')"
out "# Target    $TARGET"
out "############################################################"

MODEL=$(runs shell getprop ro.product.model)
BRAND=$(runs shell getprop ro.product.manufacturer)
REL=$(runs shell getprop ro.build.version.release)
SDK=$(runs shell getprop ro.build.version.sdk)
BATT=$(runs shell dumpsys battery)
POWER=$(runs shell dumpsys power)
DIDLE=$(runs shell dumpsys deviceidle)

batt_field() {
  printf '%s\n' "$BATT" | awk -F': ' -v k="$1" 'index($1,k){print $2; exit}'
}

LEVEL=$(batt_field level)
TEMP=$(batt_field temperature)
HEALTH=$(batt_field health)
STATUS=$(batt_field status)
AC=$(batt_field "AC powered")
USB=$(batt_field "USB powered")
CC=$(batt_field "Charge counter")
CHARGE_COUNTER=""
case "${CC:-}" in
  ''|*[!0-9]*) ;;
  *)
    if [ "$CC" -gt 10000 ]; then
      CHARGE_COUNTER=$(( CC / 1000 ))
    else
      CHARGE_COUNTER="$CC"
    fi
    ;;
esac

SCREEN=$(printf '%s\n' "$DIDLE" | awk -F= '/mScreenOn=/{print $2; exit}')
[ -z "$SCREEN" ] && SCREEN=$(printf '%s\n' "$POWER" | awk -F= '/mScreenOn=/{print $2; exit}')
WAKE=$(printf '%s\n' "$POWER" | awk -F= '/mWakefulness=/{print $2; exit}')
if [ -z "$SCREEN" ]; then
  case "$WAKE" in
    Awake) SCREEN=true ;;
    Asleep|Dozing) SCREEN=false ;;
    *) SCREEN="?" ;;
  esac
fi

UP_S=$(runs shell cat /proc/uptime | awk '{print int($1); exit}')
case "${UP_S:-}" in
  ''|*[!0-9]*) UPTIME_TXT="?" ;;
  *)
    UPTIME_TXT=$(awk -v s="$UP_S" 'BEGIN{
      d=int(s/86400); h=int((s%86400)/3600); m=int((s%3600)/60);
      if (d>0) printf "%dd %dh %dm", d, h, m;
      else if (h>0) printf "%dh %dm", h, m;
      else printf "%dm", m;
    }')
    ;;
esac

case "${TEMP:-}" in
  ''|*[!0-9]*) TEMPC="?" ;;
  *) TEMPC="$(( TEMP / 10 )).$(( TEMP % 10 ))" ;;
esac

status_text() {
  case "$STATUS" in
    2) if [ "$LANG_CODE" = "id" ]; then echo "Mengisi"; else echo "Charging"; fi ;;
    3) if [ "$LANG_CODE" = "id" ]; then echo "Mengosongkan"; else echo "Discharging"; fi ;;
    4) if [ "$LANG_CODE" = "id" ]; then echo "Tidak mengisi"; else echo "Not charging"; fi ;;
    5) if [ "$LANG_CODE" = "id" ]; then echo "Penuh"; else echo "Full"; fi ;;
    *) echo "?" ;;
  esac
}

health_text() {
  case "$HEALTH" in
    2) if [ "$LANG_CODE" = "id" ]; then echo "good"; else echo "good"; fi ;;
    3) if [ "$LANG_CODE" = "id" ]; then echo "overheat"; else echo "overheat"; fi ;;
    4) if [ "$LANG_CODE" = "id" ]; then echo "dead"; else echo "dead"; fi ;;
    5) if [ "$LANG_CODE" = "id" ]; then echo "over-voltage"; else echo "over-voltage"; fi ;;
    6) if [ "$LANG_CODE" = "id" ]; then echo "failure"; else echo "failure"; fi ;;
    7) if [ "$LANG_CODE" = "id" ]; then echo "cold"; else echo "cold"; fi ;;
    *) echo "?" ;;
  esac
}

STATUS_TXT=$(status_text)
HEALTH_TXT=$(health_text)
[ -z "$MODEL" ] && MODEL="?"
[ -z "$BRAND" ] && BRAND="?"

sec "${M[sec_device]}"
out "$(printf "${M[device_line]}" "$BRAND" "$MODEL" "$REL" "$SDK")"
out "$(printf "${M[uptime_line]}" "$UPTIME_TXT")"
out "$(printf "${M[battery_line]}" "${LEVEL:-?}" "$TEMPC" "$HEALTH_TXT" "$STATUS_TXT")"
[ -n "$CHARGE_COUNTER" ] && out "$(printf "${M[charge_counter_line]}" "$CHARGE_COUNTER")"
out "$(printf "${M[charger_line]}" "${AC:-?}" "${USB:-?}")"
out "$(printf "${M[screen_line]}" "$SCREEN" "${WAKE:-?}")"
[ "${AC:-}" = "true" ] && out "${M[charging_note]}"
case "${TEMP:-}" in
  ''|*[!0-9]*) ;;
  *) [ "$TEMP" -ge 420 ] && out "${M[temp_warn]}" ;;
esac

declare -A UID2PKG PKG_INSTALLED
PM_OUT=$(runs shell pm list packages -U)
[ -z "$PM_OUT" ] && PM_OUT=$(runs shell cmd package list packages -U)
if printf '%s' "$PM_OUT" | grep -q 'uid:'; then
  while IFS= read -r line; do
    case "$line" in
      package:*) ;;
      *) continue ;;
    esac
    uid="${line##* uid:}"
    rest="${line#package:}"
    pkg="${rest%% uid:*}"
    UID2PKG["$uid"]="$pkg"
  done <<< "$PM_OUT"
else
  while read -r uid pkg; do
    [ -n "${uid:-}" ] && [ -n "${pkg:-}" ] && UID2PKG["$uid"]="$pkg"
  done < <(runs shell dumpsys package packages | awk '
    /^[[:space:]]*Package \[/ {
      line=$0; sub(/^.*Package \[/,"",line); sub(/\].*/,"",line); pkg=line
    }
    /userId=/ {
      line=$0; sub(/^.*userId=/,"",line); sub(/[^0-9].*/,"",line);
      if (pkg != "") { print line, pkg; pkg="" }
    }
  ')
fi
for p in "${UID2PKG[@]}"; do PKG_INSTALLED["$p"]=1; done

resolve_pkg() {
  local user="$1" name="$2" uid="" n=""
  RP_PKG=""
  case "$user" in
    u0_a[0-9]*) uid=$(( 10000 + 10#${user#u0_a} )) ;;
    u999a[0-9]*) uid=$(( 99900000 + 10000 + 10#${user#u999a} )) ;;
    u[0-9]*_a*) uid="" ;;
  esac
  if [ -n "$uid" ]; then
    RP_PKG="${UID2PKG[$uid]:-}"
  fi
  if [ -z "$RP_PKG" ]; then
    n="${name%%:*}"
    case "$n" in
      \[*|ld-linux*|*".so"*|*[!A-Za-z0-9_.-]*) return ;;
    esac
    case "$n" in
      *.*) RP_PKG="$n" ;;
    esac
  fi
}

parse_top() {
  awk '
    function isnum(x){ return x ~ /^[0-9.]+$/ }
    /^[[:space:]]*PID[[:space:]]+USER/ {
      cpu=0; name=0; shift=0
      for (i=1;i<=NF;i++) {
        if ($i ~ /CPU%/ || $i ~ /%CPU/) {
          cpu=i
          if ($i ~ /\[%CPU\]/) { cpu=i+1; shift=1 }
        }
        if ($i == "ARGS" || $i == "Name" || $i == "NAME" || $i == "CMD") name=i+shift
      }
      next
    }
    cpu && name && NF >= name && isnum($cpu) { print $2, $cpu, $1, $name }
  '
}

parse_cpuinfo() {
  awk '
    /^[[:space:]]*[0-9.]+% [0-9]+\// {
      gsub(/%/,"",$1); cpu=$1;
      split($2,a,"/"); pid=a[1]; name=a[2]; sub(/:$/,"",name);
      print "?", cpu, pid, name
    }
  '
}

collect_top() {
  local raw parsed
  raw=$(runs shell top -b -n 1 -m 30)
  parsed=$(printf '%s\n' "$raw" | parse_top)
  if [ -z "$parsed" ]; then
    raw=$(runs shell top -b -n 1)
    parsed=$(printf '%s\n' "$raw" | parse_top)
  fi
  if [ -z "$parsed" ]; then
    raw=$(runs shell dumpsys cpuinfo)
    parsed=$(printf '%s\n' "$raw" | parse_cpuinfo)
  fi
  printf '%s\n' "$parsed"
}

is_user_app() {
  case "$1" in
    ""|android|android.*|media.*|vendor.*)
      return 1 ;;
    com.android.*|com.miui.*|com.mi.*|com.xiaomi.*|com.samsung.*|com.sec.*|com.oppo.*|com.coloros.*|com.oplus.*|com.oneplus.*|com.vivo.*|com.bbk.*|com.huawei.*|com.hihonor.*|com.transsion.*|com.realme.*|com.itel.*|com.infinix.*|com.tecno.*|com.sony.*|com.motorola.*|com.lenovo.*|com.zte.*|com.nubia.*|com.meizu.*|com.smartisan.*|com.nokia.*|com.hmdglobal.*|com.asus.*|com.lge.*|com.htc.*)
      return 1 ;;
    com.google.android.gms|com.google.android.gsf|com.google.android.permissioncontroller|com.google.android.webview|com.google.android.ext.*|com.google.android.networkstack.*|com.google.android.apps.nexuslauncher)
      return 1 ;;
    *inputmethod*|com.touchtype.*|com.baidu.input*|com.tencent.qqpinyin)
      return 1 ;;
    com.mediatek.*|com.qti.*|org.codeaurora.*|com.unisoc.*|com.qualcomm.*|com.termux|com.termux.*|com.milink.*|com.lbe.*)
      return 1 ;;
    *) return 0 ;;
  esac
}

sec "${M[sec_cpu]}"
TOP=$(collect_top)
TOP12=$(printf '%s\n' "$TOP" | head -n 12)
while read -r user cpu pid name; do
  [ -n "${user:-}" ] || continue
  resolve_pkg "$user" "$name"
  pkg="${RP_PKG:-$name}"
  ensure_label "$pkg"
  out "$(printf '  %6s%%  %-32s pid %s' "$cpu" "$(app_display "$pkg")" "$pid")"
done <<< "$TOP12"

TERMUX_CPU=""
FACE_CPU=0
while read -r user cpu pid name; do
  [ -n "${user:-}" ] || continue
  resolve_pkg "$user" "$name"
  cpu_i="${cpu%.*}"; [ -z "$cpu_i" ] && cpu_i=0
  case "$RP_PKG" in
    com.termux)
      cur="${TERMUX_CPU%.*}"; [ -z "$cur" ] && cur=0
      [ "$cpu_i" -gt "$cur" ] && TERMUX_CPU="$cpu"
      ;;
    com.miui.face)
      FACE_CPU=$(( FACE_CPU + cpu_i ))
      ;;
  esac
done <<< "$TOP"
if [ -n "$TERMUX_CPU" ]; then
  t_i="${TERMUX_CPU%.*}"; [ -z "$t_i" ] && t_i=0
  [ "$t_i" -ge 20 ] && out "$(printf "${M[termux_note]}" "$TERMUX_CPU")"
fi
[ "$FACE_CPU" -ge 10 ] && out "$(printf "${M[face_note]}" "$FACE_CPU")"

POWER_STATS=$(runs shell dumpsys batterystats --charged)
POWER_LIST=""
if [ -n "$POWER_STATS" ]; then
  POWER_LIST=$(printf '%s\n' "$POWER_STATS" | awk '
    /^[[:space:]]*Estimated power use \(mAh\):/ { f=1; next }
    f && /^[[:space:]]+UID[[:space:]]/ { print; next }
    f && /^    (Capacity:|Global)/ { next }
    f && /^    [A-Za-z]/ { exit }
  ' | while IFS= read -r pl; do
    [[ "$pl" =~ UID[[:space:]]+([A-Za-z0-9_]+):[[:space:]]+([0-9.]+) ]] || continue
    uidtok="${BASH_REMATCH[1]}"
    mah="${BASH_REMATCH[2]}"
    case "$uidtok" in
      u0a[0-9]*) uid_num=$(( 10000 + 10#${uidtok#u0a} )) ;;
      u999a[0-9]*) uid_num=$(( 99900000 + 10000 + 10#${uidtok#u999a} )) ;;
      u0_a[0-9]*) uid_num=$(( 10000 + 10#${uidtok#u0_a} )) ;;
      [0-9]*)
        [ "$uidtok" -ge 10000 ] || continue
        uid_num="$uidtok" ;;
      *) continue ;;
    esac
    pkg="${UID2PKG[$uid_num]:-}"
    [ -n "$pkg" ] && printf '%s %s\n' "$mah" "$pkg"
  done | sort -rn)
fi

sec "${M[sec_power]}"
if [ -z "$POWER_LIST" ]; then
  out "${M[no_power]}"
else
  out "${M[power_note]}"
  POWER8=$(printf '%s\n' "$POWER_LIST" | head -n 8)
  while read -r mah pkg; do
    ensure_label "$pkg"
    out "$(printf '  %8s mAh  %s' "$mah" "$(app_display "$pkg")")"
  done <<< "$POWER8"
fi

sec "${M[sec_wakelock]}"
WL=$(printf '%s\n' "$POWER" | awk '/^Wake Locks: size=/{f=1;next} f{ if ($0 ~ /^  /) print; else exit }')
if [ -z "$WL" ]; then
  out "${M[no_wakelock]}"
else
  while IFS= read -r l; do
    if [[ "$l" =~ WorkSource\{([0-9]+)([[:space:]]+[^}]*)?\} ]]; then
      wuid="${BASH_REMATCH[1]}"
      wrest="${BASH_REMATCH[2]:-}"
      wrest="${wrest#"${wrest%%[![:space:]]*}"}"
      wpkg="${wrest%% *}"
      [ -n "$wpkg" ] || wpkg="${UID2PKG[$wuid]:-}"
      if [ -n "$wpkg" ]; then
        ensure_label "$wpkg"
        wlabel=$(app_label "$wpkg")
        if [ "$wlabel" = "$wpkg" ]; then
          wnew="WorkSource{$wuid $wpkg}"
        else
          wnew="WorkSource{$wuid $wpkg ($wlabel)}"
        fi
        wold="${BASH_REMATCH[0]}"
        l="${l/$wold/$wnew}"
      fi
    fi
    out "  $l"
  done <<< "$WL"
fi

sec "${M[sec_alarm]}"
ALARM_DUMP=$(runs shell dumpsys alarm)
ALARMS=$(printf '%s\n' "$ALARM_DUMP" | awk '/Top Alarms:/{f=1;next} /Alarm Stats:/{exit} f' | sed '/^[[:space:]]*$/d')
if [ -z "$ALARMS" ]; then
  ALARMS=$(printf '%s\n' "$ALARM_DUMP" | awk '/Alarm Stats:/{f=1;next} f && /wakeups?:/ && /^  [^ ]+:[^ ]+ / {print}')
fi
if [ -z "$ALARMS" ]; then
  out "${M[no_alarm]}"
else
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    apkgs=$(printf '%s\n' "$l" | grep -oE '(u?[0-9]+a?[0-9]*:)?[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)+' | sed 's/^[^:]*://' | sort -u)
    while IFS= read -r apkg; do
      [ -n "$apkg" ] && ensure_label "$apkg"
    done <<< "$apkgs"
    aline="$l"
    while IFS= read -r apkg; do
      [ -n "$apkg" ] || continue
      alabel=$(app_label "$apkg")
      [ "$alabel" = "$apkg" ] || aline="$aline [$alabel]"
    done <<< "$apkgs"
    out "  $aline"
  done <<< "$ALARMS"
fi

sec "${M[sec_doze]}"
WHITE=$(runs shell dumpsys deviceidle | awk '/Whitelist user apps:/{f=1;next} f && /^  [A-Za-z]/{exit} f && /^    [A-Za-z0-9_.]+$/{print $1}')
if [ -z "$WHITE" ]; then
  WHITE=$(runs shell cmd deviceidle whitelist | awk -F, '$1=="user"{print $2}')
fi
if [ -z "$WHITE" ]; then
  out "${M[doze_empty]}"
else
  while IFS= read -r pkg; do
    [ -n "$pkg" ] || continue
    ensure_label "$pkg"
    out "  $(app_display "$pkg")"
  done <<< "$WHITE"
fi

sec "${M[sec_crash]}"
CRASH_OUT=$(runs shell logcat -d -b crash -t 200)
[ -z "$CRASH_OUT" ] && CRASH_OUT=$(runs shell logcat -d -b crash)
CRASHES=$(printf '%s\n' "$CRASH_OUT" | grep -c "F DEBUG   : pid:" || true)
ANR_OUT=$(runs shell logcat -d -b main -t 1000 | grep "ANR in")
[ -z "$ANR_OUT" ] && ANR_OUT=$(runs shell logcat -d -b main | grep "ANR in")
ANRS=$(printf '%s\n' "$ANR_OUT" | grep -c "ANR in" || true)
out "$(printf "${M[crash_line]}" "${CRASHES:-0}")"
out "$(printf "${M[anr_line]}" "${ANRS:-0}")"
if [ -n "$ANR_OUT" ]; then
  out "$(printf '%s\n' "$ANR_OUT" | tail -n 3 | sed 's/^/  /')"
fi

declare -A SCORE REASON

add_score() {
  local pkg="$1" pts="$2" why="$3"
  [ -n "$pkg" ] || return 0
  SCORE["$pkg"]=$(( ${SCORE[$pkg]:-0} + pts ))
  if [ -n "${REASON[$pkg]:-}" ]; then
    case "${REASON[$pkg]}" in
      *"$why"*) ;;
      *) REASON["$pkg"]="${REASON[$pkg]}; $why" ;;
    esac
  else
    REASON["$pkg"]="$why"
  fi
}

while read -r user cpu pid name; do
  [ -n "${user:-}" ] || continue
  resolve_pkg "$user" "$name"
  pkg="$RP_PKG"
  is_user_app "$pkg" || continue
  cpu_i="${cpu%.*}"; [ -z "$cpu_i" ] && cpu_i=0
  pts=0
  if [ "$cpu_i" -ge 50 ]; then pts=12
  elif [ "$cpu_i" -ge 20 ]; then pts=8
  elif [ "$cpu_i" -ge 5 ]; then pts=4
  elif [ "$cpu_i" -ge 1 ]; then pts=1
  fi
  [ "$pts" -gt 0 ] && add_score "$pkg" "$pts" "$(printf "${M[reason_cpu]}" "$cpu")"
  if [ "${SCREEN:-true}" = "false" ] && [ "$cpu_i" -ge 1 ]; then
    add_score "$pkg" 3 "${M[reason_screenoff]}"
  fi
done <<< "$TOP"

if [ -n "$WL" ]; then
  while IFS= read -r ws; do
    inner="${ws#WorkSource\{}"
    inner="${inner%\}}"
    wuid=$(printf '%s' "$inner" | awk '{print $1}')
    wpkg=$(printf '%s' "$inner" | awk '{print $2}')
    [ -n "$wpkg" ] || wpkg="${UID2PKG[$wuid]:-}"
    is_user_app "$wpkg" || continue
    add_score "$wpkg" 6 "${M[reason_wakelock]}"
  done < <(printf '%s\n' "$WL" | grep -oE 'WorkSource\{[^}]*\}' | sort -u)
fi

declare -A ALARM_WAKEUPS
if [ -n "$ALARMS" ]; then
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    wake=$(printf '%s' "$l" | grep -oE '[0-9]+ wakeups?' | head -n1 | awk '{print $1}')
    case "${wake:-}" in ''|*[!0-9]*) continue ;; esac
    pkg=$(printf '%s' "$l" | grep -oE 'u?[0-9]+a?[0-9]*:[A-Za-z0-9_.]+' | tail -n1 | sed 's/^[^:]*://')
    [ -n "$pkg" ] || continue
    ALARM_WAKEUPS["$pkg"]=$(( ${ALARM_WAKEUPS[$pkg]:-0} + wake ))
  done <<< "$ALARMS"

  for pkg in "${!ALARM_WAKEUPS[@]}"; do
    is_user_app "$pkg" || continue
    wake=${ALARM_WAKEUPS[$pkg]}
    if [ "${UP_S:-0}" -gt 0 ]; then
      wpd=$(( wake * 86400 / UP_S ))
    else
      wpd=$wake
    fi
    if [ "$wpd" -ge 100 ]; then add_score "$pkg" 6 "$(printf "${M[reason_alarm]}" "$wake" "$wpd")"
    elif [ "$wpd" -ge 50 ]; then add_score "$pkg" 5 "$(printf "${M[reason_alarm]}" "$wake" "$wpd")"
    elif [ "$wpd" -ge 20 ]; then add_score "$pkg" 4 "$(printf "${M[reason_alarm]}" "$wake" "$wpd")"
    elif [ "$wpd" -ge 5 ]; then add_score "$pkg" 3 "$(printf "${M[reason_alarm]}" "$wake" "$wpd")"
    elif [ "$wpd" -ge 1 ]; then add_score "$pkg" 2 "$(printf "${M[reason_alarm]}" "$wake" "$wpd")"
    fi
  done
fi

if [ -n "$WHITE" ]; then
  while IFS= read -r pkg; do
    is_user_app "$pkg" || continue
    add_score "$pkg" 1 "${M[reason_doze]}"
  done <<< "$WHITE"
fi

if [ -n "$POWER_LIST" ]; then
  while read -r mah pkg; do
    [ -n "${pkg:-}" ] || continue
    is_user_app "$pkg" || continue
    mah_i="${mah%%.*}"
    case "$mah_i" in ''|*[!0-9]*) continue ;; esac
    if [ "$mah_i" -ge 20 ]; then pts=10
    elif [ "$mah_i" -ge 10 ]; then pts=7
    elif [ "$mah_i" -ge 5 ]; then pts=4
    elif [ "$mah_i" -ge 2 ]; then pts=2
    elif [ "$mah_i" -ge 1 ]; then pts=1
    else pts=0
    fi
    [ "$pts" -gt 0 ] && add_score "$pkg" "$pts" "$(printf "${M[reason_power]}" "$mah")"
  done <<< "$POWER_LIST"
fi

sec "${M[sec_suspects]}"
if [ ${#SCORE[@]} -eq 0 ]; then
  out "${M[no_suspects]}"
else
  ORDER=$(for k in "${!SCORE[@]}"; do printf '%s %s\n' "${SCORE[$k]}" "$k"; done | sort -rn | awk '{print $2}' | head -n 10)
  for pkg in $ORDER; do
    ensure_label "$pkg"
    printf '  %2d %-5s %s  %s\n' "${SCORE[$pkg]}" "${M[points]}" "$(app_display "$pkg")" "${REASON[$pkg]}" | tee -a "$LOG"
  done
fi

if [ "$MODE" = "watch" ]; then
  sec "$(printf "${M[watch_sec]}" "$WATCH_MIN")"
  declare -A HITS
  N=0
  case "${TEMP:-}" in
    ''|*[!0-9]*) TEMP_MAX=0 ;;
    *) TEMP_MAX="$TEMP" ;;
  esac
  END=$(( SECONDS + WATCH_MIN * 60 ))
  while [ "$SECONDS" -lt "$END" ]; do
    N=$(( N + 1 ))
    TOPW=$(collect_top)
    TMPF="${TMPDIR:-${HOME:-.}}/thermoscope_watch.$$"
    printf '%s\n' "$TOPW" | while read -r user cpu pid name; do
      [ -n "${user:-}" ] || continue
      resolve_pkg "$user" "$name"
      pkg="$RP_PKG"
      is_user_app "$pkg" || continue
      cpu_i="${cpu%.*}"; [ -z "$cpu_i" ] && cpu_i=0
      if [ "${SCREEN:-true}" = "false" ]; then
        [ "$cpu_i" -ge 1 ] && echo "$pkg"
      else
        [ "$cpu_i" -ge 5 ] && echo "$pkg"
      fi
    done > "$TMPF" 2>/dev/null

    while IFS= read -r pkg; do
      [ -n "$pkg" ] || continue
      HITS["$pkg"]=$(( ${HITS[$pkg]:-0} + 1 ))
    done < "$TMPF"
    rm -f "$TMPF"

    T=$(runs shell dumpsys battery | awk -F': ' '/temperature:/{print $2; exit}')
    case "${T:-}" in
      ''|*[!0-9]*) ;;
      *) [ "$T" -gt "$TEMP_MAX" ] && TEMP_MAX="$T" ;;
    esac

    printf '.'
    sleep 30
  done
  echo
  sec "${M[watch_result]}"
  if [ ${#HITS[@]} -eq 0 ]; then
    out "${M[no_watch_hits]}"
  else
    while read -r n pkg; do
      ensure_label "$pkg"
      printf "${M[sample_line]}\n" "$n" "$N" "$(app_display "$pkg")" | tee -a "$LOG"
    done < <(for k in "${!HITS[@]}"; do printf '%s %s\n' "${HITS[$k]}" "$k"; done | sort -rn)
  fi
  if [ "$TEMP_MAX" -gt 0 ]; then
    out "$(printf "${M[temp_max]}" "$(( TEMP_MAX / 10 )).$(( TEMP_MAX % 10 ))")"
  else
    out "${M[temp_na]}"
  fi
  out "${M[watch_tip]}"
fi

if [ "$MODE" = "clean" ]; then
  sec "${M[clean_sec]}"
  out "${M[clean_note]}"
  if [ ${#SCORE[@]} -eq 0 ]; then
    out "${M[clean_none]}"
  else
    ORDER=$(for k in "${!SCORE[@]}"; do printf '%s %s\n' "${SCORE[$k]}" "$k"; done | sort -rn | awk '$1 >= 2 {print $2}')
    if [ -z "$ORDER" ]; then
      out "${M[clean_none]}"
    else
    for pkg in $ORDER; do
      ensure_label "$pkg"
      if ! is_user_app "$pkg" || [ "$pkg" = "com.whatsapp" ]; then
        out "$(printf "${M[skip_protected]}" "$(app_display "$pkg")")"
        continue
      fi
      printf "${M[force_prompt]}" "$(app_display "$pkg")"
      read -r ans || ans=""
      case "$ans" in
        y|Y)
          if run shell am force-stop "$pkg"; then
            out "$(printf "${M[stopped]}" "$(app_display "$pkg")")"
          else
            out "$(printf "${M[stop_failed]}" "$(app_display "$pkg")")"
          fi
          ;;
        q|Q)
          out "${M[quit]}"
          break
          ;;
        *)
          out "$(printf "${M[skipped]}" "$(app_display "$pkg")")"
          ;;
      esac
    done
    fi
  fi
fi

out ""
out "$(printf "${M[done_log]}" "$LOG")"
