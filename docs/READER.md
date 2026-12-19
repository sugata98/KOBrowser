# Reading HTML on the Kobo Libra Colour

This is a **source preview**. Its launcher and Chromium patches depend on one another. Do not mix them with the original 0.1.0 binary. Use the matching Kobo ZIP from a [complete build](BUILDING.md). Back up the old runtime, profile and plugin before installing. The preview has no private articles, credentials or preset domain.

## Open an article

1. Copy trusted UTF-8 HTML files into a folder named `KoboArticles` at the root of the USB drive. Keep any relative assets beside the page. Existing local examples under `.adds/kobrowser/article-test/` also appear in the list.
2. Restart KOReader. Under **Tools → KOBrowser → Reading settings** select an orientation, whether to start fullscreen, an update cap and a cleanup frequency. Changes apply at the next launch.
3. Open **Offline articles**. The browser skips the network check for local files. Use the page buttons to send Page Down and Page Up. If a text field has focus, tap ordinary text first. Reverse the keys in settings if needed.
4. Choose **Full screen** from the browser menu. Tap the upper-left corner of the page to restore the toolbar. Exit with × before connecting USB.

The layout is recalculated for portrait, clockwise landscape or counterclockwise landscape at startup. Exit to change orientation. This version does not follow the accelerometer while Chromium is running.

**Hosted library** opens the HTTPS URL saved under **Set library URL**. It does not upload files, configure DNS, store passwords or create a hosting account. You can skip hosting entirely. This browser runs with Chromium sandboxing disabled. Use trusted files and sites only. Keep account sign-in in a supported, sandboxed browser.

## Screen and power

- **Balanced** waits for about a third of a screen of accumulated swipe distance or one page key, then a one-second pause. The minimum interval is six seconds. **Frequent** uses a fifth of a screen and three seconds. **Light** waits for two screens or two page keys and twelve seconds. **Manual** disables the automatic flash. Swipe travel is an estimate of movement, not a measurement of document pixels.
- **Clear ghosting** in the browser menu requests an immediate cleanup. The optional black and white cycle saves the current pixels, paints two solid passes and restores the image with a full flash. Turn it off for a single full refresh. Detailed controls require the bundled FBInk library.
- **Page refresh limit** groups display updates at 2, 4 or 8 FPS or lets the panel set the pace. This limits page refreshes only. JavaScript timers, animation computation, keyboard and forced refreshes have separate timing.
- **Sleep** asks Chromium to close, releases touch and lets KOReader suspend. Wake opens the most recently recorded file or HTTPS address. This is a reload. In-memory animation state, unsaved forms and scroll position on arbitrary websites can be lost. The Kindle and NickelMenu launches retain upstream power behaviour.
- **Progress** uses a working copy in the browser profile and local storage keyed by the original path. It restores a pixel position or a proportional position if the page height changes. The original file stays untouched. The working copy remains during sleep and is removed on normal exit. Browser storage must be writable. Scripts blocked by a content policy, files over 8 MiB, files without an explicit head tag and the unmodified test fixtures do not get progress injection.

## Validation

Run from the repository root with a C++17 compiler and LuaJIT.

```sh
c++ -std=c++17 -Ibuild/ozone-fbdev/ui/ozone/platform/fbdev tests/reader.cc -o /tmp/kobrowser-geometry
/tmp/kobrowser-geometry
luajit tests/session.lua
sh -n package/kobrowser/run.sh
bash -n package/build.sh
```

The tests cover coordinate transforms, refresh scheduling and simulated launcher events. A device test still needs to check the following.

1. In each orientation, tap controls near all four corners. Hide and restore the toolbar. Check colours and text while animations run.
2. Press both physical page keys, then press Next twice rapidly. Verify one cleanup after the pause and no repeated flashing on a stationary animation. Try the manual command.
3. Open a local library article, scroll, wait a second and put the device to sleep. Wake, wait for the page, then test touch and buttons. Repeat with the sleep cover and with Wi-Fi disabled.
4. Exit and reopen the article in the other orientation. Check approximate position and links to sections. Test hosted HTML separately on a trusted network.
