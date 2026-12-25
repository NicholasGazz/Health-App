# Installing Cairn

You need your iPhone, SideStore already working, and this repository's Actions page. No Mac is needed.

## Before you start

- **A free Apple ID allows three sideloaded apps at once.** SideStore counts as one. With Next Set that leaves room for one more, so remove Health Test before you install Cairn.
- **Apps stop opening after 7 days** unless SideStore refreshes them. Your data stays as long as you do not delete the app.
- **Deleting the app deletes your tabs, notes and corrections.** Make a backup first, in Settings, Backup and restore. Apple Health itself is never affected.

## 1. Test Health access first

This decides whether Cairn can read Apple Health directly.

1. In Safari on the iPhone, sign in to GitHub and open this repository's **Actions** tab.
2. Open the newest **Phase 0 Health access test** run. Under **Artifacts**, touch **HealthAccessTest.ipa** and save it to Files.
3. In SideStore, open **My Apps**, touch **+** and choose the file.
4. Open **Health Test** and touch **Request Health access**. Allow Steps if Apple's sheet appears.
5. Touch **Copy report** and paste it into the chat. It leaves out your step count.

I expect standard SideStore to drop Health access, because its signing code has no entry for it. See [phase0](../phase0/README.md). If it does, Cairn still works from an export file.

## 2. Install Cairn

1. Delete Health Test, so there is a free place.
2. Open the newest **App** run in the **Actions** tab and save **Cairn.ipa** to Files.
3. In SideStore, open **My Apps**, touch **+** and choose the file.
4. SideStore may ask whether to keep or remove the app's extension. That is the widget. Keep it if you want it. It uses a second App ID, and a free Apple ID can make ten in any 7 days. Everything else works without it.
5. Open Cairn and follow the welcome.

To update later, install the new file over the old one. Do not delete the app first.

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
