"""Generates Windows .ico and Android mipmap launcher icons from gui_planner exports."""
from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parent.parent
exports = root / "gui_planner" / "branding" / "icon" / "exports"

# Windows icon (multi-size ICO from the 1024 export)
src = Image.open(exports / "zenkai-app-icon-dark-1024.png").convert("RGBA")
src.save(root / "windows" / "runner" / "resources" / "app_icon.ico", format="ICO",
         sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])

# Android mipmaps
mapping = {
    "mipmap-mdpi": "ic_launcher_mdpi_48.png",
    "mipmap-hdpi": "ic_launcher_hdpi_72.png",
    "mipmap-xhdpi": "ic_launcher_xhdpi_96.png",
    "mipmap-xxhdpi": "ic_launcher_xxhdpi_144.png",
    "mipmap-xxxhdpi": "ic_launcher_xxxhdpi_192.png",
}
for folder, name in mapping.items():
    target = root / "android" / "app" / "src" / "main" / "res" / folder / "ic_launcher.png"
    target.parent.mkdir(parents=True, exist_ok=True)
    Image.open(exports / "android" / name).convert("RGBA").save(target)

# Adaptive icon foreground (108dp safe zone with padding) + background color
fg_src = Image.open(exports / "zenkai-app-icon-dark-512.png").convert("RGBA")
for density, px in {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}.items():
    canvas = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    inner = int(px * 0.62)
    icon = fg_src.resize((inner, inner), Image.LANCZOS)
    canvas.paste(icon, ((px - inner) // 2, (px - inner) // 2), icon)
    target = root / "android" / "app" / "src" / "main" / "res" / f"mipmap-{density}" / "ic_launcher_foreground.png"
    target.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(target)

anydpi = root / "android" / "app" / "src" / "main" / "res" / "mipmap-anydpi-v26"
anydpi.mkdir(parents=True, exist_ok=True)
(anydpi / "ic_launcher.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@color/ic_launcher_background"/>\n'
    '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
    '</adaptive-icon>\n',
    encoding="utf-8",
)
values = root / "android" / "app" / "src" / "main" / "res" / "values"
colors = values / "ic_launcher_colors.xml"
if not colors.exists():
    colors.write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<resources>\n'
        '    <color name="ic_launcher_background">#0B0C0F</color>\n'
        '</resources>\n',
        encoding="utf-8",
    )
print("Icons generated")
