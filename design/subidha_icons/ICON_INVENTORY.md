# Subidha360 icon inventory

Every icon the app and website use today, grouped by meaning, with the Rive artboard that should replace each group. Use it to plan the rest of the animated icon set in `design/subidha_icons`.

- Taken from `mobile/lib` on 21 December 2026: 190 distinct Material icons, which reduce to the 116 artboards below (plus 9 optional service category icons).
- "Replaces" lists the Material icon names (`Icons.<name>`) each artboard stands in for. Outlined and filled pairs become one artboard, because the `active` state covers the filled look.
- "Where" names the main screens, as `feature/file` under `mobile/lib`.
- The drawing rules, state machine and view model are in `ICONS.md`. Every new artboard follows them.
- Artboard names and motions marked "suggested" are proposals, not decisions.

## Status key

| Status | Meaning |
| --- | --- |
| Pilot | Built in stage 1 |
| Built | Built after the pilot |
| Stage 2 | Named in the brief, not built |
| New | In the app but not in the brief |

## 1. Navigation and tabs

| Artboard | Meaning | Replaces | Where | Status |
| --- | --- | --- | --- | --- |
| `ic_home` | Home tab and link | `home_outlined`, `home_rounded` | home/home_screen, core/widgets/site_scaffold | Pilot |
| `ic_jobs` | My jobs tab, job lists | `work_outline_rounded`, `work_rounded`, `assignment_outlined` | home/home_screen, jobs/my_jobs_tab, admin nav | Pilot (drawn as a clipboard; the app uses a briefcase for the tab) |
| `ic_wallet` | Wallet tab, payments | `account_balance_wallet_outlined`, `account_balance_wallet_rounded` | home/home_screen, admin nav, landing | Pilot |
| `ic_profile` | Profile tab, a person | `person_outline_rounded`, `person_rounded` | home/home_screen, site header | Pilot |
| `ic_find_work` | Provider "Find work" tab | `travel_explore_outlined`, `travel_explore_rounded` | home/home_screen, jobs/my_jobs_tab | Built |
| `ic_my_work` | Provider "My work" tab, become a provider | `handyman_outlined`, `handyman_rounded`, `construction_rounded` | home/home_screen, site drawer, jobs/job_map | Built |
| `ic_services` | Services link, all categories | `grid_view_rounded`, `apps_rounded` | site drawer, catalog/services_page | Built |
| `ic_menu` | Open the site drawer | `menu_rounded` | core/widgets/site_scaffold | Built |
| `ic_back` | Back | `arrow_back_rounded`, `chevron_left_rounded` | admin/admin_widgets | Built |
| `ic_forward` | Go, next, open | `arrow_forward_rounded`, `chevron_right_rounded` | everywhere (the most used icon) | Built |
| `ic_expand` | Scroll down, expand | `keyboard_arrow_down_rounded` | chat/chat_screen | Built |
| `ic_close` | Close, remove | `close_rounded` | chat, photo and video pickers | Built |
| `ic_more` | More actions | (none today) | – | Built |
| `ic_logout` | Log out, leave admin | `logout_rounded`, `exit_to_app_rounded` | home/profile_tab, admin/admin_widgets | Built |

## 2. Search and filters

| Artboard | Meaning | Replaces | Where | Status |
| --- | --- | --- | --- | --- |
| `ic_search` | Search | `search_rounded` | landing, services, chats, admin | Pilot |
| `ic_search_off` | Nothing found | `search_off_rounded` | services, chats, empty states | Built |
| `ic_filter` | Filters, settings | `tune_rounded` | info/info_pages | Built |
| `ic_filter_off` | No results for this filter | `filter_list_off_rounded` | jobs/my_jobs_tab | Built |
| `ic_person_search` | Find a person | `person_search_outlined` | admin people, empty states | Built |

## 3. Jobs and bidding

| Artboard | Meaning | Replaces | Where | Status |
| --- | --- | --- | --- | --- |
| `ic_post_job` | Post a job, add | `add_rounded`, `post_add_rounded`, `add_task_rounded` | home, seeker dashboard, favorites | Built |
| `ic_bid` | A bid, a price tag | `sell_outlined`, `sell_rounded` | dashboards, inbox, job guidance | Built |
| `ic_book_now` | Fixed price, instant | `bolt_rounded`, `bolt_outlined` | catalog, service page, chat | Built |
| `ic_done` | Done, confirmed | `check_rounded`, `done_rounded`, `check_circle_rounded`, `check_circle_outline`, `check_circle_outline_rounded`, `task_alt_rounded` | everywhere | Built |
| `ic_cancel` | Cancelled, refused | `cancel_outlined`, `do_not_disturb_on_outlined` | admin overview, info pages | Built |
| `ic_dispute` | Dispute, admin decision | `gavel_rounded` | job guidance, admin jobs | Built |
| `ic_waiting` | Waiting, in review | `hourglass_empty_rounded`, `hourglass_top_rounded`, `timer_outlined` | job detail, verification | Built |
| `ic_clock` | Time, scheduled | `schedule_rounded`, `lock_clock_outlined` | chat, job guidance, info pages | Built |
| `ic_history` | History, audit log, past jobs | `history_rounded` | admin audit, money pages, empty states | Built |
| `ic_rebook` | Book again, retry | `replay_rounded`, `refresh_rounded` | landing, favorites, chat | Built |
| `ic_handshake` | Hired, agreed | `handshake_outlined`, `handshake_rounded` | jobs/my_jobs_tab, landing | Built |
| `ic_no_jobs` | No jobs | `work_off_outlined` | admin/jobs_pages | Built |
| `ic_sparkle` | A tip or suggestion | `auto_awesome_rounded` | jobs/job_detail_screen | Built |
| `ic_package` | What is included | `inventory_2_outlined` | catalog/landing_page | Built |

## 4. Dates and schedule

| Artboard | Meaning | Replaces | Where | Status |
| --- | --- | --- | --- | --- |
| `ic_calendar` | A date | `event_outlined`, `date_range_rounded` | dashboards, job detail, admin money | Built |
| `ic_calendar_ok` | Available | `event_available_outlined` | provider tools, provider summary | Built |
| `ic_calendar_off` | Day off | `event_busy_outlined` | provider/availability_screen | Built |
| `ic_reschedule` | Change the time | `edit_calendar_outlined` | jobs/job_detail_screen | Built |

## 5. Location and maps

| Artboard | Meaning | Replaces | Where | Status |
| --- | --- | --- | --- | --- |
| `ic_pin` | A place | `place_outlined`, `location_on_rounded`, `location_pin` | job detail, chat, maps | Built |
| `ic_my_location` | Use my location | `my_location_rounded`, `near_me_rounded` | location fields, job map | Built |
| `ic_location_off` | Location not shared | `location_disabled_rounded` | jobs/job_map | Built |
| `ic_directions` | Get directions | `directions_rounded` | jobs/job_map | Built |
| `ic_lost` | Page not found | `explore_off_rounded` | info/not_found_page | Built |

## 6. Chat and calls

| Artboard | Meaning | Replaces | Where | Status |
| --- | --- | --- | --- | --- |
| `ic_chat` | Messages | `chat_bubble_outline_rounded`, `chat_outlined`, `forum_outlined` | chat, dashboards, job cards | Pilot |
| `ic_chat_read` | All read | `mark_chat_read_outlined`, `done_all_rounded` | chats list, admin support | Built |
| `ic_send` | Send | `send_rounded` | chat, support, admin | Built |
| `ic_call` | Call | `call_outlined`, `call_rounded` | chat, favorites, support | Built |
| `ic_call_end` | Hang up | `call_end_rounded` | chat/call | Built |
| `ic_call_missed` | Missed call | `call_missed_rounded` | chat/chat_screen | Built |
| `ic_mic` | Voice note, microphone on | `mic_rounded`, `mic_none_rounded` | chat, call | Built |
| `ic_mic_off` | Muted | `mic_off_rounded` | chat/call | Built |
| `ic_speaker` | Loudspeaker | `volume_up_rounded` | chat/call | Built |
| `ic_earpiece` | Earpiece | `hearing_rounded` | chat/call | Built |
| `ic_play` | Play | `play_arrow_rounded`, `play_circle_fill_rounded` | voice notes, video tiles | Built |
| `ic_pause` | Pause | `pause_rounded` | chat/chat_media | Built |
| `ic_translate` | Translate, language | `translate_rounded` | language switch, profile, chat | Built |
| `ic_copy` | Copy | `copy_rounded`, `copy_all_rounded` | chat, admin identity | Built |
| `ic_report` | Report | `flag_outlined` | chat/chat_screen | Built |
| `ic_block` | Block, suspended | `block_rounded` | chat, admin people, inbox | Built |
| `ic_mute` | Notifications off | `notifications_off_outlined` | chat, chats list | Built |
| `ic_unmute` | Notifications on | `notifications_active_outlined` | chat/chat_screen | Built |
| `ic_dot` | Online, recording | `circle`, `fiber_manual_record` | chat, camera | Built |

## 7. Notifications

| Artboard | Meaning | Replaces | Where | Status |
| --- | --- | --- | --- | --- |
| `ic_bell` | Inbox | `notifications_none_rounded` | notifications/inbox_tab, empty states | Pilot |
| `ic_celebrate` | Good news | `celebration_rounded` | notifications/inbox_tab | Built |

## 8. Money

| Artboard | Meaning | Replaces | Where | Status |
| --- | --- | --- | --- | --- |
| `ic_escrow` | Money held safely, locked | `lock_outline_rounded`, `lock_rounded` | dashboards, landing, chat, info pages | Pilot |
| `ic_payments` | Earnings, payments | `payments_outlined`, `savings_outlined` | provider dashboard, profile, admin | Built |
| `ic_receipt` | Receipt, transactions | `receipt_long_outlined`, `receipt_long_rounded` | wallet, receipt, job detail | Built |
| `ic_money_in` | Money in | `south_west_rounded` | wallet/wallet_tab | Built |
| `ic_money_out` | Money out, withdrawal | `north_east_rounded`, `outbound_outlined`, `outbox_outlined` | wallet, admin withdrawals | Built |
| `ic_bank` | Bank account | `account_balance_outlined` | provider/earnings_screen | Built |
| `ic_commission` | Commission, percent | `percent_rounded` | provider dashboard, info pages | Built |
| `ic_refund` | Refunds policy | `currency_exchange_rounded` | home/profile_tab | Built |
| `ic_trend` | Earnings rising | `trending_up_rounded` | home/provider_dashboard | Built |
| `ic_print` | Print | `print_rounded` | jobs/receipt_screen | Built |
| `ic_download` | Download | `download_rounded` | admin/money_pages | Built |

## 9. Trust, safety and identity

| Artboard | Meaning | Replaces | Where | Status |
| --- | --- | --- | --- | --- |
| `ic_verified` | Verified badge | `verified_rounded`, `verified_outlined` | profile, admin people, verification | Built |
| `ic_guarantee` | 30-day guarantee, protected | `verified_user_outlined`, `verified_user_rounded`, `shield_outlined` | landing, job detail, site drawer, admin safety | Built |
| `ic_id_card` | Identity documents | `badge_outlined` | provider dashboard, profile, verification | Built |
| `ic_selfie` | Selfie with the card | `face_retouching_natural_rounded` | provider/verification_screen | Built |
| `ic_sos` | SOS | `sos_rounded` | jobs/safety_widgets, admin overview | Built |
| `ic_emergency_contact` | Emergency contact | `contact_emergency_outlined` | home/profile_tab | Built |
| `ic_start_code` | Start code at the door | `pin_outlined` | jobs/safety_widgets | Built |
| `ic_police` | Safety help | `local_police_outlined` | jobs/safety_widgets | Built |
| `ic_privacy` | Privacy policy | `privacy_tip_outlined` | home/profile_tab | Built |
| `ic_admin` | Admin dashboard | `admin_panel_settings_outlined` | home/profile_tab | Built |

## 10. Ratings and saved

| Artboard | Meaning | Replaces | Where | Status |
| --- | --- | --- | --- | --- |
| `ic_star` | Rating | `star_outline_rounded`, `star_rounded` | dashboards, provider summary, review sheet | Built |
| `ic_saved` | Saved provider | `bookmark_border_rounded`, `bookmark_rounded` | favorites, chat, profile | Built |
| `ic_like` | Often praised | `thumb_up_alt_outlined`, `thumb_up_alt_rounded` | provider summary and showcase | Built |
| `ic_heart` | Thanks, a favourite | `favorite_rounded` | jobs/create_job_screen | Built |
| `ic_medal` | Achievement badges | `military_tech_rounded`, `workspace_premium_rounded` | jobs/provider_showcase | Built |

## 11. Photos, video and camera

| Artboard | Meaning | Replaces | Where | Status |
| --- | --- | --- | --- | --- |
| `ic_camera` | Take a photo, show the problem | `photo_camera_outlined`, `photo_camera_rounded` | home, chat, show problem | Built |
| `ic_add_photo` | Add a photo | `add_a_photo_outlined` | gallery, verification, problem photos | Built |
| `ic_gallery` | Photo library | `photo_library_outlined`, `photo_library_rounded` | gallery, provider tools, chat | Built |
| `ic_image` | One photo | `photo_outlined`, `image_outlined` | chat, admin chat, info pages | Built |
| `ic_image_broken` | Photo failed to load | `broken_image_outlined` | provider widgets, chat media | Built |
| `ic_video` | Record or add a clip | `videocam_outlined`, `video_call_outlined` | show problem, problem videos | Built |
| `ic_camera_flip` | Switch camera | `cameraswitch_rounded` | jobs/show_problem_screen | Built |
| `ic_torch` | Torch on and off | `flashlight_on_rounded`, `flashlight_off_rounded` | jobs/show_problem_screen | Built (one artboard: `active` is on) |
| `ic_compare` | Before and after | `compare_rounded`, `compare_arrows_rounded` | gallery, before-and-after slider | Built |
| `ic_pdf` | A PDF document | `picture_as_pdf_outlined` | verification, admin identity | Built |

## 12. Editing and forms

| Artboard | Meaning | Replaces | Where | Status |
| --- | --- | --- | --- | --- |
| `ic_edit` | Edit | `edit_outlined`, `edit_note_rounded` | profile, chat, legal pages | Built |
| `ic_delete` | Delete | `delete_outline_rounded` | chat, profile, gallery, verification | Built |
| `ic_radio` | A choice | `radio_button_unchecked`, `radio_button_off_rounded`, `radio_button_checked_rounded` | create job, provider dashboard | Built (one artboard: `active` is chosen) |
| `ic_document` | Terms, a document | `description_outlined` | home/profile_tab | Built |

## 13. Help and status

| Artboard | Meaning | Replaces | Where | Status |
| --- | --- | --- | --- | --- |
| `ic_support` | Help and support | `support_agent_outlined`, `help_outline_rounded` | dashboards, home, profile, admin nav | Built |
| `ic_info` | Information | `info_outline_rounded`, `info_rounded` | banners, profile, snackbars | Built |
| `ic_warning` | Warning | `warning_amber_rounded` | snackbars, admin identity, job guidance | Built |
| `ic_error` | Error | `error_outline_rounded`, `error_rounded` | snackbars, chat, admin | Built |
| `ic_offline` | Cannot reach the server | `cloud_off_rounded`, `wifi_off_rounded` | every error state | Built |
| `ic_online` | Receiving jobs | `wifi_tethering_rounded` | home/provider_dashboard | Built |

## 14. Appearance

| Artboard | Meaning | Replaces | Where | Status |
| --- | --- | --- | --- | --- |
| `ic_theme_light` | Light mode | `light_mode_rounded` | core/theme/theme_mode | Built |
| `ic_theme_dark` | Dark mode | `dark_mode_rounded` | core/theme/theme_mode | Built |
| `ic_theme_auto` | Follow the device | `brightness_auto_rounded`, `contrast_rounded` | theme switch, profile | Built |

## 15. Admin back office

| Artboard | Meaning | Replaces | Where | Status |
| --- | --- | --- | --- | --- |
| `ic_admin_overview` | Overview | `space_dashboard_outlined` | admin nav | Built |
| `ic_admin_people` | People | `people_alt_outlined`, `person_add_alt_rounded` | admin nav, overview | Built |
| `ic_admin_services` | Edit the catalogue | `design_services_outlined` | admin nav | Built |
| `ic_admin_reports` | Reports | `insert_chart_outlined_rounded` | admin nav | Built |

Admin also reuses `ic_jobs`, `ic_wallet`, `ic_money_out`, `ic_support`, `ic_guarantee` and `ic_history`.

## 16. Service categories

These already exist as hand-drawn animated glyphs in Flutter code (`mobile/lib/core/widgets/service_icons.dart`), each with its own accent colour. They also have a Material icon that is used in a few places. Decide whether Rive replaces the Flutter glyphs or only the Material ones.

All 9 are built (prefixes 117 to 125). Their accent is bound to `IconVM.accent` like every other icon, so the app sets the category colour below at run time; the file default stays the brand teal.

| Artboard | Category | Replaces | Flutter glyph today | Accent |
| --- | --- | --- | --- | --- |
| `ic_cat_plumbing` | Plumbing | `plumbing_rounded` | Tap that drips | `#0E8FA0` |
| `ic_cat_electrical` | Electrical | `electrical_services_rounded` | Bolt that flashes | `#D98A00` |
| `ic_cat_cleaning` | Cleaning | `cleaning_services_rounded` | Broom that sweeps | `#15924A` |
| `ic_cat_carpentry` | Carpentry | `carpenter_rounded` | Hammer | `#9A5B26` |
| `ic_cat_painting` | Painting | `format_paint_rounded` | Paint roller | `#C0397F` |
| `ic_cat_appliances` | Appliances | `kitchen_rounded` | Washing machine | `#4F5BD5` |
| `ic_cat_computer` | Computer & Wi-Fi | `laptop_mac_rounded` | Laptop | `#1A6FE0` |
| `ic_cat_pest` | Pest Control | `pest_control_rounded` | Bug | `#CF4A12` |
| `ic_cat_other` | Any other service | `home_repair_service_rounded` | House | `#475467` |

## Totals

| Group | Artboards |
| --- | --- |
| Pilot (built) | 8 |
| Built after the pilot | 108 |
| Stage 2 (in the brief), not built | 0 |
| New (not in the brief), not built | 0 |
| **All, without categories** | **116** |
| Service categories (built) | 9 |

## Suggested build order

1. **Stage 2** as briefed: the 16 named icons.
2. **Tabs and navigation** still missing: `ic_find_work`, `ic_my_work`, `ic_services`, `ic_forward`, `ic_menu`, `ic_logout`.
3. **Status icons** seen on almost every screen: `ic_done`, `ic_offline`, `ic_info`, `ic_warning`, `ic_error`, `ic_waiting`, `ic_clock`.
4. **Chat and calls**, then **money**, then **trust and safety**.
5. **Admin** last: staff only, so the lowest value for animation.

Icons used once on a staff-only or rarely seen screen (`ic_police`, `ic_selfie`, `ic_pdf`, `ic_package`) could stay as Material icons.
