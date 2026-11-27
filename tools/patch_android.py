import pathlib
import re
import sys

def main():
    if len(sys.argv) < 2:
        print("Usage: python patch_android.py <path_to_app_dir>")
        return

    app_dir = pathlib.Path(sys.argv[1]) / "android" / "app"
    if not app_dir.exists():
        print(f"Directory not found: {app_dir}")
        return

    manifest_file = app_dir / "src" / "main" / "AndroidManifest.xml"
    if not manifest_file.exists():
        print("AndroidManifest.xml not found")
        return

    try:
        content = manifest_file.read_text(encoding="utf-8")

        permissions = """
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>
    <uses-permission android:name="android.permission.USE_EXACT_ALARM"/>
    <uses-permission android:name="android.permission.USE_FULL_SCREEN_INTENT"/>
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
    <uses-permission android:name="android.permission.WAKE_LOCK"/>
    <uses-permission android:name="android.permission.VIBRATE"/>
    <uses-permission android:name="android.permission.RECORD_AUDIO"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
"""

        content = content.replace("<application", f"<application{permissions}")
        content = content.replace("android:name=\".MainActivity\"",
                               'android:name=".MainActivity"\n            android:showWhenLocked="true"\n            android:turnScreenOn="true"')
        content = content.replace('</application>', '    <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>\n' +
                                      '    <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">\n' +
                                      '        <intent-filter>\n' +
                                      '            <action android:name="android.intent.action.BOOT_COMPLETED"/>\n' +
                                      '            <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>\n' +
                                      '        </intent-filter>\n' +
                                      '    </receiver>\n' +
                                      '    </application>')

        manifest_file.write_text(content, encoding="utf-8")
        print("✅ AndroidManifest.xml updated successfully")

        gradle_kts = app_dir / "build.gradle.kts"
        if gradle_kts.exists():
            try:
                content = gradle_kts.read_text(encoding="utf-8")
                content = content.replace("compileOptions {",
                                       "compileOptions {\n        coreLibraryDesugaringEnabled = true\n        isCoreLibraryDesugaringEnabled = true\n")
                content = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 24", content)
                content += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n"
                gradle_kts.write_text(content, encoding="utf-8")
                print("✅ build.gradle.kts updated successfully")
            except Exception as e:
                print(f"⚠️ Could not modify build.gradle.kts: {e}")

        gradle = app_dir / "build.gradle"
        if gradle.exists():
            try:
                content = gradle.read_text(encoding="utf-8")
                content = content.replace("compileOptions {",
                                       "compileOptions {\n        coreLibraryDesugaringEnabled true\n")
                content = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 24", content)
                content += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n"
                gradle.write_text(content, encoding="utf-8")
                print("✅ build.gradle updated successfully")
            except Exception as e:
                print(f"⚠️ Could not modify build.gradle: {e}")

        print("✅ Android patch completed successfully")
    except Exception as e:
        print(f"❌ Error: {e}")

if __name__ == "__main__":
    main()