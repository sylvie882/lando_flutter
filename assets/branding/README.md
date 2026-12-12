# Android launcher icon assets

Add the three supplied 512 × 512 PNG files to this directory using these exact names:

- `lando_icon_512.png` — standard launcher icon.
- `lando_foreground_512.png` — adaptive launcher foreground artwork.
- `lando_background_512.png` — adaptive launcher background artwork.

Keep the foreground artwork within the safe central area so Android's adaptive launcher mask does not crop important details.

After adding the files, run:

```bash
flutter pub get
dart run flutter_launcher_icons
flutter build apk --release
```
