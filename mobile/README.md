# One app for iPhone and Android

React Native with Expo SDK 58, the only one that Expo Go from the stores opens. Everything here must also run in Expo Go, so no native modules of our own.

## Structure
- `src/core`: the rules, without React. Every rule that can be tested goes here; `tests/core.test.ts` tries them.
- `src/store.ts`: the state and everything the app does. `src/services`: routes, reports, voice, reminders, accounts. `src/ui`: the screens.
- `map-page/`: the map, a small web page with MapLibre and the 3D car of `design/car.js`. It runs in a web view (`RoadMap.tsx`), or in a frame on the web (`RoadMap.web.tsx`). `npm run page` makes `src/map/page.json`, which is not committed: run it after `npm ci` and after every change there.
- `src/words.json` is made by `tools/words.mjs` from the texts of the SwiftUI app and `tools/words-changes.json`. `assets/data/places.json` is made by `tools/places.py`.

## Outside services
| What | Where | Note |
|---|---|---|
| Map | OpenFreeMap | No key |
| Routes | FOSSGIS's public Valhalla | For light use only. Before a launch, our own server in `EXPO_PUBLIC_ROUTES_URL`. No traffic: never call its times live |
| Shared reports | Supabase | `EXPO_PUBLIC_SUPABASE_URL`, `EXPO_PUBLIC_SUPABASE_KEY`; run `supabase/migrations`. Without them reports stay on the phone, and the texts say so |
| Sign-in, for reporting only | Clerk | `EXPO_PUBLIC_CLERK_KEY`; add Clerk to Supabase as a third-party sign-in. Email codes on, passwords off |
| Payments | RevenueCat | Not here: nothing is for sale, and it does not run in Expo Go |

The keys go in `.env`, which is not committed. All of them may be known to anyone who has the app; a secret key must never be here.

## Checks
- `npm run check`: types and rules. `bash supabase/tests/reports.sh`: who may do what in the database, in a throwaway Postgres.
- `tools/visit.cjs` walks through the web version and keeps a picture of every screen, in both languages, by day and by night.
- The workflow `mobile.yml` builds the Android install file (branch `android-build`) and walks through it on an emulator (branch `android-pictures-36`). `mobile-iphone.yml` lets the app walk by itself on a simulated iPhone (branch `iphone-pictures`). The file is signed with the key that every new React Native project has: good for trying, never for a store.

## Gotchas
- The reading direction comes from `InLanguage`, not from the phone. A React Native `Modal` would fall out of it, so sheets are views (`SheetPage`).
- Text boxes are as wide as their text (`Txt`), because `textAlign` left and right swap in some versions when the direction changes.
- The voice: an iPhone on silent mutes `expo-speech`, so `voice.ts` sets the audio mode with `expo-audio` (used for nothing else: no recording, no background). Android's voice takes a language without a country; `he-IL` falls back to the phone's own language.
- A report about a car park finds it by name within 30 m, a report about a street within 300 m (`withReports`).
- The map gets everything in one message each time. The page compares, and moves the camera only when `key` changes.
