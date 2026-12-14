# AGENTS.md

## Repository

This repository defines custom BlueBuild OS images (Fedora Atomic / Universal Blue), one recipe per machine, named after its hostname:

- `recipes/l25.yml`: Framework Laptop 13 (AMD), based on Bluefin DX (GNOME).
- `recipes/c21.yml`: NVIDIA RTX desktop, based on Bazzite DX NVIDIA (KDE Plasma).

Modules shared by both live in `recipes/common/` and are included with `from-file`. Installation and per-user setup are documented in `README.md`.

## Validation

```sh
bluebuild validate recipes/<host>.yml   # validate after recipe changes
bluebuild generate recipes/<host>.yml   # render the Containerfile for inspection
bluebuild build recipes/<host>.yml      # full local build; requires a container runtime
```

There is no test suite. Recipe validation checks configuration, not package installation or runtime behavior. Image builds run through `.github/workflows/build.yml`; desktop and hardware behavior needs verification on a running system. The generated `Containerfile` is gitignored.

## Architecture

Where recipes, fragments and files belong is described in [README.md § Repository layout](README.md#repository-layout); follow it when adding files. Modules execute in recipe order. Trust-store regeneration must run after CA files are copied, and service enablement must run after custom unit files are installed.

- `files/gschema-overrides/` contains GNOME defaults compiled by the `gschema-overrides` module (l25 only).
- `files/overlays/c21/etc/xdg/kxkbrc` sets the KDE keyboard layout and Caps Lock as Control as system-wide defaults; per-user changes in `~/.config` take precedence.
- `iso/` turns a built image into a live ISO via titanoboa; see `README.md`.
- `recipes/verimark/*.yml` build a patched libfprint for the Kensington VeriMark Desktop reader in a separate stage. Only fprintd loads it, via `files/overlays/verimark/`. The stage's `from:` must match the base image of the recipe that includes it (currently c21).
- `files/overlays/common/etc/1password/custom_allowed_browsers` lets the 1Password extension in a Flatpak browser reach the desktop app: the browser starts the app's helper through `xdg-native-messaging-proxy`, which 1Password rejects unless it is listed there.
- `files/overlays/common/usr/share/xkeyboard-config-2/symbols/us` is an upstream keyboard-symbols file with a custom `dvorak` variant. Keep edits within that variant and preserve the `usr/share/xkeyboard-config-2/` destination path.
- `files/overlays/common/usr/lib/systemd/user/spacenav-ws.service` pins the SpaceMouse WebSocket bridge version in its `uvx` command. Browser setup is documented in `README.md`.
- Locally modified `/etc` files can shadow image defaults on upgrades; account for this when verifying configuration changes such as `files/overlays/common/etc/spnavrc`.

## Conventions

- Follow `.editorconfig` for formatting.
- `image-version: stable` follows the upstream stable channel; it does not pin a Fedora major version.
- Add new recipes to the `matrix.recipe` array in `.github/workflows/build.yml`.
- Image signing uses the `SIGNING_SECRET` repository secret. Never commit private signing keys; `cosign.pub` is the public key.
