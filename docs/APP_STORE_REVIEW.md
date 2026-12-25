# App Store review check, 24 December 2026

> Out of date: on 25 December the app changed from car parks to street parking with drivers' reports. Run the check again before submitting, and rewrite the notes for the reviewer.

Done with the `apple-appstore-reviewer` skill, from the source code. The app itself has not been built or run, so every item about behaviour is unverified.

## Summary

Park & Ride finds the nearest car park, navigates to it and moves on to the next one when it is full. It needs no account, purchase or permission to open; location makes it useful.

| Priority | Area | Finding | Evidence | What to do | Status |
|---|---|---|---|---|---|
| P0 | Technical | Never compiled with Xcode or opened on an iPhone | No Mac was available | Build, run the UI tests, then drive a real route | Open |
| P0 | Metadata | No screenshots | Need a running app | Take them at an accepted iPhone size from the real app | Open |
| P1 | Privacy | The store needs a privacy policy at a public web address | `AppStore/privacy-policy.html` is ready but not online | Publish it, and add a support address | Open |
| P1 | Technical | Turn timing depends on how Apple Maps splits a route | `RouteTracker.placement` | Test on real drives with several turns | Open |
| P1 | Claims | Drivers may expect live free spaces | `spot.disclaimer`, both listings | Said plainly in the app and the listing | Done |
| P2 | Metadata | "Free" must not appear in listing or screenshots, even about spaces | English disclaimer said "free spaces" | Changed to "available spaces" | Done |
| P2 | UX | Guidance pauses when the screen is locked | No background mode in `project.yml` | Screen stays on while driving; said in the listing | Done |
| P2 | Name | "Park & Ride" is a common phrase and may be taken or refused as a name; "חונים ונוסעים" is safer | Not checked in App Store Connect | Reserve the name early | Open |
| P3 | Technical | Apple limits route requests | `AppModel.loadDriveTimes` | Six drive times per search | Done |

## Checked in the code

- Location is asked for after a screen that explains why, and its button says Continue. The purpose text exists in both languages.
- With location refused, the driver can still search by destination and open Settings.
- Notifications are asked for only when a reminder is chosen.
- No tracking, analytics, ads or third-party code. `PrivacyInfo.xcprivacy` declares the use of UserDefaults. App privacy answer: data not collected.
- No internet, no results and no route each have their own message and a next step.

## Notes for the reviewer (paste into App Store Connect)

> Park & Ride finds car parks near the user and navigates to them with MapKit. No account or purchase is needed.
> 1. Tap Continue and allow location. The card shows the nearest car park.
> 2. Tap Navigate to start driving directions. "Full? Next car park" switches to the next nearest one.
> 3. The car button saves a parking spot and can set a reminder.
> If there are no car parks near you, use the search bar and choose "Dizengoff Center, Tel Aviv".
> The app shows no live availability or prices, and says so in the list and details.
