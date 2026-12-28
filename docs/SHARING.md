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

Before it is switched on:

- iCloud marks every record with a number that stands for the person who made it, and everyone who can read the database can read that number. Without a name, but the reports of one person can be put together into a list of where they were. So either put a small server of our own in between, or say this in the privacy texts, which now promise more.
- The reporting phone deletes its report after 10 minutes only while the app is running. Something else has to delete the others, because the privacy text says that they are deleted.
- One report can be wrong or made up, and so can the name of the street in it. Show how many drivers agree, and limit reports per driver.
