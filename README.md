<h1 align="center">
  <img src="assets/brand/readme/banner.svg" alt="Soffit. A calmer menu bar for your Mac." width="750">
</h1>

<p align="center">
  <img src="assets/brand/readme/badge-macos.svg" alt="macOS 27">
  <img src="assets/brand/readme/badge-swift.svg" alt="Swift">
  <img src="assets/brand/readme/badge-dev.svg" alt="In development">
</p>

Soffit is a native Mac app that hides the menu bar icons you rarely need. You choose the apps that stay in view. One click shows the rest, and one click hides them again.

> [!NOTE]
> Soffit is in development. There is no download yet, but you can [build it from source](#build-and-run).

## What it does

- Lists the apps with menu bar icons, with a switch for each one
- Shows everything with one click or a keyboard shortcut, and hides it again the same way
- Hides the icons again by itself after a delay that you choose
- Starts when you log in, if you want it to

## Build and run

You need macOS 27 and Xcode 27.2 or later.

1. Build Soffit, copy it to your Applications folder, and open it:

   ```sh
   make install
   ```

2. In the Soffit window, click **Open System Settings**. It opens the list **System & App Protection Override**. Before macOS 27.3, the list is called **Device Control and Data Access**.
3. Click **+**, choose Soffit from the Applications folder, choose **Override System Protections**, and confirm. The list of apps in Soffit fills in. The menu bar flickers once while Soffit looks for icons that macOS has moved out of view.
4. Turn off the switch of each app you want to hide.

Soffit has to run from the Applications folder. From any other folder, macOS would hide Soffit's own icon together with the others, so Soffit refuses to hide anything there.

macOS describes this permission as full control of your Mac, because it has no smaller one for reading the menu bar. Soffit uses it to see which apps have icons, and to press the clock for you while icons are hidden. If you choose **Choose Apps** instead, Soffit lists only the apps you pick, and the clock may not open Notification Center while icons are hidden.

macOS ties the permission to the app's signature. Without a signing identity, each build has a new signature. After you install a new build, select Soffit in the list, remove it with **−**, and add it again. To keep the permission between builds, sign with your own identity: `make install SIGN_IDENTITY="Apple Development"`.

## Use Soffit

| To do this | Do this |
| --- | --- |
| Show the hidden icons, or hide them again | Click Soffit's icon, or press ⌃⌥⌘M |
| Open the settings | Right-click Soffit's icon and choose **Settings…**, or open Soffit again |
| Move Soffit's icon | Hold ⌘ and drag it |

You can change the shortcut and the delay in the settings. The delay is 10 seconds at first. While you use the menu bar, Soffit waits before it hides the icons.

If you quit Soffit, or if it crashes, every icon comes back.

## How it works

Menu bar apps used to hide icons with a very wide invisible spacer that pushed them off the screen. macOS 27 drops a spacer that is too wide, so that method stopped working.

Soffit takes a different route. It finds the icons through the macOS Accessibility API, then gives macOS a list of the apps that may appear in the menu bar. When you want everything back, Soffit withdraws the list.

That route has limits:

- macOS hides all the icons of an app together. You cannot hide only one of them.
- Soffit leaves Apple's own icons alone. To hide Wi-Fi or Battery, use **System Settings › Menu Bar**.
- While Soffit hides any app, macOS also hides the icons of apps that run from outside the Applications folder. Soffit marks those apps in its list.
- Showing the hidden icons cannot make room for them. If your menu bar is full, macOS keeps some behind its own **«** button.
- While icons are hidden, macOS ignores clicks on the clock. Soffit passes them on, so Notification Center still opens. That needs the permission from the setup, and Soffit opens its window at launch if the permission is missing. The hidden icons can appear for a moment when it does.
- The list relies on a private macOS framework. A macOS update can break it, and Soffit cannot be in the App Store. If the framework stops working, Soffit leaves every icon in view and tells you.

## Work on the code

| Command | What it does |
| --- | --- |
| `make build` | Builds `build/Soffit.app` |
| `make test` | Runs the tests |
| `make lint` | Checks the formatting and style |
| `make format` | Formats the code |
| `make check` | Runs lint, test, and build |

Soffit uses only the tools in Xcode and has no other dependencies. The code has three parts:

- `Sources/MenuBarShim` is the only code that calls the private framework.
- `Sources/SoffitCore` decides which apps may appear, and when. Its tests use a fake menu bar and never touch yours.
- `Sources/Soffit` is the app: the icon, the settings window, and everything that talks to macOS.

## Why the name

A soffit is the underside of a roof's overhang. It is a quiet strip along the top edge, which is what a menu bar should be.

## License

[MIT](LICENSE)
