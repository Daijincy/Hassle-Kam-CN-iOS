#!/usr/bin/env bash
# 准备 App 图标与界面素材（从素材包下载并校验 md5，解压到工程资源目录）
set -euo pipefail

ASSET_URL="https://aka.doubaocdn.com/s/GWDn7DP18u"
EXPECTED_MD5="f6805abc0cf53f1c1348cce0c0bb07ec"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "[assets] downloading assets bundle ..."
curl -fL --retry 4 --retry-delay 2 --max-time 240 -o "$TMP/assets.zip" "$ASSET_URL"

if command -v md5 >/dev/null 2>&1; then
  MD5="$(md5 -q "$TMP/assets.zip")"
else
  MD5="$(md5sum "$TMP/assets.zip" | awk '{print $1}')"
fi
echo "[assets] md5=$MD5"
if [ "$MD5" != "$EXPECTED_MD5" ]; then
  echo "[assets] checksum mismatch, expected $EXPECTED_MD5" >&2
  exit 1
fi

mkdir -p "$TMP/out" HassleKamCN/Resources HassleKamCN/Assets.xcassets/AppIcon.appiconset
unzip -q -o "$TMP/assets.zip" -d "$TMP/out"

# 应用图标（与安卓版 ic_fg / ic_icon_default 同源，1024x1024）
cp "$TMP/out/AppIcon.png" HassleKamCN/Assets.xcassets/AppIcon.appiconset/AppIcon.png
cp "$TMP/out/AppIcon.png" HassleKamCN/Resources/AppIconPreview.png

for f in hb_wordmark.png hb_wordmark_tag.png hb_wordmark_vec.pdf xpan_logo_vec.pdf luna_wordmark_vec.pdf \
         xpan_logo_dark.png luna_wordmark_dark.png x2d_wordmark.png \
         yume_wordmark_white.png x2d_engrave.png x2d_shutter.png cam_x2d.png cam_xpan.png \
         x2d_leather.png sample_xpan.jpg sample_x2d.jpg intro_night.jpg sample_cat.jpg \
         xpan_mech.ttf intro_luna_fr.mp4 intro_starburst.mp4 \
         shutter_classic.wav shutter_mech_hq.wav shutter_oppo.wav curtain.wav x2d_curtain.wav \
         focus_click.wav filter_tick.wav lens_shutter_open.wav lens_shutter_close.wav \
         selftimer_run.wav sfx_dot_drop.wav luna_frame_ai.wav luna_frame_locked.wav; do
  if [ -f "$TMP/out/$f" ]; then
    cp "$TMP/out/$f" HassleKamCN/Resources/
  else
    echo "[assets] warning: missing $f" >&2
  fi
done

echo "[assets] done:"
ls -la HassleKamCN/Resources
