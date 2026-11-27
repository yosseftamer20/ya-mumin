import pathlib, re, sys

def main():
    if len(sys.argv) < 2: return
    app_dir = pathlib.Path(sys.argv[1]) / "android" / "app"
    
    # 1. AndroidManifest.xml
    mf = app_dir / "src/main/AndroidManifest.xml"
    if mf.exists():
        s = mf.read_text(encoding="utf8")
        perms = '\n    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>' \
                '\n    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>' \
                '\n    <uses-permission android:name="android.permission.USE_EXACT_ALARM"/>' \
                '\n    <uses-permission android:name="android.permission.USE_FULL_SCREEN_INTENT"/>' \
                '\n    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>' \
                '\n    <uses-permission android:name="android.permission.WAKE_LOCK"/>' \
                '\n    <uses-permission android:name="android.permission.RECORD_AUDIO"/>' \
                '\n    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>' \
                '\n    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>\n'
        s = s.replace("<application", perms + "    <application")
        s = s.replace('android:name=".MainActivity"', 'android:name=".MainActivity"\n            android:showWhenLocked="true"\n            android:turnScreenOn="true"')
        recv = '\n        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>' \
               '\n        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">' \
               '\n            <intent-filter><action android:name="android.intent.action.BOOT_COMPLETED"/><action android:name="android.intent.action.MY_PACKAGE_REPLACED"/></intent-filter>' \
               '\n        </receiver>\n'
        s = s.replace("</application>", recv + "    </application>")
        mf.write_text(s, encoding="utf8")

    # 2. build.gradle.kts (Kotlin DSL)
    gk = app_dir / "build.gradle.kts"
    if gk.exists():
        t = gk.read_text(encoding="utf8")
        t = t.replace("isCoreLibraryDesugaringEnabled = false", "isCoreLibraryDesugaringEnabled = true")
        if "isCoreLibraryDesugaringEnabled" not in t:
            t = t.replace("compileOptions {", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true")
        t = re.sub(r"minSdk = .*", "minSdk = 24", t)
        if 'coreLibraryDesugaring' not in t:
            t = t.replace("dependencies {", 'dependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")')
        gk.write_text(t, encoding="utf8")

    # 3. build.gradle (Groovy DSL)
    gg = app_dir / "build.gradle"
    if gg.exists():
        t = gg.read_text(encoding="utf8")
        t = t.replace("coreLibraryDesugaringEnabled false", "coreLibraryDesugaringEnabled true")
        if "coreLibraryDesugaringEnabled" not in t:
            t = t.replace("compileOptions {", "compileOptions {\n        coreLibraryDesugaringEnabled true")
        t = re.sub(r"minSdkVersion .*", "minSdkVersion 24", t)
        if 'coreLibraryDesugaring' not in t:
            t = t.replace("dependencies {", "dependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'")
        gg.write_text(t, encoding="utf8")

if __name__ == "__main__": main()
