# Gotchas

- **The app target runs on the main actor by default.** Any closure that iOS calls on another thread, such as a Core Haptics handler, must be `@Sendable` or `nonisolated`. If it isn't, the app can compile and still crash.
- **`xtool devices` waits forever when no phone is connected.** Use `timeout 10 idevice_id -l` to check.
- **xtool puts a prefix on the installed bundle ID**, such as `XTL-XXXXXXXX.dev.dawit.harakat`. Use the full ID with `xtool launch`.
- **`xtool launch` can fail with `DebugserverClient.Error.unknown`** on iOS 27. The app is still installed. Tap its icon instead.
- **`xtool dev` uses whichever Apple account xtool is signed in to**, and registers the bundle ID there.
- **`swift-build` can crash while planning a build** (signal 11, Swift 6.4.0 on Linux). It is the tool, not the code. Stop it and run the build again.
- **The template `.gitignore` hides `/Packages`.** That line is removed here, because the core package lives there.
- **The attack, decay and release values in Core Haptics are amounts from 0 to 1**, not seconds.
- **Core Haptics curves hold 16 points.** `HapticCurve.split` breaks up longer ones.
- **A drag on something that moves needs global coordinates.** With local ones the view chases its own movement and shakes.
- **سَّ can be typed with its two marks in either order.** Use `Arabic.matches`, never `==`.
- **One Swift `Character` holds a letter and all its marks.** Count and edit marks through `Unicode.Scalar`.
- **xtool links the app as if it were built with the iOS 17 SDK**, because the linker is given the deployment target twice. iOS 27 then draws the old tab bar and buttons, and the App Store checks the same value. `Package.swift` passes the real SDK version to the linker. After an SDK update, change it there and check it on the built app.
- **Shapes flip in a right-to-left layout.** A drawn letter comes out mirrored, which is wrong Arabic. `GlyphShape` sets `layoutDirectionBehavior` to `.fixed`. Any new shape that draws a letter must do the same.
- **A round dot next to a letter reads as part of the letter.** Never use one as a badge. Practised readings get a short bar under them.
- **Two callers of `AppModel.load()` at launch overwrite each other.** `RootView` is the only one that calls it.
- **Seeing a screen from Linux:** a debug build opens any screen from `HARAKAT_SCREEN` or `HARAKAT_PAGE` (see `App/ScreenCheck.swift`), and `pymobiledevice3 developer dvt` can launch it and take the screenshot. The phone needs Developer Mode and Apple's developer disk image mounted.
