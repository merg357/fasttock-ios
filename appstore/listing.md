# FastTock: Just a Fasting Timer — App Store Connect listing pack (PREPARED, not submitted)

Copy mirrors the filed Google Play listing for the same app (source:
`/home/hatch/workspace/google-play-apps/fasting-timer/release/listing/listing-text.md`),
with store wording adapted for the App Store. The shipped core is Android
v1.0.0 (vc4), Jim-approved 2026-11-19 and filed to Play 2026-11-24 —
pricing parity: FREE + $0.99 `pro_unlock`.

## Identity
- **Name:** `FastTock: Just a Fasting Timer` (30)
- **Subtitle:** `Just a basic fasting timer` (26)
- **Bundle ID:** com.mergifystudios.fasttock
- **SKU:** fasttock-ios
- **Categories:** Health & Fitness (primary)
- **Price:** Free app + one $0.99 non-consumable IAP `pro_unlock` (StoreKit product submitted with the version; paywall screenshot in the review pack). No subscriptions.
- **Age rating:** expected 4+ (questionnaire at submission; no objectionable content).

## Promotional text (170 chars)
Just a basic fasting timer. No subscription, no coaching, no feed. 16:8, 18:6, 20:4, OMAD — tap start, it buzzes when you're done. Pro is $0.99, once.

## Description
The big fasting apps charge $39.99 a year to watch a clock. FastTock is the clock.

16:8, 18:6, 20:4, OMAD. Tap start. It buzzes when you're done. That's it.

Pick a plan, tap start, and the timer counts down to your target. When your fast reaches its target, FastTock lets you know. That's the whole app — built for people who looked at the big fasting apps, saw the subscriptions, the coaching feeds, the streak shaming and the AI everything, and just wanted the timer.

**The timer**
- Standard plans built in: 16:8, 18:6, 20:4, and OMAD 23:1.
- Elapsed time, remaining time, and percent of target, on one clean ring.
- The timer runs from your start time, not from a ticking counter — close the app, restart your phone, come back tomorrow: the fast is exactly where the clock says it should be.
- End early whenever you like. The fast is saved to your history either way.

**Free, honestly**
The free app is the whole core job: the timer, all four standard plans, your last 30 days of history, and a notification when your fast reaches its target. No ads, no account, no trial clock ticking over the features.

**Pro — one payment, no subscription**
A single one-time unlock ($0.99) adds:
- Unlimited history
- Streaks (current and longest)
- A simple weight log with a trend chart — you type the number in yourself
- Custom plans (any length from 1 to 168 hours)
- CSV export of your full history

Pay once and it's yours. There is no subscription in this app, at any price, ever.

**Private by design**
Everything is stored on your device. FastTock has no account, no analytics, and no trackers. Uninstall and it's all gone.

**Not medical advice**
FastTock is a timer and a log. It does not diagnose, treat, or recommend anything, and it does not tell you whether to fast, how long to fast, or what to eat. Talk to a qualified clinician about fasting — especially if you are pregnant, under 18, or managing a medical condition.

## Keywords (100 chars)
intermittent fasting,16:8,18:6,20:4,omad,fast tracker,streaks,weight log,csv export

## URLs
- **Privacy Policy URL:** https://mergifystudios.com/fasttock/privacy.html
- **Support URL:** https://mergifystudios.com/ (fleet site; app page where published)

## App Privacy label
Data Not Collected — the app is fully on-device (localStorage only), no
accounts, no analytics, no trackers. Declare "Data Not Collected" at
submission.

## App Review Information
- **Sign-in required:** No.
- **Notes:** The timer is the whole app: pick a plan on the Timer tab and tap
  start; the fast-complete alert is a local notification armed at start.
  The Pro unlock is the $0.99 non-consumable `pro_unlock`; the paywall is in
  More → FastTock Pro card. See BUILD-RECORD-IOS.md for the bridge surface
  and the iOS cuts applied to the core (promo-code entry removed per the
  fleet's iOS rule; ongoing-notification adaptation noted there).
