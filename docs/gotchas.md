# Gotchas

- **The app target runs on the main actor by default.** Any closure that iOS calls on another thread, such as a Core Haptics handler, must be `@Sendable` or `nonisolated`. If it isn't, the app can compile and still crash.
- **`xtool devices` waits forever when no phone is connected.** Use `timeout 10 idevice_id -l` to check.
- **xtool puts a prefix on the installed bundle ID**, such as `XTL-XXXXXXXX.dev.dawit.harakat`. Use the full ID with `xtool launch`.
- **`xtool launch` can fail with `DebugserverClient.Error.unknown`** on iOS 27. The app is still installed. Tap its icon instead.
- **`xtool dev` uses whichever Apple account xtool is signed in to**, and registers the bundle ID there.
- **`swift-build` can crash while planning a release build** (signal 11, Swift 6.4.0 on Linux). It is the tool, not the code. Stop it and run the build again.
- **The template `.gitignore` hides `/Packages`.** That line is removed here, because the core package lives there.
- **The attack, decay and release values in Core Haptics are amounts from 0 to 1**, not seconds.
- **Core Haptics curves hold 16 points.** `HapticCurve.split` breaks up longer ones.
- **A drag on something that moves needs global coordinates.** With local ones the view chases its own movement and shakes.
- **سَّ can be typed with its two marks in either order.** Use `Arabic.matches`, never `==`.
- **One Swift `Character` holds a letter and all its marks.** Count and edit marks through `Unicode.Scalar`.
