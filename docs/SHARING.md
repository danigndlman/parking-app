# Sharing reports between phones

The code is ready (`ReportSharing`, `SharedReport`) and switched off. It has never talked to a real database, because that needs an Apple Developer account.

To switch it on:

1. In Xcode, under Signing & Capabilities, add iCloud with CloudKit and create the container `iCloud.com.danigendelman.parkandride`.
2. In `project.yml`, set `ReportContainer` to that name, and run `xcodegen`.
3. Run the app once from Xcode and send a report, which creates the record type `Report` in the development database.
4. In the CloudKit Console, add indexes: `cell` queryable, `reportedAt` queryable and sortable, `recordName` queryable. Then deploy the schema to production.
5. Privacy: in App Store Connect and `PrivacyInfo.xcprivacy`, declare precise location, used for the app's function, not linked to the driver's identity by us and not used for tracking. The texts in the app change by themselves.
6. Test with two iPhones: a report on one appears on the other within a minute.

What is stored: the place to about 10 m, the street, the level and the time. Phones ignore reports older than 10 minutes, and the reporting phone deletes its own.

Before many drivers use it: one report can be wrong or made up. Show how many drivers agree, and limit reports per driver.
