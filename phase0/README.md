# Phase 0: Health access test

Question: can an app installed with your chosen signer and certificate read Apple Health?

Status, 25 December 2026: **[test build succeeded](https://github.com/NicholasGazz/Health-App/actions/runs/51767522644).** Builds run only while the repository is public. No device result yet.

## What the research found

| Finding | Evidence | Confidence |
| --- | --- | --- |
| Apple offers HealthKit to free accounts | Apple's [iOS capability table](https://developer.apple.com/help/account/reference/supported-capabilities-ios/) ticks HealthKit in the free "Apple Developer" column. Push and Siri are not ticked. | High that it is offered. Not tested on a device. |
| Standard SideStore does not request HealthKit | Source of its signer, [SideSign](https://github.com/SideStore/SideSign) `752d1ef` (13 October 2026). `Feature.swift` maps entitlements to Apple capabilities and has no HealthKit entry, so it is never requested. | High |
| SideStore then removes it from the signature | `CodeSignerAPI.swift` signs only with entitlements that are in Apple's profile. | High |
| SideStore should keep HealthKit if the App ID already has it | It reuses an existing App ID and sends Apple only the capabilities it knows about. Another project reports this for the increased-memory capability. | Medium. Needs a device test. |

No public report was found of HealthKit confirmed on a device with your chosen signer and certificate.

## Expected result

Standard SideStore may report the entitlement as missing. FlareStore depends on the selected profile and signing settings. The test confirms that on the real phone before any workaround is considered.

## Installing

1. On the iPhone, open the latest **Phase 0 Health access test** run under the repository's Actions tab in Safari, signed in to GitHub.
2. Under Artifacts, tap **HealthAccessTest.ipa** and download it to Files.
3. For FlareStore, follow the [signing instructions](../docs/INSTALL.md#signing-with-flarestore). In SideStore, open **My Apps**, tap **+** and choose the file. A free Apple ID allows three sideloaded apps at once, and SideStore is one of them.
4. Open **Health Test**, tap **Request Health access** and allow Steps if the sheet appears.
5. Tap **Copy report** and paste it into the chat. It leaves out the step count.

## What the app checks

- **Entitlement in signature:** read from the installed app's own code signature.
- **Entitlement from Apple:** read from the provisioning profile Apple issued.
- **Permission sheet:** whether iOS showed it, or the exact error.
- **Latest step sample:** the most recent reading, or "No data available, or access is off".
