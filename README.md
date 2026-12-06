# EasyTier iOS/macOS Client

> **iOS 15 fork (TrollStore)**: this repository is a mirror of
> [EasyTier/EasyTier-iOS](https://github.com/EasyTier/EasyTier-iOS) (GPL-3.0)
> with the deployment target lowered from iOS 16.0 to **iOS 15.0**, so the
> ad-hoc-signed Nightly IPA actually launches on iOS 15.x TrollStore devices
> (e.g. iPhone 13 Pro on 15.7). Upstream IPAs embed `minos=16.0` in every
> Mach-O, so iOS 15 launchd refuses to spawn the process — it appears as an
> instant crash after a successful TrollStore install.
>
> All iOS 16+ SwiftUI/Foundation APIs used upstream (`NavigationStack`,
> `LabeledContent`, Form grouping, `.tint`, `String(localized:)`, App Intents
> in the widget, …) are gated behind availability-checked compatibility
> wrappers. See commit history for details. Downloads: Actions artifacts of
> the `Nightly` workflow, or the rolling `nightly` GitHub Release here.

[简体中文](README_CN.md) | [English](README.md)

iOS/macOS native client application for EasyTier, a decentralized virtual private network solution.

### Overview

This is an iOS/macOS client for EasyTier VPN. It provides a user-friendly interface to connect to EasyTier networks on iOS/macOS devices, with support for Network Extension framework for system-level VPN integration.

### Screenshots

![Screenshots](Assets/screenshots.jpg)

### Installation

Available on the App Store (except for China mainland region):

<a href="https://apps.apple.com/app/easytier/id6788989728">
  <img src="https://developer.apple.com/assets/elements/badges/download-on-the-app-store.svg" alt="Download on the App Store" height="40">
</a>

### Nightly TrollStore build

On every push to `main`, the repository updates a credentials-free nightly Release IPA for TrollStore. The app and its extensions are ad-hoc signed with their required Network Extension and App Group entitlements.

### License

GNU General Public License v3.0 - See [LICENSE](LICENSE) file

### Project Links

- EasyTier: [EasyTier/EasyTier](https://github.com/EasyTier/EasyTier)
