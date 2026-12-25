# חונים ונוסעים / Park & Ride: screens

**Pitch:** see where there is room to park, on the street or in a car park, get there, and go to the next place if it is taken.

**Still missing for the store:** sharing reports between phones. The code is ready and off until there is an Apple Developer account (docs/SHARING.md).

**Not in version 1:** sensors, prices, payment, iPad, CarPlay, guidance with the screen locked.

| Screen | What the driver sees | Where it leads | Special cases |
|---|---|---|---|
| Welcome | Three things the app does, why it needs location | Location question, then Home | Works without location too |
| Opening | The logo builds itself, with the car on its road | Lobby | A tap skips it |
| Lobby | 3D map with the driver's car; search, home, work and saved places on top; a choice of all, streets or car parks, and a card for each place that can be swiped, with its level, facts and the way to it on the map; report button | All sheets, Driving | Locating, searching, nothing found, no internet, location off |
| Garage (from Settings) | Choice of car colour, shown on the map and while driving | Settings | |
| Search | Suggestions while typing | Home, around the destination | No results, no internet |
| Report | How full this street is: room, few spaces or full; and "I am leaving a space" | Lobby with a confirmation | No location yet |
| List | Places with room, then places without data, then full ones; hold to mark taken | Home with that place | |
| Details | What is known, residents' zone, distance, drive time, open in Waze and others | Driving | Rows without data are hidden |
| Driving | Next turn, time left, kerb progress bar, "Taken? Next space", report a space | Next place, Arrived | New route when leaving the road, no route found |
| Arrived | Save the spot, or go to the next space | Home | |
| My car | "I am leaving this space", map, walk back, note, reminder | Apple Maps for walking | Nothing saved, notifications off |
| Settings | Language, voice, traffic, privacy policy | | |
