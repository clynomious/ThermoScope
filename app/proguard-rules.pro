# Shizuku starts this class in an app_process instance; it must retain its name and AIDL binder API.
-keep class dev.clynomious.thermoscope.adb.ShellUserService { *; }
-keep class dev.clynomious.thermoscope.adb.IShellService { *; }
