# my-atomic &nbsp; [![bluebuild build badge](https://github.com/jsundh/my-atomic/actions/workflows/build.yml/badge.svg)](https://github.com/jsundh/my-atomic/actions/workflows/build.yml)

My personal [BlueBuild](https://blue-build.org/how-to/setup/) images, one per machine:

| Image | Machine | Base |
|---|---|---|
| `ghcr.io/jsundh/my-atomic-l25` | Framework Laptop 13 (AMD) | `bluefin-dx` (GNOME) |
| `ghcr.io/jsundh/my-atomic-c21` | NVIDIA RTX desktop | `bazzite-dx-nvidia` (KDE Plasma) |

## Installation

> [!WARNING]  
> [This is an experimental feature](https://www.fedoraproject.org/wiki/Changes/OstreeNativeContainerStable), try at your own discretion.

To rebase an existing atomic Fedora installation to the latest build:

- From a Universal Blue image (Bluefin, Bazzite), rebase to the signed image and reboot:

  ```sh
  rpm-ostree rebase ostree-image-signed:docker://ghcr.io/jsundh/<image>:latest
  systemctl reboot
  ```

- From any other atomic Fedora image, rebase to the unsigned image and reboot:

  ```sh
  rpm-ostree rebase ostree-unverified-registry:ghcr.io/jsundh/<image>:latest
  systemctl reboot
  ```

  Then rebase to the signed image and reboot again:

  ```sh
  rpm-ostree rebase ostree-image-signed:docker://ghcr.io/jsundh/<image>:latest
  systemctl reboot
  ```

After the reboot, check that `jq '.transports.docker | keys' /etc/containers/policy.json` lists `ghcr.io/jsundh/<image>`.

The `latest` tag will automatically point to the latest build. Each recipe follows its base image's `stable` channel, so Fedora major-version upgrades arrive when the base image moves to them.

On c21 with Secure Boot on, enroll the Universal Blue key so the NVIDIA kernel modules load. Run `ujust enroll-secure-boot-key`, reboot, and in MokManager choose *Enroll MOK* with the password `universalblue`.

## Repository layout

```
recipes/
  <host>.yml            buildable recipe for one machine, named after its hostname
  common/               module lists every recipe includes
  <feature>/            module lists for an optional feature a recipe opts into
files/
  overlays/
    common/             copied onto / in every image
    <host>/             copied onto / in that machine's image, after common/
    <feature>/          copied onto / by that feature's module list
  scripts/              scripts run by the script module
  gschema-overrides/    GNOME defaults compiled by the gschema-overrides module
  <input>/              other build inputs that a script reads
iso/                    live ISO layer, see Live ISO
```

- Only the top level of `recipes/` holds buildable recipes. Subdirectories hold fragments that recipes include with `from-file`, using paths relative to `recipes/`.
- Everything under `files/overlays/` lands on the image root at the same relative path: `files/overlays/c21/etc/xdg/kxkbrc` becomes `/etc/xdg/kxkbrc`. The other directories under `files/` are inputs for a specific module or script; `scripts/` and `gschema-overrides/` have the names BlueBuild requires.
- Put a file in the narrowest place that covers every machine that needs it: `common/` for all of them, `<host>/` for one, a feature directory for something that only comes with that feature.
- A new machine gets its own recipe: copy the closest one, rename it to the new hostname, and add it to the matrix in `.github/workflows/build.yml`. Existing installs keep their image.

## SpaceMouse + Onshape in Firefox

The image ships [spacenavd](https://github.com/FreeSpacenav/spacenavd) (device driver, system service) and a [spacenav-ws](https://github.com/RmStorm/spacenav-ws) user service that serves the 3Dconnexion WebSocket protocol Onshape expects on `wss://127.51.68.120:8181`. A few one-time steps remain per user/Firefox profile:

1. Pair the SpaceMouse in the desktop's Bluetooth settings.
2. In Firefox, install a userscript manager (Tampermonkey/Violentmonkey) and the "Onshape 3D-Mouse on Linux in-page patch" userscript linked from the [spacenav-ws README](https://github.com/RmStorm/spacenav-ws) — it patches Onshape's platform detection so it attempts the driver connection on Linux/Firefox.
3. Visit `https://127.51.68.120:8181` once in Firefox and accept the self-signed certificate (spacenav-ws auto-generates it; the exception is stored per Firefox profile).

Note: the first start of `spacenav-ws.service` downloads the package from PyPI into `~/.cache/uv`; after that it starts offline.

## Game streaming

The c21 image ships [Moonshine](https://github.com/hgaiser/moonshine), a host for [Moonlight](https://moonlight-stream.org/) clients. Each stream runs on a screen of its own at the resolution the client asks for, so the monitors stay as they are. Two steps remain per user:

1. Enable the service: `sudo systemctl enable --now moonshine@$USER`.
2. Pair a client: select the host in Moonlight and type the PIN it shows on the Clients page of `https://localhost:47990`.

`moonshine healthcheck` reports what a stream needs from the host. Run it with the service stopped, because a running service holds the ports that it tests.

To update Moonshine, change the version in [recipes/moonshine/modules.yml](recipes/moonshine/modules.yml).

## Battery charge limit

On Framework laptops, set the charge limit in the BIOS (70%). The EC enforces it on its own, across suspend and reboots. GNOME's "Preserve battery health" is not available: the Linux charge-control path (`cros_charge_control`) is ignored by current Framework EC firmware ([FrameworkComputer/SoftwareFirmwareIssueTracker#85](https://github.com/FrameworkComputer/SoftwareFirmwareIssueTracker/issues/85)).

To charge fully without rebooting into the BIOS, the image ships [`framework_tool`](https://github.com/FrameworkComputer/framework-system):

```sh
sudo framework_tool --charge-limit 100   # allow a full charge
sudo framework_tool --charge-limit 70    # back to the limit
sudo framework_tool --charge-limit       # show the current limit
```

The BIOS value is the persistent one; a limit set with `framework_tool` may not survive a reboot.

## Live ISO

`iso/` layers a live session onto a built image so [titanoboa](https://github.com/ublue-os/titanoboa) can turn it into a bootable USB image. It keeps the image's own kernel (so NVIDIA works), which is not signed with a key a stock firmware trusts: disable Secure Boot before booting it. On a Windows machine with BitLocker, have the recovery key at hand before changing Secure Boot.

Everything runs rootless. The Bazzite base has more layers than Docker allows, so build with the Podman driver. Titanoboa's published container image is not pullable, so build it from source (the commit Bazzite's ISO workflow pins):

```sh
bluebuild build -B podman -I podman -R podman recipes/c21.yml
podman build --cap-add sys_admin --security-opt label=disable \
    --build-arg BASE_IMAGE=localhost/my-atomic-c21:latest_linux_amd64 -t localhost/c21-live iso/

git clone https://github.com/ublue-os/titanoboa.git /tmp/titanoboa
git -C /tmp/titanoboa checkout 5c457c3d0518bd17e754be0fd98a60d29d26abb4
podman build -t localhost/titanoboa /tmp/titanoboa

mkdir -p output
podman run --rm --cap-add sys_admin --security-opt label=disable \
    -v ./output:/output \
    -v ~/.local/share/containers/storage:/usr/lib/containers/storage:ro \
    --mount type=image,source=localhost/c21-live,dst=/rootfs \
    localhost/titanoboa
```

Write `output/*.iso` to a USB stick (16 GB or larger) with Fedora Media Writer or `dd`. The live session logs in as `liveuser` and discards all changes on reboot.

## Verification

These images are signed with [Sigstore](https://www.sigstore.dev/)'s [cosign](https://github.com/sigstore/cosign). You can verify the signature by downloading the `cosign.pub` file from this repo and running the following command:

```bash
cosign verify --key cosign.pub ghcr.io/jsundh/<image>
```
