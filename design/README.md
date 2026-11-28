# astral design package

Everything needed to build the approved "Journal and Spark" look. Use with the build brief.

- Build brief: https://claude.ai/artifact/HRPPgrvTbmRNU3vE8FBJgp
- Design canvas (page "Journal and Spark"): https://claude.ai/artifact/MyhEgigSfEzJn8metKUiia

## Contents

| Path | What it is |
| --- | --- |
| `tokens/tokens.json` | Source of truth: colours (day, night, cover), type scale, spacing, sizes, spark path, audio fades |
| `swift/AstralTheme.swift` | The same tokens as SwiftUI: `AstralTheme`, `AstralFont`, `AstralMetric`, `TagText` |
| `swift/AstralLogo.swift` | `Spark` shape, `Wordmark`, `AccentCircleButton`, `MoodSpark` |
| `logo/spark-*.svg` | The spark in black, paper white and red |
| `logo/wordmark-*.svg` | Wordmark for day and night. Uses live Times New Roman Italic text, so it needs that font installed |
| `icon/AppIcon-1024.png` | App icon: paper-white spark on black. Two alternates alongside |
| `reference/screens-html/` | Markup of the four approved screens and the logo sheet |

## Rules

- Times New Roman for everything except small tags, tab labels and buttons, which use the system sans serif.
- Five colours only: black, dark gray, white, paper white, red. One light gray is allowed for ruled lines.
- Red is for things you press (record, play) and the thing that is current (active tab, today, selected sound).
- Hairline rules, not cards. No shadows or gradients.
- The logo is lowercase italic "astral" with a red spark at the top right. In the app, draw it with `Wordmark` so it uses the system font.
- Night colours switch by clock (default 7:00 PM to 6:00 AM), not by system appearance. The cover is always black.

## Notes

- The Swift files are starter code and have not been compiled. Check them in Xcode first.
- The reference HTML files are for reading exact sizes, spacing and copy from the inline styles. They were written for the design canvas and will not render on their own.
- Entry text is 17 pt in the tokens for readability on the phone. The canvas mockups show it at 15 pt.
