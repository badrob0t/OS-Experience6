#!/bin/bash
set -eu
export LC_ALL=C
THEOS=${THEOS:-$HOME/theos}
SDK=${SDK:-$HOME/Downloads/iPhoneOS6.1.sdk}
mkdir -p obj
"$THEOS/bin/logos.pl" Hooks.xm > obj/Hooks.mm
flags=(-arch armv7 -miphoneos-version-min=6.1 -isysroot "$SDK" -F"$SDK/System/Library/PrivateFrameworks")
for f in $(awk '/^OSExperience_FILES =/{for(i=3;i<=NF;i++) print $i}' Makefile); do
  if [[ "$f" == Hooks.xm ]]; then f=obj/Hooks.mm; fi
  out=obj/$(basename "$f").o
  clang "${flags[@]}" -I. -F"$THEOS/vendor/lib" -I"$THEOS/vendor/include" -include "$THEOS/Prefix.pch" -Os -fno-objc-arc -c "$f" -o "$out" || exit 1
done
sed 's|/Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate|/usr/lib/libsubstrate.dylib|' "$THEOS/vendor/lib/libsubstrate.tbd" > obj/libsubstrate.tbd
clang++ "${flags[@]}" -Wl,-ld_classic -dynamiclib -Wl,-install_name,/Library/MobileSubstrate/DynamicLibraries/OSExperience.dylib -Lobj -lsubstrate -lobjc -framework Foundation -framework UIKit -framework QuartzCore -framework CoreGraphics -framework IOKit -framework Security -framework AppSupport -framework GraphicsServices -framework BackBoardServices obj/*.o -o obj/OSExperience.dylib
stage=$(mktemp -d obj/pkg.XXXXXX)
cp -R layout/ "$stage/"
dest="$stage/Library/MobileSubstrate/DynamicLibraries"
mkdir -p "$dest" "$stage/usr/share/doc/com.eswick.osexperience"
cp LICENSE "$stage/usr/share/doc/com.eswick.osexperience/copyright"
cp obj/OSExperience.dylib "$dest/"
ldid -S "$dest/OSExperience.dylib"
plutil -convert xml1 -o "$dest/OSExperience.plist" OSExperience.plist
find "$stage" -type d -exec chmod 755 {} +
find "$stage" -type f -exec chmod 644 {} +
chmod 755 "$dest/OSExperience.dylib"
COPYFILE_DISABLE=1 dpkg-deb -Zgzip --uniform-compression --root-owner-group -b "$stage" OSExperience-0.8.0-ios613-armv7.deb
