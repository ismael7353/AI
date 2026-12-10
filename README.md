# AutoReply AI

Flowphone is focused on two tasks: scheduled AI replies for contacts you approve, and reply suggestions from screenshots. Scenarios, workflows, and the separate journal are no longer part of the app navigation.

## Automatic replies

1. In **AutoReply**, choose OpenAI, Gemini, or OpenRouter and save that provider's API key. The key is encrypted with Android Keystore. OpenRouter defaults to Google's free Gemma 4 31B text-and-vision model to avoid the random free router selecting reasoning models that can consume the reply token limit. Free-model availability and rate limits are controlled by OpenRouter and are not guaranteed.
   Use an OpenRouter API key (`sk-or-v1-...`) from [openrouter.ai/keys](https://openrouter.ai/keys), not its short-lived JWT access token. If OpenRouter rejects or expires the key, create a replacement and update it in AutoReply. If a provider returns HTTP 429 or OpenRouter returns HTTP 401, the app pauses further requests to that provider until you verify its quota/key and explicitly reactivate it in AutoReply.
2. Grant notification access in Android settings and select the messaging apps to monitor.
3. As notifications arrive, the app keeps the displayed contact name, source app, and last-seen time locally. It does not read or send message bodies for contacts that you have not selected.
4. Select a contact, set the relationship, optionally specify gender (never inferred), and add one or more daily time windows. Choose a response style and delay for each window.
5. Enable automatic replies. A contact without an active time window is never replied to. Delayed replies are cancelled when a newer notification arrives for that contact, automation is disabled, or that contact's settings change.

The app only sends through an Android notification action that supports quick replies. If the source app does not expose that action or the sender cannot be identified reliably, no reply is sent. Android's notification contents vary by messaging app.

## Supabase conversation context

The Supabase migration is [`supabase/migrations/20261209200100_conversation_memory.sql`](supabase/migrations/20261209200100_conversation_memory.sql). Apply it once if it has not already been applied.

In **AutoReply → Mémoire des conversations**, save the project URL and its public anon/publishable key, sign in with Supabase Auth, then choose **Tester la base**. This performs an authenticated read of `conversation_messages`; it does not write a test message. Enable conversation memory only if you consent to storing selected contacts' incoming messages and sent replies. For each selected contact message, the app inserts the incoming message and reads up to 6 recent messages from that conversation. The history is included in the AI request only when an automatic reply is eligible; after sending, the outgoing reply is stored. Messages may be recorded even when the contact is outside an active reply window, so they can provide context later. If the incoming insert or context read fails, it does not send an automatic reply. Stored conversation rows are scheduled for deletion after 30 days.

Only use the public Supabase key in the app, never `service_role`. User sessions and project credentials are encrypted with Android Keystore. Supabase conversation memory is separate from the local contact-name list.

## Reply from a screenshot

Open **Capture IA**, choose a screenshot, and optionally describe the tone or context. The image is sent to the configured AI provider to produce an editable suggestion; it is not added to Supabase and is never sent automatically. Review the text, then copy it into the messaging app yourself. The provider's privacy terms apply to the image you submit.

## Build and verify

Prerequisites: Flutter stable and Android SDK.

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

Debug APK: `build\app\outputs\flutter-apk\app-debug.apk`.

The database connectivity test checks authenticated read access, not an end-to-end live notification send. End-to-end behavior also depends on the configured provider, Supabase project policies, Android notification access, and the source messaging app.
