#!/bin/bash
set -eu
cd "$(dirname "$0")/../.."
SDK=${SDK:-$HOME/Downloads/iPhoneOS6.1.sdk}
mkdir -p obj/bench
flags=(-Os -arch armv7 -miphoneos-version-min=6.1 -isysroot "$SDK" -Wl,-ld_classic)
frameworks=(-framework Foundation -framework UIKit -framework QuartzCore -framework CoreGraphics -framework CoreFoundation -lobjc)
clang "${flags[@]}" tests/perf/sample.c -o obj/bench/sample
clang "${flags[@]}" -I. -include UIKit/UIKit.h "${frameworks[@]}" tests/perf/blur.m launchpad/UIImage+StackBlur.m -o obj/bench/blur
clang "${flags[@]}" -I. -include UIKit/UIKit.h -Wno-incomplete-implementation -Wno-protocol -Wno-objc-property-implementation "${frameworks[@]}" tests/perf/bench.m missioncontrol/OSPaneThumbnail.m missioncontrol/OSThumbnailPlaceholder.m UIImage+Extensions.m -o obj/bench/thumb
clang "${flags[@]}" -I. -include UIKit/UIKit.h -Wno-incomplete-implementation -Wno-protocol -Wno-objc-property-implementation "${frameworks[@]}" tests/perf/pan.m OSWindow.m missioncontrol/OSThumbnailWrapper.m -o obj/bench/pan
for name in sample blur thumb pan; do ldid -S "obj/bench/$name"; done
