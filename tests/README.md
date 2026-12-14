# Validation and regression checklist

Run `sh tests/check-local.sh` on a Linux host. It checks shell syntax, JavaScript syntax and mocked formatting rendering when Node is installed, and that core install/remove entry points contain no APK mutation commands. These are not integration tests.

Hardware acceptance and future regression checklist (see `docs/validation.md` for completed tests):

- Check requirements with all packages installed; mock or use a separate disposable board image for missing-package tests. Do not remove essential dependencies from a live board merely to test.
- Upgrade the existing v0.1.0 installation, preserving SD data, fstab, MAC, hostname, RAM settings and original recovery files. Verify dashboard, login, storage and cache behavior.
- Run a format operation only on a backed-up disposable SD data partition. Confirm overall progress bar, pulsing warning, increasing elapsed time, timer continuity on reload, and recovery after disconnect. Do not interrupt power or repeat a destructive step to test the UI.
- Uninstall while LuCI is retained; verify all APK packages remain, RAM is unmounted, SD data remains, standard dashboard returns and no named project files remain. Verify after reboot; reinstall S9Revive.
- On Windows PowerShell 5.1/7 and Linux, verify host setup SSH trust prompt, package check colors, cancel/confirm, transfer checksum, install/update, uninstall and cleanup. Test interrupted network separately on non-destructive actions. No password should be stored.
- Record exact package hashes and results before creating a release/tag.

- Run `python3 tests/check-setup-session.py` to validate staging, SHA-256 rejection, response status, octal bootstrap without the base64 utility, and cleanup using mock device commands; it does not access a board.
- Verify the single-password session in a real Windows console and Linux terminal; the local mock does not validate SSH authentication or Windows process I/O.
- Verify the formatting warning pulses in the actual LuCI browser; reduced-motion users should see steady red text.

- Verify discovery on the real Windows and Linux hosts, including automatic multi-interface scanning, TCP-22-only results, manual fallback with a custom SSH port, a board without a ping response, and a subnet larger than /24. Verify the screen clears and pauses after every action. A discovered address is not evidence of board identity.
