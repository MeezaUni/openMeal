# Native design system

The design reference is openGym's actual `frontend/src/index.css`, `components/TabBar.jsx`, Plan/settings/import views. It uses one regular-weight type scale, near-neutral surface ramps, compact inset separators and motion in response to actions. Its AGPL source and food-unrelated licensed imagery are not reused. openMeal translates the interaction principles into new native SwiftUI components.

Five peer destinations: Today, Plan, Log, Pantry, Stats. Each gets native NavigationStack navigation. The central Log action exposes common actual-recording operations rather than a decorative card. Today puts the next meal/preparation above secondary context; no automatic meal completion at time boundaries. Pantry separates definitions from lots, recipes and prepared food. Native sheets group editing, preview and explicit commit. Destructive actions require confirmation.

Use semantic SF text styles (body17/callout16/subheadline15/footnote13/caption12/title styles), regular content and semibold action/title emphasis. System grouped background/surface and primary/secondary text adapt to light/dark, with a restrained green accent. Spacing follows 4/8/12/16/24pt increments; touch targets at least44pt. Avoid giant decorative cards, gradients, glass, redundant headings and repeated general instructions. Units and statuses remain adjacent to values. Unknown quantities/nutrients display as unknown, not zero or broken placeholders.

Food images are offline thumbnails from user-selected PhotosUI/camera images; category SF Symbols replace missing photos cleanly. Actual full-size viewing, replacement and removal need working file operations, not image placeholders pretending content exists. No remote image loading is needed to use the app.

Native Dynamic Type, scrollable forms, meaningful VoiceOver labels, system contrast and safe areas are the baseline. Reduce Motion disables nonessential custom animation. Haptics acknowledge successful explicit actions and errors only. Cooking mode uses large readable text, quantities, ordered controls and timestamp-based timers. It has a separate prepare confirmation and consume action.

Acceptance requires native simulator/device screenshots in light/dark, large Dynamic Type checks, VoiceOver navigation, keyboard/safe-area checks and one-handed operation. Source inspection is recorded separately from those runtime checks; no screenshots are fabricated.
