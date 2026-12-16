# Push notifications

Job updates, new messages and incoming calls reach a phone even while the app
is closed. The server sends them through Firebase Cloud Messaging (FCM) to every
phone linked to the person's account. Everything also stays in the in-app inbox.

## How it works

1. After sign-in, the app asks to allow notifications (Android 13 and later,
   and iPhones, show a prompt), gets the phone's FCM token and sends it to
   `PUT /v1/me/devices`.
2. When something happens, the server writes a notification to its outbox. A
   worker sends it by push. If no phone takes it and the message is critical,
   it goes by SMS instead.
3. Tapping a notification opens what it is about: the chat for a message or
   call, the job for a job update, or the inbox for anything else.
4. While the app is open, the phone shows nothing itself, so the app shows a
   message at the bottom with an Open button and updates the bell.
5. On sign-out the app unlinks the phone (`DELETE /v1/me/devices`) and retires
   the token, so the next person on that phone does not get the last person's
   notifications.

The website does not use push. It has the inbox and live updates instead.

The code is in `mobile/lib/features/notifications/push.dart` (app) and
`backend/internal/notify/` (server).

## Setup

The server is already set up: `FCM_PROJECT_ID` and `FCM_CREDENTIALS_FILE` point
at the `subidha360` Firebase project.

The app needs Firebase's settings file. Without it the app still builds and runs,
just without push.

### Android

1. In the [Firebase console](https://console.firebase.google.com/), open the
   `subidha360` project, then **Project settings → General → Add app → Android**.
2. Package name: `com.subidha360.app`. The nickname is up to you. The SHA-1 is
   not needed for push.
3. Download `google-services.json` and save it as
   `mobile/android/app/google-services.json`.
4. Rebuild the app (`flutter run` or `flutter build apk`).

The file is listed in `.gitignore`. It is not secret, but keeping it out of git
stops code scanners from flagging the API key inside it. Anyone building a
release needs their own copy.

### iPhone

This needs a Mac and an Apple developer account.

1. In the Firebase console, add an iOS app with the app's bundle ID, download
   `GoogleService-Info.plist` and add it to `ios/Runner` in Xcode.
2. In Apple's developer site, create an APNs key and upload it in Firebase under
   **Project settings → Cloud Messaging**.
3. In Xcode, turn on the **Push Notifications** capability and **Background
   Modes → Remote notifications**.

## Testing

1. Start the backend with the FCM settings above. If its log says "FCM is not
   configured", it is only logging pushes, not sending them.
2. Run the app on a phone or an emulator with Google Play (the system image must say
   "Google Play" or "Google APIs"), pointing at the backend:
   `flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8080`.
3. Sign in and allow notifications.
4. Close the app, then from another account send that person a chat message or
   a bid. The notification should appear within a few seconds.
5. Tap it. The app should open on that chat or job.

## Calls

On Android a call rings on the phone's own incoming-call screen, with the
ringtone, even when the app is closed or the screen is locked.

1. When a call starts, the server sends a data-only push (`call.ring`) that
   expires after 45 seconds, so a phone that comes online later does not ring
   for a call that is over. It is sent even when the app is open in the
   background, because a backgrounded app cannot ring by itself. An app that is
   open on screen ignores it and rings in the app as before.
2. The phone shows its call screen and tells the caller it is ringing.
3. **Answer** opens the app. If the app was closed, it missed the call's set-up,
   so it sends `ready` and the caller's phone sends the call again (`reoffer`).
4. **Decline** tells the caller straight away, through `POST /v1/chats/{id}/call`,
   since a closed app has no live connection.
5. If the caller gives up first, their phone sends `cancel`. The server pushes
   `call.cancel`, and the phone stops ringing and shows a missed call.

The code is in `mobile/lib/features/chat/ringing.dart` and
`backend/internal/chat/live.go`.

**Full-screen ringing on Android 14 and later.** Showing the call over the lock
screen needs the "full-screen intent" permission. Google grants it only to apps
whose main features include calling, declared in the Play Console under
**App content → Full-screen intent**. Without it the call still rings, as a
notification at the top of the screen.

**iPhones** get a plain "Incoming call" notification instead. Ringing an iPhone
like a phone call needs Apple's VoIP push (PushKit), which goes through Apple
directly rather than Firebase, and an Apple developer account to set up.
