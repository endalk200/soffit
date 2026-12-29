#!/bin/bash
# Builds build/Soffit.app from the release executable and the brand files.
# SIGN_IDENTITY names a code signing identity. Without one, the signature is
# ad hoc, which is enough for the Mac that built the app.
set -euo pipefail
cd "$(dirname "$0")/.."

app=build/Soffit.app
iconset=build/AppIcon.iconset

swift build --configuration release --product Soffit
bin=$(swift build --configuration release --show-bin-path)

mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$iconset"

# soffit-icon-1024.png is the render of soffit-icon.svg.
render() {
  sips --resampleHeightWidth "$2" "$2" assets/brand/soffit-icon-1024.png \
    --out "$iconset/icon_$1.png" >/dev/null
}
for size in 16 32 128 256 512; do
  render "${size}x${size}" "$size"
  render "${size}x${size}@2x" "$((size * 2))"
done
iconutil --convert icns --output "$app/Contents/Resources/AppIcon.icns" "$iconset"

install -m 755 "$bin/Soffit" "$app/Contents/MacOS/Soffit"
install -m 644 App/Info.plist "$app/Contents/Info.plist"
install -m 644 assets/brand/soffit-mark.svg LICENSE "$app/Contents/Resources/"

codesign --force --sign "${SIGN_IDENTITY:--}" "$app"
codesign --verify --strict "$app"
echo "Built $app"
