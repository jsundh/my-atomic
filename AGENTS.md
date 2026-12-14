# AGENTS.md

## Repository

This repository defines custom BlueBuild OS images (Fedora Atomic / Universal Blue), one recipe per machine, named after its hostname. [README.md](README.md) lists the machines and covers installation and per-user setup.

## Validation

```sh
bluebuild validate recipes/<host>.yml   # validate after recipe changes
bluebuild generate recipes/<host>.yml   # render the Containerfile for inspection
bluebuild build recipes/<host>.yml      # full local build; requires a container runtime
```

There is no test suite. Recipe validation checks configuration, not package installation or runtime behavior. Image builds run through `.github/workflows/build.yml`; desktop and hardware behavior needs verification on a running system. The generated `Containerfile` is gitignored.

An `/etc` file changed on the running system shadows the image's version after an upgrade. Before verifying an `/etc` change from the image, check that the host has no local copy of that file.

## Architecture

Where recipes, fragments and files belong is described in [README.md § Repository layout](README.md#repository-layout); follow it when adding files. A constraint on a single file is a comment in that file.

Modules execute in recipe order. Trust-store regeneration must run after CA files are copied, and service enablement must run after custom unit files are installed.

## Conventions

- Follow `.editorconfig` for formatting.
- `image-version: stable` follows the upstream stable channel; it does not pin a Fedora major version.
- Add new recipes to the `matrix.recipe` array in `.github/workflows/build.yml`.
- Image signing uses the `SIGNING_SECRET` repository secret. Never commit private signing keys; `cosign.pub` is the public key.
