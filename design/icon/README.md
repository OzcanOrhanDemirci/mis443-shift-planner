# App icon: Hasır parasol

The app icon of Beach Shift Planner: the straw parasol of the in-app brand
mark, drawn as one bold shape that reads at launcher size. A gold thatched
canopy with a five-tooth straw fringe, a cream pole and a sea-blue base on
deep navy.

## Files

| File | What it is |
|---|---|
| `app-icon.svg` | Full square icon (1024 × 1024, background included). Source for Windows, macOS, the README and any video. |
| `app-icon-small.svg` | Simplified drawing for 16 to 32 px (no fringe teeth, thicker pole and base), used for the small Windows and macOS sizes. |
| `android-foreground.svg` | Android adaptive-icon foreground: transparent 108 dp canvas (1024 px), the mark inside the 66 dp safe circle. |
| `android-monochrome.svg` | Android monochrome layer (themed icons): the same mark in one colour. |
| `app-icon-256.png` | 256 px export with rounded corners, shown in the repository README. |
| `social-preview.png` | GitHub social preview, 1280 × 640. |

`app-icon.svg` is the foreground scaled 1.5 times about the centre: what the
72 dp visible window of the adaptive icon shows, so every platform carries the
same drawing.

## Colours

From the Hasır tokens (`app/lib/core/theme/tokens.dart`):

| Part | Token | Hex |
|---|---|---|
| Background | `navyDeep` | `#0F2539` |
| Canopy and fringe | `sun` | `#E3A72B` |
| Pole | `cream` | `#FBF6EE` |
| Base | the in-app mark's sea line | `#5FA8C9` |

Android's adaptive background is the colour resource
`ic_launcher_background` (`#0F2539`) in
`app/android/app/src/main/res/values/ic_launcher_background.xml`.

## Where the exports live

- Android: `app/android/app/src/main/res/mipmap-*/ic_launcher*.png` and `mipmap-anydpi-v26/ic_launcher.xml`
- Windows: `app/windows/runner/resources/app_icon.ico` (16, 24, 32, 48, 64, 256)
- macOS: `app/macos/Runner/Assets.xcassets/AppIcon.appiconset/` (Apple grid: 824 px tile on 1024, soft shadow)
