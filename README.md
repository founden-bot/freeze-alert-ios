# Freeze Alert

[Get Freeze Alert on the App Store](https://apps.apple.com/us/app/freeze-alert-frozen-pipe-help/id6850825428) free in the US. Also available for [Android](https://play.google.com/store/apps/details?id=now.waterdamagerepair.freeze).

A free iPhone app by [WaterDamageRepair.Now](https://waterdamagerepair.now): which of the next seven nights can freeze your home's pipes, a reminder that afternoon, and what to do in the first hour if one bursts.

- **Freeze**: the National Weather Service forecast for a ZIP code, read straight from [api.weather.gov](https://www.weather.gov/documentation/services-web-api), with every night at 20°F or colder marked (15 to 32°F can be chosen) and the freeze and flood warnings in effect there. Local notifications at 5 PM before a freezing night.
- **Pipe burst**: the steps for a burst or a frozen pipe, with no connection needed.
- **My home**: a photo and note of the water shutoff and the breaker panel, and who to call. Kept on the phone only.
- **Costs**: usual repair costs with their publisher, and how many days each state's law gives a home insurer to answer, decide and pay a claim.

English and Spanish. No account, no ads, no tracking, no server of its own.

## Build

`brew install xcodegen`, then `swift scripts/make-icon.swift Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png && xcodegen generate`. GitHub Actions builds the unsigned app and its App Store pictures (`build.yml`) and walks through it with a robot (`check.yml`).

`Resources/zips.txt` holds US Census ZIP code areas with HUD residential address centers where they fall inside the matching ZIP and county boundaries (September 2026), otherwise Census internal points; `Resources/guide.json` is written from the site's data by `scripts/build-data.mts`. Freeze Alert is not affiliated with the National Weather Service.
