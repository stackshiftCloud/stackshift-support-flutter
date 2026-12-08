# Stackshift Support calls for Flutter

In-app voice calls for [`stackshift_support`](https://pub.dev/packages/stackshift_support). This plugin bridges the native Stackshift Support call engines: the `StackshiftSupportCalls` CocoaPod on iOS and `cloud.stackshift:support-calls` on Android.

```sh
flutter pub add stackshift_support stackshift_support_calls
```

```dart
final client = StackshiftSupportClient(
  apiOrigin: Uri.parse('https://api.example.com'),
  publishableKey: publishableKey,
);
await client.startAnonymous();
await StackshiftSupportCalls.configureClient(
  client,
  options: const SupportCallsOptions(displayName: 'My App'),
);
```

`configureClient` hands the client's access token to the native engine, sets `client.callMedia` and routes system call taps to `client.openCall`. The messenger then shows the call button when the workspace has calls enabled. `SupportCalls.handlePush(data)` passes call pushes to the native engine, and `SupportCalls.capabilities()` reports whether system call UI, VoIP push and full-screen call alerts are available on the device.

Host setup:

- iOS 16 or later. Add `NSMicrophoneUsageDescription` to `Info.plist`, add these two lines to the top of `ios/Podfile`, then `pod install`:

  ```ruby
  source 'https://github.com/stackshiftCloud/stackshift-podspecs.git'
  source 'https://cdn.cocoapods.org/'
  ```
- Android `minSdk` 24 or later, with `mavenCentral()` in the app's repositories. Add `<uses-permission android:name="android.permission.RECORD_AUDIO" />` to `AndroidManifest.xml`.

Licensed under the MIT licence. Copyright (c) 2026 Stackshift Cloud Limited.
