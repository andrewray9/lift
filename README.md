# Lift — local workout tracker (iOS 12, jailbroken)

Fully offline. All data lives in `Application Support/Lift/lift.json` on the device.

## Build
1. Push this folder to a GitHub repo (keep `.github/workflows/build.yml`).
2. Actions tab -> "Build deb" -> download the `Lift-deb` artifact.
3. Install `Lift.deb` with Filza/dpkg; the postinst runs `uicache`.

The project is generated with XcodeGen from `project.yml`.
