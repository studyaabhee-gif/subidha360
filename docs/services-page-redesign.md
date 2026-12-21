# Brief: modernise the services list page

## Goal

Redesign the list of services on the public services page (`/services` and `/services/<category>`) so it matches the rest of the site, which was redesigned on 18–19 December 2026. The page header at the top is already done. Only the list below it, the sidebar and the search behaviour are in scope.

The problem today: about 25 near-identical cards run in a flat two-column grid. Every card in a category shows the same photo and the same "Book now" line, so the page is repetitive and reads as dated next to the new landing page.

## Project context

- One Flutter codebase in `mobile/` serves both the website and the mobile app. The backend in `backend/` is out of scope: do not touch it, the models, auth, routing or Riverpod state.
- **Use `~/flutter-3.47.9/bin/flutter`**, not the `flutter` on PATH. The PATH one is an Intel build of 3.50.1 that cannot run the tests on this Mac and rewrites `mobile/pubspec.lock`.
- Nothing from the recent redesign is committed yet; it is all in the working tree. Do not commit unless asked.

## The design language to follow

Read these before designing, and reuse them instead of inventing new styles:

| What | Where |
| --- | --- |
| Colours, spacing, radii (4/6/8), type | `mobile/lib/core/theme/app_theme.dart` |
| Page header with framed photo and ticked chips (`PageHeader`) | `mobile/lib/core/widgets/site_scaffold.dart` |
| Full-photo poster card with hover (`PosterTile`), frosted card (`Glass`) | `mobile/lib/core/widgets/photo.dart` |
| FAQ rows between hairlines with hover nudge (`_FaqRow`) | `mobile/lib/features/catalog/presentation/landing_page.dart` |
| Motion durations, curve and the reduced-motion check (`Motion`) | `mobile/lib/core/motion/motion.dart` |

Rules of the design:

- Flat surfaces, 1px hairlines (`context.palette.line`), no shadows.
- One accent colour: `context.colors.primary` (teal). Status colours only for status.
- Plain, direct copy. No marketing filler.
- Every user-facing string goes through `tr('...')`, and any new string needs a Nepali entry in `mobile/lib/core/l10n/nepali.dart`.

## The page today

- Page: `mobile/lib/features/catalog/presentation/services_page.dart`. `_layout` builds the sidebar plus results on wide screens; `_results` builds the grid; `_CategoryChip` is the phone category row.
- Cards: `CompactServiceCard` and `BookNowLabel` in `mobile/lib/features/catalog/presentation/catalog_widgets.dart`. `ServiceCard` and `BookNowLabel` are also used on the landing page, so do not change how they look there.
- Data: `CatalogCategory` and `CatalogService` in `mobile/lib/features/catalog/domain/catalog.dart`.

## Changes, in priority order

Do 1 and 2 first; they remove the repetition, which is the main problem. The rest are improvements on top.

### 1. Group services by category

On "All services" with no search text, show one section per category: a heading with the category name and service count (for example "Plumbing · 4 services"), then that category's services. When a single category is selected, or when the user is searching, show one flat list as now.

### 2. Stop repeating the same thumbnail

Remove the per-service photo, which is identical for every service in a category. Show one photo per category section instead (the `PosterTile` look fits), and make the services under it text rows. If a photo per section is too heavy on phones, use the service glyph (`ServiceGlyph`) in a small tinted square per row there.

### 3. Make each row say something true

Replace the blanket "Book now" on this page with what actually applies to the service:

- `fixedPricePaisa > 0` means it can be booked instantly at a fixed price: label it "Fixed price".
- Otherwise it is priced by bids: label it "Get bids".

Do not show the price itself on the row; the owner asked for prices to be removed from cards. Do not invent data the model does not have (there is no duration or rating field on a service).

### 4. Use the FAQ row style

Rows separated by hairlines: service name on the left, one-line summary under it, the label from step 3, and an arrow on the right. The whole row is clickable and opens `/service/<id>`. Under a mouse, nudge the text right and move the arrow slightly, as `_FaqRow` does.

### 5. Sticky sidebar and search

On wide screens, keep the category sidebar in view while the list scrolls, and highlight the category whose section is on screen. Clicking a category in "All services" should scroll to its section. Keep a way to search reachable without scrolling back to the top.

### 6. No orphans or dead space

After steps 1 and 5 there should be no single card alone on a last row and no long blank column under the sidebar. Check both.

### 7. Give the page an ending

After the last service, add a short closing line and a button for people who did not find their problem, linking to `/jobs/new`. Suggested copy: "Can't find it? Describe the problem and providers will send bids." with a "Post a job" button.

## Constraints

- **Animations:** keep every existing animation working. New motion must respect `Motion.reduced(context)`. Do not give `AnimatedSize` a zero duration: it throws a layout assertion. When motion is reduced, skip the `AnimatedSize` widget and show the child directly (see `PosterTile` for the pattern).
- **Phones:** there is no hover on touch screens, so nothing important may appear only on hover. Tap targets stay at least 44px tall. Keep the horizontal category chips on phones.
- **Both themes:** check light and dark.
- **Loading, error and empty states:** the page already has them (skeletons, "Couldn't load services", no search results). Keep them working.
- **Scope:** do not change the landing page, the page header, the service detail page or the signed-in app screens.

## How to verify

Run from `mobile/`:

```bash
~/flutter-3.47.9/bin/flutter analyze          # must report no issues
~/flutter-3.47.9/bin/flutter test             # all tests must pass (105 at the time of writing)
~/flutter-3.47.9/bin/flutter build web --release
```

The project renders screenshots of every screen. Use them to look at the result before calling it done:

```bash
PREVIEW=1 ~/flutter-3.47.9/bin/flutter test test/previews/screens_preview_test.dart \
  --update-goldens --plain-name "02_services"
```

Images land in `mobile/test/previews/out/` (git-ignored), in `desktop/`, `phone/`, `dark-desktop/`, `dark-phone/` and `nepali/` folders. Scene `02_services` is the full list and `03_search` is a search for "tap dripping". Look at desktop and phone, light and dark, and the Nepali version for text that overflows.

## Done when

- The "All services" view is grouped by category with no repeated thumbnails.
- Each row states "Fixed price" or "Get bids" correctly for that service, and shows no price.
- The sidebar stays in view and tracks the section on wide screens.
- The analyser is clean, all tests pass, the web build succeeds.
- You have looked at the rendered screenshots for desktop and phone in both themes and reported what you saw, including anything you could not check.
