#!/bin/bash
set -eu
cd "$(dirname "$0")/../.."
sdk=${SDK:-$HOME/Downloads/iPhoneOS6.1.sdk}
mkdir -p obj
for name in list geometry;do
  clang -Os -arch armv7 -miphoneos-version-min=6.1 -isysroot "$sdk" -Wl,-ld_classic -F"$sdk/System/Library/PrivateFrameworks" -framework CoreGraphics -framework UIKit -framework Foundation -framework CoreFoundation -framework Preferences -framework SpringBoardServices -lobjc tests/adaptive/$name.m -o obj/modes-$name
  ldid -S obj/modes-$name
done
