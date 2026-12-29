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
> Soffit is in development. There is nothing to install yet.

## What the first version covers

- A switch for each app that shows or hides its icons
- One click or a keyboard shortcut to show everything
- A timer that hides the icons again
- An option to start Soffit when you log in

## How it works

Menu bar apps used to hide icons with a very wide invisible spacer that pushed them off the screen. macOS 27 drops a spacer that is too wide, so that method stopped working.

Soffit takes a different route. It finds the icons through Accessibility, then gives macOS a list of the apps that may appear in the menu bar. When you want everything back, Soffit withdraws the list.

That route has limits:

- macOS hides all the icons of an app together. You cannot hide only one of them.
- The clock and Control Center always stay in view.
- The list relies on a private macOS framework. A macOS update can break it, and Soffit cannot be in the App Store.

## Why the name

A soffit is the underside of a roof's overhang. It is a quiet strip along the top edge, which is what a menu bar should be.

## License

[MIT](LICENSE)
