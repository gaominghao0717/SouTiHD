# iOS 工程

原生 Objective-C，最低 iOS 14，arm64。

- `src/`：全部源码
- `res/Info.plist`：清单文件，版本号在打包时由 build.sh 写入
- `res/bank.json`：题库数据（本仓库不包含，请自备同结构的 JSON 数组）
- `build.sh`：Linux 上交叉编译成未签名 ipa

主界面 `src/RootViewController.m` 较大，单独提交，见仓库根目录的源码包。
