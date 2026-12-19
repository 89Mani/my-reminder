# My Reminder

Reminder app with daily schedules, alarms, a pop-up reminder, a calendar, a live clock, ringtones and a notepad.
Developed by Maniraj Idikuda.

## Features

- **Today**: live clock, today's schedule in time order, progress ("3 of 5 done"), missed work, tomorrow preview
- **Calendar**: month view with dots on busy days; tap any date to see that day's own schedule and add work to it
- **Work items**: title, notes, date, time, repeat (once / daily / weekly), alarm on or off, ringtone
- **Alarm**: rings at the exact time even when the app is closed or the phone is locked or restarted
- **Pop-up reminder**: full screen over the lock screen with Stop, Snooze and Mark done; heads-up pop-up with Stop and Snooze when the phone is in use
- **Ringtones**: 6 built-in tones with preview (Chime, Classic Beep, Digital, Temple Bell, Rising, Gentle Marimba)
- **Notepad**: notes with search, autosave
- **Settings**: light, dark or auto theme; 24-hour clock; default ringtone; snooze length; permission checks; test alarm

## Getting the APK (automatic build on GitHub)

1. Create a free account at github.com and make a new **public** repository (for example `my-reminder`).
2. In the repository open **Settings → Secrets and variables → Actions → New repository secret**.
   Name: `ANDROID_KEYSTORE_BASE64`. Secret: paste the whole text from the file "MyReminder signing key - keep private.txt". Never upload that file.
3. Upload everything in this folder to the repository, including the `.github` folder.
4. GitHub builds the app automatically (about 6–8 minutes). Watch it under the **Actions** tab.
5. When it finishes, open the **Releases** section of the repository on your phone and tap **MyReminder.apk**.
6. Open the downloaded file and allow "Install unknown apps" when Android asks.

Every new upload builds a new version that installs over the old one and keeps your data.
Anyone can download the APK from the Releases page of a public repository.

## After installing

Open **Settings → Make sure alarms ring** in the app and allow everything shown there.
Then tap **Ring a test alarm** and lock the phone to check the sound and pop-up.
On Xiaomi, Redmi, Realme, Oppo and Vivo phones also turn on **Autostart** for My Reminder.

## Project layout

- `lib/` app screens (Flutter)
- `native/kotlin/` Android alarm engine
- `native/res/` ringtones and app icon
- `tool/setup_android.py` adds the alarm engine to the Android project during the build
- `.github/workflows/build-apk.yml` the automatic APK build

## iPhone

The iPhone version needs a Mac with Xcode and an Apple Developer account, plus an iOS alarm engine. The screens are already shared.
