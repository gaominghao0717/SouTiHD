# Android 工程

原生 Java，最低 Android 10（API 29），targetSdk 34，不引用任何第三方库。

- `app/src/main/java/com/mysouti/hd/`：源码
- `app/src/main/AndroidManifest.xml`：清单，版本号 2.7 / 27
- `app/src/main/res/`：图标与主题
- `app/src/main/assets/bank.json`：题库（本仓库不包含，请自备）
- `build.sh`：aapt2 + javac + d8 + apksigner 一键出签名 apk

主界面 `MainActivity.java` 较大，单独提交，见仓库根目录的源码包。
