#!/bin/bash
set -eu
cd "$(dirname "$0")"
export LC_ALL=C COPYFILE_DISABLE=1
sdk=${SDK:-$HOME/Downloads/iPhoneOS6.1.sdk}
theos=${THEOS:-$HOME/theos}
mkdir -p obj
sed 's|/Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate|/usr/lib/libsubstrate.dylib|' "$theos/vendor/lib/libsubstrate.tbd" > obj/libsubstrate.tbd
flags=(-arch armv7 -Os -miphoneos-version-min=6.1 -isysroot "$sdk" -Wl,-ld_classic -framework CoreGraphics -framework UIKit -framework Foundation -framework CoreFoundation -lobjc)
clang -Wall -Werror test.c -o obj/test && obj/test
for m in OSECards OSESide; do
    stage=$(mktemp -d obj/pkg.XXXXXX)
    python3 package.py "$m" "$stage"
    target=/Library/MobileSubstrate/DynamicLibraries/$m.dylib
    pref="$stage/Library/PreferenceBundles/$m.bundle/$m"
    clang "${flags[@]}" -dynamiclib -Wl,-install_name,"$target" -Lobj -lsubstrate "$m.m" -o "$stage$target"
    clang "${flags[@]}" -F"$sdk/System/Library/PrivateFrameworks" -framework Preferences -bundle "-DMODULE=@\"$m\"" "-DCONTROLLER=${m}Controller" Prefs.m -o "$pref"
    ldid -S "$stage$target"
    ldid -S "$pref"
    find "$stage" -type d -exec chmod 755 {} +
    version=$(sed -n "s|^Version: ||p" "$stage/DEBIAN/control")
    dpkg-deb -Zgzip --uniform-compression --root-owner-group -b "$stage" "${m}_${version}_iphoneos-arm.deb"
done
