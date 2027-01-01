# FFNx-wine

The [Wine](https://www.winehq.org/) build used to compile [FFNx](https://github.com/julianxhokaxhiu/FFNx) on macOS and Linux.

## How it fits together

FFNx is a Windows project, built with CMake, MSVC and vcpkg. On macOS and Linux those Windows tools run under Wine.

| Part | Where | Provides |
|---|---|---|
| Wine | This repository | Patched Wine archives, published as GitHub releases. |
| Build environment | [FFNx `.wine`](https://github.com/julianxhokaxhiu/FFNx) | MSVC, the Windows build tools, the Wine prefix and the CMake wrapper. |

This repository contains no Microsoft software.

## Patches

The base is unmodified upstream Wine source. Patches 0001 to 0003 work around Rosetta, which runs x86 programs on Apple Silicon. Patches 0004 to 0007 speed up builds:

| Patch | Purpose |
|---|---|
| [0001](patches/0001-wow64cpu-rosetta2-far-return.patch) | Prevents 32-bit programs from hanging. Taken from CrossOver 26.3.0 ([Wine bug 60034](https://bugs.winehq.org/show_bug.cgi?id=60034)). |
| [0002](patches/0002-ntdll-commit-cygwin-stacks-under-rosetta.patch) | Prevents Cygwin and MSYS2 programs from hanging. macOS only. |
| [0003](patches/0003-ntdll-serialize-fork-with-register-reads.patch) | Prevents a deadlock when a process starts children, as MSBuild does. macOS only. |
| [0004](patches/0004-win32u-load-the-font-list-on-first-use.patch) | Shortens process startup by loading FreeType and fonts only when a program first uses them. |
| [0005](patches/0005-ntdll-find-the-system-time-zone-on-macos.patch) | Shortens process startup by finding the system time zone instead of searching all Windows time zones. macOS only. |
| [0006](patches/0006-ntdll-spawn-processes-without-forking-on-macos.patch) | Shortens process creation by spawning the new process instead of forking the current one. Intel macOS builds only. |
| [0007](patches/0007-ntdll-cache-volume-information-for-a-second.patch) | Speeds up file checks, mostly in MSYS2 tools, by reusing drive information for up to a second. |

## Releases

Each release is tagged `<Wine version>-<revision>`, for example `12.0-rc3-1`, and contains:

- `wine-<Wine version>-ffnx-macos-x86_64.tar.xz`
- `wine-<Wine version>-ffnx-linux-x86_64.tar.xz`
- `SHA256SUMS`

Download a specific release and verify its checksum:

```
https://github.com/julianxhokaxhiu/FFNx-wine/releases/download/<tag>/<file>
```

Both archives unpack to a `wine` directory. Run it with `wine/bin/wine`.

- **macOS:** FreeType and GnuTLS are included. Apple Silicon requires Rosetta.
- **Linux:** built on Ubuntu 24.04. FreeType, GnuTLS and the X11 libraries come from the system.

## Pipeline

The [build workflow](.github/workflows/build.yml) builds both archives on every pull request and push to the default branch. A push to the default branch also publishes a release, unless one with the same tag already exists.

## Update Wine

1. Run `./bump.sh <version>`, for example `./bump.sh 12.0`. It downloads the source, checks that the patches apply and updates [version.env](version.env).
2. Commit and push.

If a patch no longer applies, update it first. Remove it if Wine now includes the fix.

To release the same Wine version again, for example after changing a patch, increase `REVISION` in `version.env`.

## Build locally

This is optional, as the pipeline builds the releases.

```sh
./build.sh
```

The archive is written to `build/dist`. macOS requires Xcode Command Line Tools. Linux requires an x86_64 host and the packages listed in the workflow. Remove `build` after changing a patch.

## License

Wine and these patches are licensed under the GNU Lesser General Public License, version 2.1 or later.
