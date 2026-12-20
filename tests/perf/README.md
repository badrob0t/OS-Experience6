# iPad 3 microbenchmarks

Run `bash tests/perf/build.sh` from the source root with the SDK and tools in BUILD.txt.
The signed ARMv7 programs are in obj/bench. Run them separately on a jailbroken
iPad. They are not part of the package. To compare with Port 2, copy this tests
directory into a checkout of v1.0.7-2 and repeat the build.

* pan invokes the window drag handler with simulated coordinates and a mock controller.
  Port 2 produced 0.325 scale on the desktop and after cancellation in overview.
  Perf2 preserved 1.0 on the desktop and restored 0.5 after cancellation in overview.
  This test bypasses physical button handling and gesture recognition.
* thumb uses the actual thumbnail update method, placeholder and deallocator
  with a plain synthetic desktop, image view and no windows. It skips the full
  SpringBoard initializer. Two warmups precede three batches of 20 iterations.
  Each iteration drains the main queue. The release counter includes warmups.
* blur uses a synthetic, opaque 1536 × 2048 wallpaper and radius 50. The
  resident set is sampled every 2 ms, so the reported peak is approximate.
* sample takes a duration in seconds and one or more process IDs. It prints
  the timebase followed by PID, clock ticks, RSS bytes, CPU ticks and threads.
  These are totals for the entire process. Do not attribute them to a single tweak.

The tab-separated measurements cover three alternating runs per variant.
Thumbnail times use the final comparison. Wallpaper times use the three paired
blur runs. Post-restart measurements start 18 seconds after stopping backboardd.
