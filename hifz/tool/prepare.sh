#!/bin/bash
# The speech model is part of the app but too big for this repository: fetched and checked before every build.
set -e
M=android/app/src/main/assets/ear.onnx
S=4767182cd92975869f81a7e32700b14ca2b04e8dc97a15ff220a8697f4639488
mkdir -p "$(dirname $M)"
[ -f $M ] && echo "$S  $M" | sha256sum -c --quiet 2>/dev/null && exit 0
for i in 0 1 2 3; do curl -sfL --retry 4 https://raw.githubusercontent.com/SaadZaghloul22/rt/d336fca2685e8fbf951910d09c1c3e6506e06caf/model.part0$i; done > $M
echo "$S  $M" | sha256sum -c
