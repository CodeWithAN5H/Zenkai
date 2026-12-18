# Zenkai Typography — Font Assets Setup

Zenkai uses three open-source typefaces licensed under **SIL Open Font License 1.1**:

1. **Plus Jakarta Sans** (`SemiBold 600`, `Bold 700`) — Display, Hero Titles, Screen Headings
   - Source: https://fonts.google.com/specimen/Plus+Jakarta+Sans
2. **Inter** (`Regular 400`, `Medium 500`, `SemiBold 600`) — Body copy, Navigation, Cards, Metadata
   - Source: https://fonts.google.com/specimen/Inter
3. **JetBrains Mono** (`Medium 500`) — Episode numbers (`EP 04`), timestamps, quality tags
   - Source: https://fonts.google.com/specimen/JetBrains+Mono

## Flutter `pubspec.yaml` Configuration

```yaml
flutter:
  fonts:
    - family: PlusJakartaSans
      fonts:
        - asset: assets/fonts/PlusJakartaSans-SemiBold.ttf
          weight: 600
        - asset: assets/fonts/PlusJakartaSans-Bold.ttf
          weight: 700
    - family: Inter
      fonts:
        - asset: assets/fonts/Inter-Regular.ttf
          weight: 400
        - asset: assets/fonts/Inter-Medium.ttf
          weight: 500
        - asset: assets/fonts/Inter-SemiBold.ttf
          weight: 600
    - family: JetBrainsMono
      fonts:
        - asset: assets/fonts/JetBrainsMono-Medium.ttf
          weight: 500
```

*Note:* If offline bundling is not yet populated with `.ttf` binaries, the `google_fonts` Flutter package may be used temporarily during development, though local bundled `.ttf` files are recommended for zero-jank desktop & offline startup.
