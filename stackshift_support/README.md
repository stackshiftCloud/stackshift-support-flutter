# Stackshift Support for Flutter

Install with `flutter pub add stackshift_support`. Create `StackshiftSupportClient(apiOrigin: Uri.parse(origin), publishableKey: key)`, then call `startAnonymous()` or `identify(serverAssertion)`. Identity assertions must be minted by your backend. HTTPS is required outside loopback development.

```dart
import 'package:stackshift_support/stackshift_support.dart';

final client = StackshiftSupportClient(
  apiOrigin: Uri.parse('https://api.example.com'),
  publishableKey: publishableKey,
);
await client.startAnonymous();
// In a MaterialApp:
StackshiftMessengerView(client: client, languageCode: 'fr');
```

In-app voice calls need the companion plugin [`stackshift_support_calls`](https://pub.dev/packages/stackshift_support_calls).

`StackshiftMessengerView` provides list/create/unread and conversation navigation. `StackshiftConversationView` opens a specific conversation or creates one when no ID is supplied. Both use the host Material theme. Labels support `en`, `fr` and `pcm`; user content and server-written system messages are unchanged. `languageCode` accepts a language tag (`fr`, `fr_FR`, `pcm-NG`); when omitted the device locale is used, and any other language falls back to English. While an SDK view is visible and the app is resumed, the client holds one realtime event stream (`GET /support/native/v1/events`) and refreshes only what changed: new messages are fetched after the last loaded sequence, redactions and conversation state refetch that conversation, case updates refresh only that conversation's case status, and the list updates unread counts and previews. The stream resumes from its last event ID after reconnects (exponential backoff with jitter, capped at 30 seconds). Only while the stream is disconnected, visible screens fall back to a 30-second refresh. Backgrounding or closing the SDK views closes the stream; resuming reconnects and refreshes. Pending attachment scans are still checked every five seconds until each file is ready or rejected, because scan status has no stream event. Older history remains available, refresh revalidates retained redactions, and Latest returns to the newest message. Resolved conversations allow replies that reopen them. Forbidden/unavailable conversations and expired sessions disable sending.

## Messenger design, branding and launcher

The messenger follows Material 3 with Home, Messages and Help tabs. It is dark by default; pass `brightness: Brightness.light` (or `Theme.of(context).brightness` to follow the host). The accent is the workspace `primary_color` from `POST /support/native/v1/bootstrap`, or `accentColor` when the host sets one; text on the accent is black or white by contrast. Pass `onClose` to show a close button. Home shows the greeting, who is here (`GET /availability`), an ask field, the latest open conversation, the workspace quick questions (they send at once) and help search (`GET /knowledge/search`, articles from `GET /knowledge/articles/{locale}/{slug}`). Conversations show what the AI checked, the handover findings, the reply-address card, the waiting strip, quick replies after an AI answer and an offline banner. "Powered by StackShift" shows when bootstrap `show_attribution` is true.

New API: `client.loadBranding()` and `client.branding` (`SupportBranding`), `client.availability()` (`SupportAvailability`), `client.searchHelp(query)` and `client.helpArticle(article)`, `client.locale` (sent as `?locale=` on conversation and message reads), `SupportMessage.aiChecks`, `SupportConversation.aiState`, `.handover` and `.title`. `StackshiftConversationView` takes `initialMessage` (sent once when no conversation ID is given), `availability`, `strip`, `brightness` and `accentColor`. `StackshiftMessengerView` takes `onClose`, `brightness`, `accentColor`, `conversationActionBuilder` (an app bar action) and `conversationStripBuilder` (a strip above the thread). `StackshiftSupportLauncher(client: client, onPressed: open)` is an optional 56 dp launcher with an unread badge.

## Sessions, notifications and drafts

Sessions from `startAnonymous()` and `identify()` are persisted by the SDK in `flutter_secure_storage` (Keychain `first_unlock_this_device` on iOS, Keystore-backed storage on Android), keyed by API origin and publishable key. On launch call `restoreStoredSession()`, or call `startAnonymous()`/`identify()` directly: a stored, unexpired anonymous session is reused without a network call, and a stored identified session is reused only when the assertion's (unverified) `sub` matches. Refresh-token rotations are written to storage before the new tokens are used. Inject another store with `sessionStorage: MyStore()` (implement `SupportSessionStorage`), or pass `SupportMemorySessionStorage()` to keep tokens in memory only. Storage failures never block sign-in; the session then lives in memory. `restore(savedSession)` still accepts a host-managed session: the SDK neither stores it nor its refreshes, and removes any SDK-stored session. `logout()`, `destroy()` and a rejected refresh delete stored tokens; disposing the client keeps them. `logout()` clears local identity, private drafts and active requests immediately, then revokes the captured previous bearer without refreshing it. Network revocation can fail after local logout has completed. `destroy()` invalidates the current generation; late responses cannot repopulate old private state. Dispose a client owned by a closing host screen when it is no longer needed.

After restoring/authenticating the intended user, pass the notification data to `client.handlePush(message.data)`; it opens the UUID in `conversation_id`, falling back to a `deep_link` value. Links use `deepLinkScheme` (default `stackshift-support`): build them with `client.deepLink(id)` and open them with `client.handleDeepLink(uri)`. The legacy `stackshift-support://conversation/<uuid>` form is always accepted; other schemes and non-UUID IDs are rejected. `openConversation(id)` remains available. The ready-made messenger honors both existing pre-mount and newly received navigation intents. The API authorizes the destination. `refreshConversations()` notifies active list/thread controllers. Listen to `client.ticketsChanged` (a `ValueNotifier<int>`) to reload host ticket screens after ticket events or a stream resync. Register APNs/FCM rotations through `registerPush(token, appId, platform: 'ios'/'android')`. The host owns notification permission, provider setup and URL/intent registration.

Drafts and uncertain send intentions are memory-only and scoped by conversation. Failed sends keep an immutable original body, attachment IDs and idempotency key; the UI shows the original content separately from newer typing. Explicit retry sends that original intent. Success preserves newer text and removes consumed attachments. Definite 400/404/413/422 rejection permits correction with a new key. This is not a crash-persistent offline queue. Session changes clear all drafts.

## Paging and files

`conversationPage(cursor:)` returns typed items (unread count, last-message preview and author type), next cursor and unread total. `retainedConversations(lastKnownId)` bridges new pages to a known loaded boundary, avoiding gaps after bursts of new conversations. `messagePage(id, beforeSequence:, afterSequence:)` exposes sequence cursors; supply only one direction. The legacy list helpers return one page. Message metadata includes sender type/ID, sequence, AI attribution and redaction. Redacted messages hide body and attachment actions.

Use `reserveAttachment`, `uploadBytes`, `completeAttachment`, `attachmentStatus` and `downloadAttachment` for headless integration. `uploadBytes` reserves checksum-bound bytes, streams only returned presigned headers without bearer/cookies, completes, then fetches the actual status. It may return `scanning`; the UI polls pending files and only permits ready attachments in a message. The picker allows JPEG/PNG/WebP/PDF/plain text/MP4/QuickTime/WebM up to 10 MiB, at most five per message. Server quota, file validation, duration and scanning are authoritative. Upload cancellation follows composer disposal and session replacement. Downloads use the native save picker with a sanitized filename. The default HTTP timeout is 30 seconds, configurable with `requestTimeout`.

## Voice notes

The composer shows a microphone when the field is empty. A voice note records AAC in an MPEG-4 container (`audio/mp4`, `.m4a`, mono, 44.1 kHz, 64 kbps) for up to 5:00, uploads through `POST /audio` with `source_channel: flutter`, completes through `POST /audio/{id}/complete`, waits for the scan with `readyAttachment`, then sends. Audio attachments play in the thread with a waveform drawn from the file. Recording and playback use [`audio_waveforms`](https://pub.dev/packages/audio_waveforms).

Host setup:

- iOS: add `NSMicrophoneUsageDescription` to `Info.plist`, for example `<key>NSMicrophoneUsageDescription</key><string>Record voice notes for support.</string>`.
- Android: add `<uses-permission android:name="android.permission.RECORD_AUDIO" />` to `AndroidManifest.xml`. `minSdkVersion` must be 21 or higher.

If the microphone is refused, the composer shows the failure alert without Retry.

## Case progress

The exported `SupportCases` extension provides `caseStatus(conversationId)` and `confirmCaseAction(conversationId, receiptId, revision)`. Confirmation uses `If-Match` and sends no operation/argument body. The conversation controller refreshes case state on load, on resume and on `case.updated` stream events for that conversation; it clears state on session changes and rejects stale/disposed results. The ready-made view shows English/French/Pidgin progress, customer questions, exact persisted action/arguments, expiry and pending/error/reload feedback. A confirmation never implies the external effect succeeded.

## Engineering progress

Case status optionally includes `engineering_status`: `preparing`, `engineering`, `waiting_deployment`, `verified`, `failed`, or `cancelled`. The existing case panel renders localized English/French/Pidgin progress using the current conversation refresh. No repository IDs, diagnostic proofs, customer facts or credentials are returned. A draft PR is not a verified fix.

## Licence

MIT. Copyright (c) 2026 Stackshift Cloud Limited. See `LICENSE`.
