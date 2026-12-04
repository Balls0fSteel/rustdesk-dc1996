# RustDesk slide-to-connect patch

This patch adds one thing to the official RustDesk for Windows (x64). If a device's
password is saved, RustDesk asks you to slide a knob from left to right before it
connects. A stray click on a peer no longer opens a session on its own.

The dialog appears when:

- a password for the device is saved on this computer ("Remember password"), or
- it comes from an address book (a shared password, or a password in your personal
  address book).

It covers remote desktop, file transfer, camera, terminal, TCP tunneling and RDP
connections from the peer list, the ID box and `rustdesk://` links. It does not appear
when you switch sides in a session, use "Request approval", or connect to a device with
no saved password.

## Installing

1. Install the RustDesk version the patch is built for, from
   <https://github.com/rustdesk/rustdesk/releases>. The patch checks the installed
   version and refuses any other. The portable RustDesk (run without installing) cannot
   be patched.
2. Run `RustDesk-<version>-slide-to-connect-patch.exe`, or `patch.cmd` from the folder.
   Allow the administrator prompt.
3. If RustDesk windows are open, the patcher asks before it closes them. The RustDesk
   service keeps running, so incoming connections keep working.
4. Start RustDesk again.

The patcher replaces only `data\app.so`, the compiled RustDesk interface, and keeps the
original as `data\app.so.orig`.

## Removing

Run `restore.cmd` from the patch folder. It puts the original `app.so` back.

## Updating RustDesk

An update replaces `app.so`, which removes the patch. Get the patch for the new version:
run the **Slide-to-connect patcher** workflow with that version, then patch again. If
you rely on the patch, turn off automatic updates in RustDesk's settings so an update
does not remove it without telling you.

## Building a patch

The **Slide-to-connect patcher** workflow (`.github/workflows/slide-to-connect-patcher.yml`)
builds the patch from an official release tag, with the same Flutter version, RustDesk
engine and Flutter patch as the official Windows build. It produces a workflow artifact
that holds the `.exe` and a folder with `patch.cmd`, `restore.cmd` and `app.so`.

- **Run workflow** (Actions tab, when the workflow is on the default branch): enter the
  release, for example `1.5.3`.
- It also runs on a push that changes the patch files; those runs build 1.5.3.

The dialog's code is in `flutter/lib/common/widgets/slide_to_confirm.dart` and
`flutter/lib/common/widgets/slide_to_connect.dart`. The workflow copies those two files
into the release sources and applies `patcher/hooks.patch`, which adds the two calls
that show the dialog. If a newer release changes the code around those calls and the
patch stops applying, regenerate it from this branch:

```bash
git diff <upstream-commit> -- flutter/lib/common.dart flutter/lib/utils/multi_window_manager.dart > patcher/hooks.patch
```

When patching a release newer than 1.5.3, check the version numbers at the top of the
workflow against that release's `bridge.yml` and `flutter-build.yml`.

## Known limits

- **Windows x64 only.** The Windows arm64 build uses a different Flutter version.
- **Unsigned.** The `.exe` is a self-extracting package made with Windows' IExpress.
  SmartScreen or antivirus tools may warn about it. The folder with `patch.cmd` does the
  same thing.
- The dialog is in English.
