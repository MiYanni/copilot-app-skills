---
name: headless-gui-automation
description: Use whenever you run UI or functional tests, take screenshots, record demos, or otherwise automate a desktop, web, or terminal application on the user's machine. The user keeps working on the same PC while you run, so never show windows, send OS keyboard or mouse input, or move focus. Use the framework's headless mode (for example Avalonia.Headless with Skia, Playwright headless) or a container, drive the app through code, render terminals off-screen, and isolate settings in a throwaway folder.
---

# Headless GUI automation

The user works on the same Windows PC while agents run. Anything that opens a visible window, takes focus, or sends keyboard or mouse input takes control away from them, and their typing or clicks can corrupt the run. GUI automation must never use the interactive desktop:

- No visible windows: don't launch the app normally to capture or test it.
- No OS input: no `SendInput`, `SendKeys`, `keybd_event`/`mouse_event`, AutoHotkey, or UI Automation invoke/click patterns against real windows.
- No focus changes, and no screenshots of the desktop or of real windows (`CopyFromScreen`, `PrintWindow`, Snipping Tool, and so on).

If a requirement truly needs the real desktop (for example, the OS file dialog), skip that part and report it instead of taking over the machine. Ask first only if the user explicitly wants a real on-screen run.

## Avalonia apps

Run the app on Avalonia's headless platform with real Skia rendering:

```csharp
AppBuilder.Configure<App>()
    .UseSkia()
    .UseHeadless(new AvaloniaHeadlessPlatformOptions { UseHeadlessDrawing = false })
    .WithInterFont()
    .SetupWithoutStarting();
// Create and show windows, run the scenes, then pump the UI thread:
Dispatcher.UIThread.MainLoop(cancellationToken);
```

- Reference `Avalonia.Headless` (and `Avalonia.Skia`) at the same version as the app's other Avalonia packages, in a separate tool or test project if the app shouldn't ship it.
- Capture a window with `RenderTargetBitmap` and `Render(window)`, then `Save` it as PNG. System fonts and the app's theme render normally.
- Drive the app through code, never OS input: view models and commands, and control properties such as `IsDropDownOpen`, `IsSubMenuOpen`, `SelectedItem`, `Flyout.ShowAt(control)`, and `ScrollIntoView`. Popups, menus, flyouts, and `ShowDialog` windows work headless.
- Track windows the app opens with class handlers for `Window.WindowOpenedEvent` and `Window.WindowClosedEvent`.
- Not possible headless: OS file dialogs, the real OS title bar (draw one as part of a composite image if the screenshot needs it), and hover or cursor states. Skip these and say so.
- Gotcha: a `RenderTargetBitmap` drawn inside another headless render (for example, compositing a window capture into a larger image) comes out at the wrong scale. Save it to PNG and load it back first.
- The app can offer switches such as `--screenshot` or `--headless` that select the headless platform in `Program.Main`. This works with Native AOT.

## Command-line apps

Run the process with redirected stdout and stderr and `CreateNoWindow = true` (no new console window), then render the captured transcript off-screen, for example into a terminal-styled image. Never screenshot a real terminal window.

## Other stacks

- **Web:** Playwright or Puppeteer in headless mode (the default; never `headless: false` or `--headed`).
- **WPF:** render visuals to a bitmap off-screen (`RenderTargetBitmap` on a window that is never shown, or one placed with `ShowActivated = false` far off-screen only as a last resort).
- **WinForms:** `Control.DrawToBitmap` on controls that aren't shown on the desktop.
- **Otherwise:** run the app in a Linux container with Xvfb (`xvfb-run`, capturing with `import` or `xwd`), or in a VM or Windows Sandbox. Docker Desktop on the user's machine can run these containers. Xvfb shows Linux and GTK dialogs, not Windows ones; mention that in the results.

## Isolate the app's state

Point settings, caches, and temp files at a throwaway folder (for example, through the app's environment variables or command-line options), so the run doesn't read or change the user's real settings, recent files, or signed-in accounts. Seed that folder with whatever fixture data the screenshots or tests need.

## Prove it stayed off the desktop

When you build or change the automation, check that it is invisible: while it runs, poll `EnumWindows` for visible top-level windows owned by the process and `GetForegroundWindow` for focus changes, and confirm that nothing appears and focus doesn't move. Report the result.