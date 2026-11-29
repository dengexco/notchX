# notchX brand assets

The logo is drawn in code (`notchX/features/Branding/NotchXLogo.swift`), so the app,
the launch animation and these images all share one source.

Regenerate the PNGs:

```bash
swiftc -parse-as-library -o /tmp/render_brand ../../notchX/features/Branding/NotchXLogo.swift render_brand.swift
/tmp/render_brand   # writes icon_1024.png, lockup_light.png, lockup_dark.png into the current folder
```
