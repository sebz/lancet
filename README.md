<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/logo-dark.svg">
  <img src="assets/logo-light.svg" alt="Lancet logo" width="96">
</picture>

# Lancet

A small screenshot tool for Windows, written in [Blood](https://blood-lang.org/). A lancet is the blade used to take a blood sample.

Run `lancet.exe` once. It takes a first picture, then stays in the background: press <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>PrtSc</kbd> to take another. The screen freezes and dims, then:

| Action | Takes |
| --- | --- |
| Drag | A region |
| Click a window | That window, whole, even if another one covers part of it |
| Click the desktop | The full screen |
| <kbd>F</kbd> | The full screen, from anywhere |
| <kbd>Esc</kbd> or right-click | Nothing, it cancels |

The picture is copied to the clipboard and saved to `Snips` on your Desktop. To save it elsewhere, pass a path: `lancet.exe C:\shots\one.png`. Lancet then takes that one picture and exits.

While Lancet stays, its icon is in the tray, near the clock. Click it for:

- **Start with Windows**: Lancet starts when you sign in, without taking a picture. If you move `lancet.exe`, turn this on again.
- **Quit Lancet**

Exit codes with a path: 0 saved and copied, 1 cancelled, 2 failed.

## Build

You need Windows x86-64, Blood 0.0.30 and LLVM (clang and lld). Blood's Windows support is experimental.

```powershell
$env:PATH = "C:\path\to\blood\bin;C:\path\to\llvm\bin;$env:PATH"
$env:BLOOD_CC = "C:\path\to\llvm\bin\clang.exe"
powershell -ExecutionPolicy Bypass -File build.ps1
```

`build.ps1` checks, tests, lints and builds `lancet.exe`.

`e2e.ps1` tests the built app on a random pattern. It takes over the screen, mouse, keyboard and clipboard for about a minute:

```powershell
powershell -STA -ExecutionPolicy Bypass -File e2e.ps1
```

GitHub Actions runs both on every pull request and on `main`.

## Release

Change the `version` in `package.blood` and merge it to `main`. GitHub Actions tests it, creates the tag and publishes the release.

## Known limits

- The hover preview shows what is on the screen, so a covered window only appears whole in the final picture.
- If a covered window is frozen or Windows cannot draw it, you get its visible pixels.
- More than one monitor is not tested.
- If another program already uses <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>PrtSc</kbd>, Lancet says so, takes one picture and exits.
- A failed save shows no message when the app is started with a double-click.
- Windows Defender's Controlled folder access can block saving to protected folders.

## Licence

[MIT](LICENSE)
