"""Adds the My Reminder alarm engine to the Android project made by `flutter create`.

Run from the project folder after `flutter create`:
    python3 tool/setup_android.py
"""
import glob
import os
import re
import shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ANDROID = os.path.join(ROOT, "android")

PERMISSIONS = """
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
    <uses-permission android:name="android.permission.USE_EXACT_ALARM" />
    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM" android:maxSdkVersion="32" />
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />
    <uses-permission android:name="android.permission.VIBRATE" />
    <uses-permission android:name="android.permission.WAKE_LOCK" />
    <uses-permission android:name="android.permission.USE_FULL_SCREEN_INTENT" />
    <uses-permission android:name="android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS" />
"""

RECEIVERS = """
        <receiver
            android:name="com.swvas.my_reminder.AlarmReceiver"
            android:exported="false" />
        <receiver
            android:name="com.swvas.my_reminder.BootReceiver"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED" />
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
            </intent-filter>
        </receiver>
"""


def main():
    found = glob.glob(os.path.join(ANDROID, "app", "src", "main", "kotlin", "**", "MainActivity.kt"), recursive=True)
    if not found:
        raise SystemExit("MainActivity.kt not found. Run `flutter create` first.")
    kt_dir = os.path.dirname(found[0])
    for f in glob.glob(os.path.join(ROOT, "native", "kotlin", "*.kt")):
        shutil.copy(f, kt_dir)
        print("kotlin:", os.path.basename(f), "->", kt_dir)

    res_dst = os.path.join(ANDROID, "app", "src", "main", "res")
    shutil.copytree(os.path.join(ROOT, "native", "res"), res_dst, dirs_exist_ok=True)
    print("resources copied ->", res_dst)

    manifest_path = os.path.join(ANDROID, "app", "src", "main", "AndroidManifest.xml")
    with open(manifest_path, encoding="utf-8") as fh:
        m = fh.read()
    m = re.sub(r'android:label="[^"]*"', 'android:label="My Reminder"', m, count=1)
    if "POST_NOTIFICATIONS" not in m:
        m = m.replace("<application", PERMISSIONS.strip("\n") + "\n\n    <application", 1)
    if "AlarmReceiver" not in m:
        m = m.replace("</application>", RECEIVERS.strip("\n") + "\n    </application>", 1)
    with open(manifest_path, "w", encoding="utf-8") as fh:
        fh.write(m)

    for needle in ("POST_NOTIFICATIONS", "USE_EXACT_ALARM", "AlarmReceiver", "BootReceiver", 'android:label="My Reminder"'):
        if needle not in m:
            raise SystemExit("Manifest patch failed: " + needle)
    print("manifest patched")


if __name__ == "__main__":
    main()
