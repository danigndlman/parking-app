# Forecast by the hour

`ParkingForecast` learns how full a street usually is at an hour of the week. It has tests and is not connected to any screen, because there are no reports to learn from yet.

It speaks only with at least 20 reports from at least 5 different days, all from the same hour and kind of day (Sunday to Thursday, Friday, Saturday), when at least 60% of those days agree. Reports older than half a year do not count.

To switch it on after reports are shared (docs/SHARING.md):

1. Phones delete their own reports after 10 minutes, so nothing is left to learn from. A small server, or a second record type without a precise place, has to keep the street, city, level and hour. This changes the privacy text, so ask the owner first.
2. Load the result as a `ParkingForecast`, and show `expectation(on:at:)` in words such as "usually full at this hour", never as the live level or in its colour.
