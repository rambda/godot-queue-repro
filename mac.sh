set -euo pipefail
test "$(uname -m)" = "$ARCH"
case "$1" in
prepare)
  mkdir -p results bin
  python3 generate.py
  url=https://github.com/godotengine/godot/releases/download/4.6.3-stable/Godot_v4.6.3-stable
  curl -fsSL --retry 3 "${url}_macos.universal.zip" -o editor.zip
  curl -fsSL --retry 3 "${url}_export_templates.tpz" -o templates.zip
  echo '30630f3e9b11e10b35c1f90ba8814185dcec43fae1a48345159be7552c64bfe8  editor.zip' | shasum -a 256 -c -
  echo '3fbe2c0e2dec9d537ab9ec97bcf8da91dcf23357fc51f67092dd068d839290a8  templates.zip' | shasum -a 256 -c -
  ditto -xk editor.zip .
  unzip -p templates.zip templates/macos.zip > mac.zip
  unzip -p mac.zip macos_template.app/Contents/MacOS/godot_macos_release.universal >bin/stock
  chmod +x bin/stock
  codesign -fs - bin/stock
  g="$PWD/Godot.app/Contents/MacOS/Godot"
  "$g" --headless --path probe --import
  "$g" --headless --path probe --export-pack Pack "$PWD/bin/stock.pck"
  test -s bin/stock.pck
  cp bin/stock.pck bin/fixed.pck
  ;;
baseline)
  python3 watch.py ./bin/stock control anonymous
  tail -3 results/control.csv
  for i in 1 2; do
    code=0
    python3 watch.py ./bin/stock "stock$i" named || code=$?
    echo "$code" >"results/stock$i.status"
    [[ "$code" = 0 || "$code" = 42 ]] || exit "$code"
  done
  ;;
build)
  python3 -m venv "$RUNNER_TEMP/buildenv"
  source "$RUNNER_TEMP/buildenv/bin/activate"
  pip install scons==4.9.1
  git clone --depth=1 --branch 4.6.3-stable https://github.com/godotengine/godot.git "$RUNNER_TEMP/engine"
  root=$PWD
  cd "$RUNNER_TEMP/engine"
  test "$(git rev-parse HEAD)" = 35e80b3a8822a9df9be390814b62f44c0a9c69e8
  cp LICENSE.txt COPYRIGHT.txt "$root/bin/"
  git apply "$root/lock-a.patch"
  curl -fsSL --retry 3 "https://github.com/godotengine/godot-angle-static/releases/download/chromium/7578/godot-angle-static-$ARCH-macos-release.zip" -o angle.zip
  if [[ "$ARCH" = arm64 ]]; then
    hash=9eadd2055f66507e9d74655e7683e068e7e4a9dade5a84bc03d3f5affdfb7b9d
  else
    hash=4e11d10e01b4a5e06f24afbafc3302d7ee3135bd6b076d6f818b1c87a8b18b94
  fi
  echo "$hash  angle.zip" | shasum -a 256 -c -
  unzip -q angle.zip -d angle
  scons angle_libs="$PWD/angle" linkflags="-framework Metal" platform=macos target=template_release arch="$ARCH" vulkan=no metal=no opengl3=yes lto=none debug_symbols=no -j"$(sysctl -n hw.ncpu)"
  cp "bin/godot.macos.template_release.$ARCH" "$root/bin/fixed"
  codesign -fs - "$root/bin/fixed"
  ;;
retest)
  for i in 1 2 3; do python3 watch.py ./bin/fixed "fixed$i" named; done
  python3 watch.py ./bin/fixed patchedcontrol anonymous
  ;;
esac

