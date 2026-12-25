# Installing Cairn

You need an iPhone running iOS 18 or later, a working signer such as FlareStore or SideStore, and this repository's Actions page. No Mac is needed.

## Signing with FlareStore

Import each IPA from Files into FlareStore, sign it with your chosen certificate and install the signed app. Use the same signing settings for Health Test and Cairn. If offered a choice, keep the HealthKit entitlement. The certificate's provisioning profile must also allow HealthKit. Check the actual result on your phone before relying on direct access.

Only give Health access to a build and signer you trust. Never upload a Health export to a signing service. Check your certificate's expiry in FlareStore. The free Apple ID limits below apply to SideStore.

## Before you start

- **With SideStore, a free Apple ID allows three sideloaded apps at once.** SideStore counts as one. Remove Health Test first if you need the space.
- **Free SideStore installs stop opening after 7 days** unless SideStore refreshes them. Your data stays as long as you do not delete the app.
- **Deleting the app deletes your tabs, notes and corrections.** Make a backup first, in Settings, Backup and restore. Apple Health itself is never affected.

## 1. Test Health access first

This decides whether Cairn can read Apple Health directly.

1. In Safari on the iPhone, sign in to GitHub and open this repository's **Actions** tab.
2. Open the newest **Phase 0 Health access test** run. Under **Artifacts**, touch **HealthAccessTest.ipa** and save it to Files.
3. In FlareStore, sign and install the IPA as above. In SideStore, open **My Apps**, touch **+** and choose the file.
4. Open **Health Test** and touch **Request Health access**. Allow Steps if Apple's sheet appears.
5. Touch **Copy report** and paste it into the chat. It leaves out your step count.

A successful step read confirms access for Health Test. Cairn will need its own permission. An empty result can also mean there are no steps or access is off. If the entitlement is missing, use the export instructions below. See [the test details](../phase0/README.md).

## 2. Install Cairn

1. Remove Health Test if needed after saving its report.
2. Open the latest successful **App** run for the intended branch and commit in the **Actions** tab and save **Cairn.ipa** to Files.
3. In FlareStore, sign and install the IPA as above. In SideStore, open **My Apps**, touch **+** and choose the file.
4. If the signer asks whether to keep the extension, that is the widget. It needs a shared App Group to receive data from Cairn. Keep it if supported. With SideStore it uses a second App ID, and a free Apple ID can make ten in any 7 days. Everything else works without it.
5. Open Cairn and follow the welcome.

To update later, keep the same app identifier and signing team, make a backup and install the new file over the old one. Do not delete the app first.

## 3. If Apple Health access does not work

1. In the Health app, touch your picture, then **Export All Health Data**. Save it to Files.
2. In Files, touch **export.zip** once to unpack it.
3. In Cairn, choose **Use an export file instead** in the welcome, or Settings, Where data comes from, Import an export.
4. Choose **export.xml** from the unpacked folder.
5. Delete the export from Files afterwards. It holds your whole health history and is not protected by a password.

The file is a copy. Import a new one whenever you want newer readings.

## What may not work with free signing

| Feature | What to expect |
|---|---|
| Apple Health access | Unproven. Step 1 tests it |
| Widget | Built, not tested on a phone. It updates when the app runs |
| Reminders and weekly report | Should work, because they are made on the phone |
| Background checks for alerts | May not run. Alerts are always checked when you open the app |

Cairn can miss a reading or see it late. Never rely on it for urgent warnings. In an emergency call 000.
