#!/usr/bin/env bash
# 将 Release 构建产物打包为未签名 IPA（供 ESign / 爱思助手 / AltStore 等工具自签安装）
set -euo pipefail

APP_PATH="build/Build/Products/Release-iphoneos/HassleKamCN.app"
IPA_NAME="Hassle-Kam-CN-iOS-unsigned.ipa"

if [ ! -d "$APP_PATH" ]; then
  echo "app bundle not found: $APP_PATH" >&2
  exit 1
fi

rm -rf dist Payload
mkdir -p dist Payload
cp -R "$APP_PATH" Payload/
# 清理本地开发残留（如有）
rm -rf Payload/HassleKamCN.app/_CodeSignature Payload/HassleKamCN.app/embedded.mobileprovision || true

zip -q -r -y "dist/$IPA_NAME" Payload
rm -rf Payload

echo "[ipa] built:"
ls -lh dist
