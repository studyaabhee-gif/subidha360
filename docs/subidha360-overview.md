# Subidha360: project overview

This file describes the Subidha360 codebase as it stands on 21 December 2026, so that an assistant with no access to the code can answer questions about it. It was written from the source, not from memory. Where a fact comes only from a README that may be out of date, it says so.

## What it is

Subidha360 is a home-services marketplace for Nepal. A customer (a "seeker") describes a problem, nearby service providers bid on it, the customer picks one, and the payment is held in escrow until both sides confirm the work is done. Some services have a fixed price and can be booked at once without bids.

There is one Flutter app for customers, providers and admins. Its web build is also the public website. A Go API serves all of them.

- Android package and iOS bundle ID: `com.subidha360.app`
- App version: 1.0.0+1
- Languages: English and Nepali
- Currency: Nepali rupees, stored as integer paisa everywhere

## Repository layout

| Path | What it holds |
| --- | --- |
| `backend/` | Go API (modular monolith) |
| `mobile/` | Flutter app for Android, iOS and web |
| `deploy/` | Docker Compose, Caddy config and scripts for one Linux server |
| `design/` | Full-size original photos |
| `docs/` | Push notification setup, store release notes, a services-page redesign brief, PDFs (feature list, launch costing, missing features, subscription bill) |
| `netlify.toml` | Builds and hosts the web app on Netlify |

## Tech stack

### Backend

| Area | Choice |
| --- | --- |
| Language | Go 1.27.3, standard library HTTP server and router |
| Database | MongoDB, run as a replica set (the wallet ledger uses multi-document transactions); `2dsphere` indexes for location matching |
| Cache and messaging | Redis (go-redis v9), also used to pass live events between API instances |
| Auth | Phone number and SMS code (OTP); JWT access tokens (15 minutes) and one-use refresh tokens (30 days), `golang-jwt/jwt` v5 |
| Live updates | WebSocket (`coder/websocket`), opened with a one-minute ticket so the token never appears in a URL |
| Push | Firebase Cloud Messaging, authorised with `golang.org/x/oauth2` |
| SMS | Sparrow SMS (Nepal) |
| Translation | Google Cloud Translation, off unless `TRANSLATE_ENABLED=1` |
| Tests | Go tests; `miniredis` simulates Redis; integration tests need a MongoDB replica set |
| Container | Multi-stage Dockerfile onto `distroless/static-debian12:nonroot` |

Commands under `backend/cmd`: `api` (the server), `admin` (grant or remove admin access by phone number), `backup` (dump and restore).

Backend modules under `backend/internal`: `account`, `admin`, `analytics`, `app`, `apperr`, `auth`, `bid`, `catalog`, `chat`, `config`, `geo`, `job`, `notify`, `payout`, `platform` (`mongodb`, `httpx`, `backup`), `provider`, `realtime`, `review`, `safety`, `sms`, `support`, `translate`, `user`, `wallet`.

### App and website

| Area | Choice |
| --- | --- |
| Framework | Flutter 3.47.9, Dart SDK ^3.13.7 |
| State | Riverpod 3 (`flutter_riverpod`, `riverpod_annotation`, `riverpod_generator`) |
| Routing | `go_router` 18, clean web addresses (`/services`, not `/#/services`) |
| Networking | `dio` 5 with an interceptor that renews tokens |
| Models | `freezed` and `json_serializable`, generated with `build_runner` |
| Storage | `flutter_secure_storage` for tokens, `shared_preferences` for settings |
| Maps and location | `flutter_map` with OpenStreetMap tiles, `latlong2`, `geolocator` |
| Media | `image_picker`, `camera`, `video_player`, `record` (voice notes), `audioplayers` |
| Calls | `flutter_webrtc` (peer-to-peer voice calls), `flutter_callkit_incoming` (ringing screen) |
| Push | `firebase_core`, `firebase_messaging` |
| Live updates | `web_socket_channel` |
| Other | `url_launcher`, `uuid`, `web`, `flutter_localizations`, `cupertino_icons` |
| Tests | `flutter_test`, `mocktail`, `flutter_lints`; preview tests render every screen to PNG |

The app is organised as `lib/core` (config, network, storage, router, theme, motion, l10n, shared widgets) and `lib/features/<name>` with `data`, `domain`, `presentation` and `providers` folders. Features: `admin`, `auth`, `catalog`, `chat`, `home`, `info`, `jobs`, `legal`, `notifications`, `provider`, `support`, `wallet`.

### Hosting

- **Production plan:** one Linux server running Docker Compose with the API and Caddy 2.10 (automatic HTTPS). Caddy serves the Flutter web build and proxies `/v1` to the API. MongoDB is on Atlas and Redis on Upstash.
- **Netlify:** `netlify.toml` builds the web app with Flutter 3.47.9 and serves `index.html` for every path.
- **Local:** `backend/run.sh` and `mobile/run.sh` on macOS or Linux, `run.ps1` on Windows. The API listens on port 8080 and the web app on port 5050.
- The server refuses to start unless `APP_ENV=development`, because real payments are not connected yet.

## Design system

### Colours

| Token | Light | Dark |
| --- | --- | --- |
| Primary (teal) | `#0B6B66` | `#5CC4BC` |
| Primary container | `#DDEDEB` | `#12403D` |
| Page background | `#F6F6F3` | `#0F1011` |
| Surface | (white cards) | `#17181A` |
| Text | `#16181B` | `#ECEDEE` |
| Muted text | `#5A5E64` | `#A4A8AE` |
| Hairlines | `#E1E1DB` | `#2B2D30` |
| Dark slab (e.g. wallet card) | `#16181B` | `#222427` |
| Error | `#B3261E` | `#FF9E8F` |

Semantic tones (background, text) in light mode: neutral `#EDEDE8`/`#3A3D42`, brand `#DDEDEB`/`#07423F`, success `#E0F1E6`/`#0B6B3A`, warning `#FBEFD3`/`#7A4800`, danger `#FBE6E6`/`#A3172B`, info `#E8ECF1`/`#2F4560`.

Logo colours: navy `#12315D` for "Subidha"; "360" runs from teal `#11938F` to blue `#1C61A6` (on dark: `#3CC8C0` to `#5A9CEB`).

### Type

| Use | Font |
| --- | --- |
| Titles | Miranda Sans (variable) |
| Body, labels, buttons | IBM Plex Sans (variable) |
| The name in the logo | Poppins Medium |
| Nepali text | Noto Sans Devanagari, as the fallback font |

### Spacing and shape

- Gaps: 4, 8, 12, 16, 24 and 32 px.
- Corner radius: 4, 6 and 8 px. The look is flat with hairline borders rather than shadows.
- Maximum page width on the website: 1160 px.

### Motion and sound

Shared effects: fade-and-rise reveal on scroll, press scale, pulsing rings (live or calling), shine sweep on badges, shimmer and skeleton loading, typing dots, a gentle bob for illustrations, a slow zoom on hero photos, parallax, count-up numbers and a typewriter search hint. Pull to refresh shows the logo spinning. Success moments are a self-drawing tick, or a coin dropping into a padlock when money goes on hold, with confetti. All of it is reduced for people who ask for less motion. One sound: `chime.wav`.

## Icons and imagery

### Logo and app icons

- The mark is an S inside a circular arrow. Files: `assets/brand/logo.png` (light backgrounds), `logo-dark.png` (dark), `logo-horizontal.png` (with the name).
- Every Android, iOS and web app icon is generated from `logo.png`: the mark on a white tile, or a white circle on Android. Web icons: `Icon-192.png`, `Icon-512.png` and maskable versions. Link-preview image: `web/icons/share.jpg`.

### Service category icons

Each of the eight categories has three things: a Material icon, a custom hand-drawn animated glyph, and an accent colour. The glyphs are drawn in code (`lib/core/widgets/service_icons.dart`) on a 24 px grid and play a short animation on hover or tap.

| ID | Category | Material icon | Custom glyph | Accent |
| --- | --- | --- | --- | --- |
| 1 | Plumbing | `plumbing_rounded` | Tap (drips) | `#0E8FA0` water teal |
| 2 | Electrical | `electrical_services_rounded` | Bolt (flashes) | `#D98A00` amber |
| 3 | Cleaning | `cleaning_services_rounded` | Broom (sweeps) | `#15924A` green |
| 4 | Carpentry | `carpenter_rounded` | Hammer | `#9A5B26` wood brown |
| 5 | Painting | `format_paint_rounded` | Paint roller | `#C0397F` pink |
| 6 | Appliances | `kitchen_rounded` | Washing machine | `#4F5BD5` indigo |
| 7 | Computer & Wi-Fi | `laptop_mac_rounded` | Laptop | `#1A6FE0` blue |
| 8 | Pest Control | `pest_control_rounded` | Bug | `#CF4A12` orange |
| – | Fallback | `home_repair_service_rounded` | House | `#475467` |

### Other custom-drawn art

- **Empty-state illustrations** (drawn in code): toolbox, chat, search, offline, bell, receipt, saved, photos, shield and lost.
- **Festival strip:** a slim animated band under the site header for Dashain, Tihar, Holi, Losar and Nepali New Year, switched on by an admin.
- **Intro screen** on the phone apps: the Himalaya, the logo and a line about the service, shown for about four seconds on each launch.

### Photos

`assets/photos/` holds:

- **Generated illustrations of providers in Subidha360 uniform:** `cat_plumbing`, `cat_electrical`, `cat_cleaning`, `cat_carpentry`, `cat_painting`, `cat_appliances`, `cat_computer`, `cat_pest`, `hero_home`, `band_team`, `auth_provider`, `provider_tools`. They must never be shown as a real named person.
- **Openly licensed photos of Nepal** from Wikimedia Commons: `city_kathmandu`, `city_lalitpur`, `city_bhaktapur`, `city_pokhara`, `hero_patan`, `band_himalaya`. Their licences require the `/photo-credits` page to stay.

### Material icons

All other icons are Google Material Icons, almost always the `_rounded` or `_outlined` style. Admin navigation uses: Overview `space_dashboard_outlined`, People `people_alt_outlined`, Jobs `work_outline_rounded`, Withdrawals `outbound_outlined`, Support `support_agent_outlined`, Safety `shield_outlined`, Services `design_services_outlined`, Reports `insert_chart_outlined_rounded`, Audit log `history_rounded`.

The full set used in the app:

190 icons: `account_balance_outlined`, `account_balance_wallet_outlined`, `account_balance_wallet_rounded`, `add_a_photo_outlined`, `add_rounded`, `add_task_rounded`, `admin_panel_settings_outlined`, `apps_rounded`, `arrow_back_rounded`, `arrow_forward_rounded`, `assignment_outlined`, `auto_awesome_rounded`, `badge_outlined`, `block_rounded`, `bolt_outlined`, `bolt_rounded`, `bookmark_border_rounded`, `bookmark_rounded`, `brightness_auto_rounded`, `broken_image_outlined`, `call_end_rounded`, `call_missed_rounded`, `call_outlined`, `call_rounded`, `cameraswitch_rounded`, `cancel_outlined`, `carpenter_rounded`, `celebration_rounded`, `chat_bubble_outline_rounded`, `chat_outlined`, `check_circle_outline`, `check_circle_outline_rounded`, `check_circle_rounded`, `check_rounded`, `chevron_left_rounded`, `chevron_right_rounded`, `circle`, `cleaning_services_rounded`, `close_rounded`, `cloud_off_rounded`, `compare_arrows_rounded`, `compare_rounded`, `construction_rounded`, `contact_emergency_outlined`, `contrast_rounded`, `copy_all_rounded`, `copy_rounded`, `currency_exchange_rounded`, `dark_mode_rounded`, `date_range_rounded`, `delete_outline_rounded`, `description_outlined`, `design_services_outlined`, `directions_rounded`, `do_not_disturb_on_outlined`, `done_all_rounded`, `done_rounded`, `download_rounded`, `edit_calendar_outlined`, `edit_note_rounded`, `edit_outlined`, `electrical_services_rounded`, `error_outline_rounded`, `error_rounded`, `event_available_outlined`, `event_busy_outlined`, `event_outlined`, `exit_to_app_rounded`, `explore_off_rounded`, `face_retouching_natural_rounded`, `favorite_rounded`, `fiber_manual_record`, `filter_list_off_rounded`, `flag_outlined`, `flashlight_off_rounded`, `flashlight_on_rounded`, `format_paint_rounded`, `forum_outlined`, `gavel_rounded`, `grid_view_rounded`, `handshake_outlined`, `handshake_rounded`, `handyman_outlined`, `handyman_rounded`, `hearing_rounded`, `help_outline_rounded`, `history_rounded`, `home_outlined`, `home_repair_service_rounded`, `home_rounded`, `hourglass_empty_rounded`, `hourglass_top_rounded`, `image_outlined`, `info_outline_rounded`, `info_rounded`, `insert_chart_outlined_rounded`, `inventory_2_outlined`, `keyboard_arrow_down_rounded`, `kitchen_rounded`, `laptop_mac_rounded`, `light_mode_rounded`, `local_police_outlined`, `location_disabled_rounded`, `location_on_rounded`, `location_pin`, `lock_clock_outlined`, `lock_outline_rounded`, `lock_rounded`, `logout_rounded`, `mark_chat_read_outlined`, `menu_rounded`, `mic_none_rounded`, `mic_off_rounded`, `mic_rounded`, `military_tech_rounded`, `my_location_rounded`, `near_me_rounded`, `north_east_rounded`, `notifications_active_outlined`, `notifications_none_rounded`, `notifications_off_outlined`, `outbound_outlined`, `outbox_outlined`, `pause_rounded`, `payments_outlined`, `people_alt_outlined`, `percent_rounded`, `person_add_alt_rounded`, `person_outline_rounded`, `person_rounded`, `person_search_outlined`, `pest_control_rounded`, `photo_camera_outlined`, `photo_camera_rounded`, `photo_library_outlined`, `photo_library_rounded`, `photo_outlined`, `picture_as_pdf_outlined`, `pin_outlined`, `place_outlined`, `play_arrow_rounded`, `play_circle_fill_rounded`, `plumbing_rounded`, `post_add_rounded`, `print_rounded`, `privacy_tip_outlined`, `radio_button_checked_rounded`, `radio_button_off_rounded`, `radio_button_unchecked`, `receipt_long_outlined`, `receipt_long_rounded`, `refresh_rounded`, `replay_rounded`, `savings_outlined`, `schedule_rounded`, `search_off_rounded`, `search_rounded`, `sell_outlined`, `sell_rounded`, `send_rounded`, `shield_outlined`, `sos_rounded`, `south_west_rounded`, `space_dashboard_outlined`, `star_outline_rounded`, `star_rounded`, `support_agent_outlined`, `task_alt_rounded`, `thumb_up_alt_outlined`, `thumb_up_alt_rounded`, `timer_outlined`, `translate_rounded`, `travel_explore_outlined`, `travel_explore_rounded`, `trending_up_rounded`, `tune_rounded`, `verified_outlined`, `verified_rounded`, `verified_user_outlined`, `verified_user_rounded`, `video_call_outlined`, `videocam_outlined`, `volume_up_rounded`, `warning_amber_rounded`, `wifi_off_rounded`, `wifi_tethering_rounded`, `work_off_outlined`, `work_outline_rounded`, `work_rounded`, `workspace_premium_rounded`.

## Service catalogue

Eight fixed categories and 25 built-in services. Admins can edit, hide or add services and change prices; categories are fixed in code. Guide prices are a range; four services also have a fixed "Book now" price.

| Category | Service | Guide price (Rs) | Notes |
| --- | --- | --- | --- |
| Plumbing | Leaking tap repair | 400–1,200 | Popular; fixed price 800 |
| Plumbing | Blocked drain clearing | 600–2,500 | Popular |
| Plumbing | Water pump repair | 800–3,500 | |
| Plumbing | Water tank cleaning | 1,500–5,000 | |
| Electrical | Power fault finding | 500–2,500 | Popular |
| Electrical | Fan and light fitting | 300–1,500 | Popular; fixed price 700 |
| Electrical | Inverter and battery setup | 1,000–4,000 | |
| Electrical | House wiring | 3,000–25,000 | |
| Cleaning | Full home deep clean | 2,500–9,000 | Popular |
| Cleaning | Bathroom cleaning | 600–1,800 | Fixed price 1,200 |
| Cleaning | Sofa and carpet cleaning | 800–3,500 | |
| Carpentry | Door and lock repair | 400–1,800 | Popular; fixed price 900 |
| Carpentry | Furniture repair | 500–2,500 | |
| Carpentry | Furniture assembly | 500–2,000 | |
| Painting | Room painting | 4,000–15,000 | Popular |
| Painting | Damp and seepage repair | 2,500–12,000 | |
| Appliances | Washing machine repair | 700–3,500 | Popular |
| Appliances | Fridge repair | 800–4,500 | |
| Appliances | Geyser repair and fitting | 600–2,500 | |
| Appliances | AC servicing | 1,000–3,500 | |
| Computer & Wi-Fi | Laptop and PC repair | 500–3,000 | Popular |
| Computer & Wi-Fi | Wi-Fi and network setup | 500–2,500 | |
| Computer & Wi-Fi | Printer repair | 500–2,000 | |
| Pest Control | General pest treatment | 1,500–6,000 | |
| Pest Control | Termite treatment | 3,000–15,000 | |

Each service also has a summary, a list of symptoms used for search ("tap dripping"), and a list of what is included.

Built-in location choices: Baneshwor, Thamel, Lazimpat, Maharajgunj, Koteshwor, Kalanki and Budhanilkantha (Kathmandu); Patan, Jawalakhel and Satdobato (Lalitpur); Bhaktapur Durbar Square and Thimi (Bhaktapur); Lakeside and Mahendrapul (Pokhara). People can also use GPS or drop a pin on a map.

## Features

### Public website (no account needed)

- **Landing page (`/`):** hero with a search box that types example problems, popular searches, three promises (ID-checked providers, pay only when done, 30-day guarantee), an example bid comparison, the eight categories as photo poster tiles, how it works, popular jobs, how safe payment works, the cities served, a band inviting providers, an FAQ and a closing call to action.
- **Services (`/services`, `/services/:slug`):** every service grouped by category, with search in the person's own words and a category sidebar.
- **Service page (`/service/:id`):** summary, what is included, guide price, and either "Book now" at the fixed price or "Get bids".
- **Information pages:** 30-day guarantee, become a provider, terms, privacy, refunds, photo credits, and a "not found" page.
- **Site frame:** header with light/dark switch, language switch and log in; footer with company details; festival strip when switched on.
- The server also provides `robots.txt` and `sitemap.xml`.

### Accounts

- Log in with a Nepali phone number and an SMS code. The account is created on first login. In development the code is written to the server log.
- Logging in records which version of the terms the person agreed to.
- One account can be both customer and provider; a switch on the Profile tab changes the whole app between hiring and working.
- Settings: display name, language, light/dark/automatic appearance, emergency contact.
- Delete account from the Profile tab (type DELETE to confirm). It removes what identifies the person.
- Log out revokes tokens and unlinks the phone from push notifications.

### Customer (seeker)

- **Home dashboard:** greeting, search, "Post a job", unread messages, figures (active jobs, bids to compare, money held, jobs done), things that need attention, jobs in progress with a progress tracker, the service categories, "Book again", wallet balance, saved providers, and links to the guarantee, help and becoming a provider.
- **Post a job:** choose a category and service, describe the problem, pick a location (area name, GPS or map pin), choose "as soon as possible" or a date and arrival window, and add up to 4 photos and short video clips.
- **Show the problem:** a camera flow that takes photos and clips first, then continues to the job form.
- **Book now:** for fixed-price services, the price goes into escrow at once and the first verified provider to take the job gets it.
- **Bids:** see every bid with the provider's rating, badges and profile; accept one, which moves the money into escrow.
- **Start code:** a 4-digit code the customer gives the provider at the door. Five wrong tries lock it until a new code is made.
- **During the job:** live map of the provider arriving (if they share their position), chat, voice call, reschedule (up to 3 times before work starts), cancel with a reason, raise a dispute, report the other person, and an SOS button.
- **After the job:** confirm completion, rate and review once, claim on the 30-day guarantee, view and print a receipt.
- **My jobs tab:** every job with its status.
- **Saved providers:** save a provider, message or call them directly without a job, and "Book again" with the same details.
- **Wallet tab:** available balance, history of money in and out, withdraw, and an explanation of how escrow works. Debug builds have an "Add Rs 1,000 test money" button; real top-ups are not connected.

### Provider

- **Setup:** choose categories and a service area, either a radius or a drawn polygon.
- **Home dashboard:** whether they are receiving jobs (online switch), earnings, what needs doing, and what is left to set up.
- **Find work tab:** open jobs offered to them, with photos and clips to price the work.
- **Bidding:** place a bid with a price and note; chat with the customer before being hired.
- **My work tab:** jobs they won.
- **Doing the job:** enter the customer's start code, optionally share live position while the job screen is open, confirm completion.
- **Identity check:** upload both sides of the citizenship card, a selfie holding it, the card details and up to 5 certificates. An admin approves (granting the Verified badge) or rejects with a reason.
- **Earnings:** balance, money on hold, monthly bar chart, paid jobs and withdrawals. Withdraw at least Rs 100 to bank, eSewa or Khalti; only verified providers, one request at a time.
- **Working hours:** weekly two-hour slots and days off. Timed jobs are only offered to providers who work then.
- **Gallery:** up to 12 past-work photos with captions, including before-and-after pairs with a drag slider.
- **Public profile:** cover photo, rating and rating bars, reviews, gallery and badges (Identity checked, jobs done, Top rated, years of experience, "Often praised").

### Chat and calls

- One chat per customer and provider per job. While a job takes bids, the customer and each provider offered it can talk. Once someone is hired, the other chats become read-only.
- Message kinds: text, photo, voice note, location and call records.
- Live over WebSocket: new messages, typing dots, read ticks, online dot.
- Edit or delete your own message within 5 minutes.
- Translate a message between English and Nepali (when switched on).
- Block, mute and report.
- Phone numbers and email addresses in messages are replaced with dots before the other person sees them.
- Voice calls inside the app over WebRTC, peer to peer, so no phone numbers are shown. Incoming calls ring the phone even when the app is closed, through a push notification and a call screen.
- A chats list with search, filters and unread counts.

### Notifications

- In-app inbox opened from a bell, with an unread count.
- Push notifications on Android and iOS through Firebase for job updates, messages and calls. Tapping one opens the chat, job or inbox. The website has no push.
- Critical messages (bid won, disputes, escrow decisions and similar) fall back to SMS when push fails.
- A burst of chat messages becomes one notification.

### Money and escrow

- A double-entry ledger; each job has its own escrow account.
- 10% commission on what the provider receives (configurable).

| Situation | Outcome |
| --- | --- |
| Cancelled before work starts | Full refund to the customer |
| Provider cancels mid-work | Full refund to the customer |
| Customer cancels mid-work | Held 72 hours for admin review, then split 50/50 if undecided |
| One side confirms completion | Released to the provider automatically after 72 hours |
| Dispute raised | Auto-release stops; an admin decides |
| Bids but no choice | Job expires 24 hours after the first bid; no money moves |
| Book now job nobody takes | Job expires and the payment returns |

Job statuses: Waiting for bids, Searching further, No bids yet, Provider assigned, In progress, Completed, Cancelled, In dispute, Expired.

### Safety

- Start code at the door.
- SOS during a job alerts admins live and texts the person's emergency contact, with their location if available.
- Either side can report the other once per job, and report any message.
- Automatic flags when a chat message shares a Nepali mobile number or talks about paying outside the app. Messages are never blocked.
- Blocking stops messages both ways and keeps the two people out of each other's future jobs.

### Help and support

- Help screen with the helpline number and conversations with the team, optionally about a specific job. Up to 3 open conversations per person.
- Admin replies arrive live and as notifications.

### Admin back office (`/admin`)

Admin access can only be granted from the command line. Every admin change is written to an audit log.

| Page | What it does |
| --- | --- |
| Overview | Counts, money, what needs attention, the last 14 days, page views |
| People | Search and filter people; one person's profile, wallet, jobs, reviews, flags and history; suspend or unsuspend; identity check with document photos and approve or reject |
| Jobs | Search and filter jobs; one job with its bids, every chat (including hidden numbers, edits and deleted messages), ledger and review; resolve escrow by percentage; close warranty claims |
| Payments | Ledger entries, where the money sits, and a check that the books balance |
| Withdrawals | Record a withdrawal as sent with its reference, or refuse it |
| Support | Inbox, reply and close |
| Safety | Reports and automatic flags, with the outcome recorded |
| Services | Edit, hide or add services, guide prices, category text and Nepali names; site settings such as the helpline, company details and the festival strip |
| Reports | Daily activity, services and top providers over a date range; CSV download |
| Audit log | Every admin action |

### Across the app

- English and Nepali throughout, with a test that fails when a translation is missing.
- Light and dark themes, or following the device.
- Layouts for phone, tablet and desktop: bottom tabs on phones, a sidebar on wide screens.
- Skeleton loading, illustrated empty states, error states with retry, and pull to refresh.
- Privacy-friendly page-view counting: a day, a page and a count, with no cookies or user IDs.
- Customer tabs: Home, My jobs, Wallet, Profile. Provider tabs: Home, Find work, My work, Profile.

## API summary

All routes are under `/v1` and need `Authorization: Bearer <access_token>`, except login, the public catalogue, settings and `/healthz`. The main groups:

| Group | Routes |
| --- | --- |
| Auth | `auth/otp/request`, `auth/otp/verify`, `auth/refresh`, `auth/logout` |
| Me | `me` (get, update, delete), `me/provider-profile`, `me/online`, `me/devices`, `me/emergency-contact`, `me/favorites`, `me/past-work`, `me/documents`, `me/verification`, `me/earnings`, `me/withdrawals`, `me/availability`, `me/gallery`, `me/deletion` |
| Jobs | `jobs` (create, list), `jobs/feed`, `jobs/assigned`, `jobs/{id}` and under it: `bids`, `bids/{bidID}/accept`, `take`, `start`, `start-code`, `confirm`, `cancel`, `dispute`, `reschedule`, `review`, `warranty-claim`, `report`, `sos`, `photos`, `videos`, `tracking`, `receipt`, `chat` |
| Chat | `chats`, `chats/unread`, `chats/settings`, `chats/{id}` and under it: `messages`, `files`, `read`, `call`, `block`, `mute`, message `report` and `translate` |
| Live | `realtime/ticket`, then `realtime?ticket=` (WebSocket) |
| Other | `catalog`, `settings`, `wallet`, `notifications`, `providers/{id}` and gallery, `support/threads`, `views`, `media/videos/{id}` |
| Admin | `admin/overview`, `users`, `jobs`, `payments`, `money`, `withdrawals`, `support`, `flags`, `catalog`, `settings`, `reports`, `reports.csv`, `actions`, `traffic`, `documents` |
| Development only | `dev/wallet/top-up` |

## Not built yet

From the READMEs, checked against the code where possible:

- eSewa and Khalti top-ups, and automatic payouts. Admins send withdrawals by hand.
- Live updates for bids and job status. Chat and support are live; the rest refresh on screen.
- Google and Apple sign-in.
- Free-text parsing of job requests; the app sends the category directly.
- Tagging cancellations as valid or invalid, three-strike penalties and lowering a provider's priority.
- Sharing a provider's location while the app is in the background.
- A paid map tile provider; maps use OpenStreetMap's public server.
- Legal pages are drafts that need a Nepali lawyer's review, and the Nepali translations need a native speaker's review.

The mobile README still lists push notifications, in-app account deletion and a branded launch screen as missing, but all three are in the code now.
