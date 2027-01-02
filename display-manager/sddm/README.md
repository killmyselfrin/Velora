# Valora SDDM

The canonical theme is `display-manager/sddm/valora`. Both installer names
now use this source; the retired `login/sddm/valora` copy must not return.

The wide two-column layout pairs clock/power cards with a circular avatar
and an integrated login card. Narrow and portrait screens reflow to one card
with a clock strip and compact power row instead of shrinking the two columns. The session picker sits directly below the password, aligned
to the same width, rather than occupying a detached third column.
Valora supplies the graphite/lavender palette, keyboard-accessible controls,
masked password, pending/error states and reduced-motion option.

## Preview and install

Run as your normal desktop user:

```bash
bash scripts/install-login-theme.sh --preview
bash scripts/install-login-theme.sh
```

`scripts/install-sddm-theme.sh` remains an alias with the same options.
`--background /path/to/image.png` overrides automatic desktop wallpaper detection.
`--enable` explicitly enables SDDM; normal installation does not change services.

Installation selects Valora in `/etc/sddm.conf.d/99-valora-theme.conf` and
`/etc/sddm.conf` (backed up once to `/etc/sddm.conf.valora.bak` if present).
It removes older Valora drop-ins. The selected desktop wallpaper is copied
to `/var/cache/valora-login/wallpaper`, readable before user login. Existing
shell wallpaper synchronization keeps this cache updated. The image is public
to local users. The cache marker is owner-only and stores no source path.
Video wallpapers use a still frame when ffmpeg is available. Preview uses a
separate user cache.

Set `ReduceMotion=true` in the installed theme's `theme.conf.user` under
`[General]` to disable transitions. The greeter uses system fonts.

## Verification

`bash tests/sddm-theme-audit.sh` checks install/authentication contracts.
`python3 tests/test-sddm-theme.py` additionally exercises the actual QML with
mock SDDM models using PySide6 (test dependency only). This does not test PAM.

Before merging: test the Qt 6 SDDM greeter on the target machine, wrong/correct
passwords, account/session selection, keyboard focus and actual wallpaper.
SDDM is the pre-session login screen; it does not replace the shell lock screen.
Do not restart SDDM from an active desktop to preview a theme.


The installer copies the login owner's `~/.face.icon` when available; otherwise
a neutral avatar is used. `Avatar` in the theme configuration selects this image.
The decorative character has been removed. The remembered account is used for
authentication without displaying its name; when no account is remembered, it resolves the selected or first user from
SDDM’s user model. No username input or decorative text card is displayed.

### Visual refinement

The login area uses a single password capsule with an integrated arrow action,
a smaller circular avatar and no visible account label. Successful sign-in
crossfades the disabled login form to a centered Vela identity card, matching
the native shell welcome. This is purely visual: SDDM launches the session
without any added wait, and neither the shell nor this animation handles PAM. Side cards share
one radius, subtle borders and consistent line icons. Translucency is static;
there are no blur passes or decorative background animation loops.

Run `VALORA_TEST_RENDER=1 python3 tests/test-sddm-theme.py` for current offscreen
wide, small, portrait and successful-login fixture renders. These use the actual
QML with mock SDDM models and fallback images, not a live SDDM/PAM session.
