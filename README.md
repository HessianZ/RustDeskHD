# RustDeskHD

RustDeskHD 是基于开源远程桌面项目 [rustdesk/rustdesk](https://github.com/rustdesk/rustdesk) 派生的分支，面向 Android 平板等大屏移动设备优化远程输入与交互体验。

本项目遵循上游 [GNU Affero General Public License v3.0 (AGPL-3.0)](LICENCE)，保留上游协议、JNI 导出规范与其他平台原有实现，不增加额外服务器、统计追踪或自动更新机制。

- 仓库地址 `https://github.com/HessianZ/RustDeskHD`
- 上游原始文档 [README.upstream.md](README.upstream.md) | [上游中文文档](docs/README-ZH.md) | [许可证 LICENCE](LICENCE)
- 发布边界说明 上游 `rustdesk/rustdesk` 的 GitHub Releases、Nightly、F-Droid、Flathub 与 `rustdesk.com` 官方链接均属于上游 RustDesk 发行版，与 RustDeskHD 相互独立。RustDeskHD 目前尚未提供预编译 Release 分发包，需由开发者从源码本地构建。

## 适用范围与共存机制

当前改造聚焦 Android 大屏移动设备与外接触摸板场景，Windows、macOS、Linux、iOS 与 Web 端沿用上游原有实现。

Android 默认构建使用独立包名 `io.github.hessianz.rustdeskhd`、桌面名称 `RustDeskHD` 与无障碍服务名称 `RustDeskHD Input`。应用数据目录与 ContentProvider 权限范围与官方版 `com.carriez.flutter_hbb` 及旧测试版 `com.carriez.flutter_hbb.padtest` 相互隔离，可在同一台设备上独立安装并共存，互不覆盖。内部配置目录与本地配置文件名保持兼容，同包名且同签名升级安装可保留既有连接记录与服务器设置。

## 核心功能

### 大屏与小屏双模式

- 大屏模式（Large screen）将远端画面完整等比适配至屏幕，切入时自动复位多余缩放与偏移。单指可直接点击、按住拖动或长按触发右键，双指同向滑动默认发送远端滚轮以滚动触点下方内容，不触发本地视口平移。
- 小屏模式（Small screen）保留上游原有的双指平移与捏合缩放视口交互。
- 首次进入且尚未手动选择时，应用按设备逻辑最短边是否大于等于 `600dp` 自动默认选用大屏或小屏模式。用户手动切换后会即时生效并持久化，重连时不被自动判定覆盖。

### 物理触摸板与三指避让

- 支持 Android 磁吸或外接物理触摸板的单指悬停移动、点击与拖动。
- 物理触摸板双指滑动默认直接发送远端鼠标滚轮，不同时平移本地画面，也不重复发送事件。
- 大屏触屏双指和物理触摸板共用短窗口速度估算与亚像素余量，抬手后按实际经过时间计算位移。衰减曲线参考 Flutter 3.24.5 的 macOS 滚动物理模型，未用 Mac 硬件轨迹标定。
- 大屏模式与小屏模式均不抢占或依赖三指手势，为平板系统（如 ZUI）保留内置三指功能。

## 手势与输入对照

| 输入方式 | 大屏模式（平板默认） | 小屏模式（手机默认） | 物理触摸板 / 外接鼠标 |
| --- | --- | --- | --- |
| 指针移动 | 单指直接定位 | 依触控或鼠标模式而定 | 单指悬停直接移动远端指针 |
| 左键点击与拖动 | 单指轻点、按住拖动 | 轻点、拖动 | 轻拍或按压点击、按住拖动 |
| 右键 | 单指长按 | 保持原有右键手势 | 右键点击或双指轻拍（依系统上报） |
| 双指滑动 | 发送远端滚轮，滚动触点下方内容并带惯性 | 本地视口平移与捏合缩放 | 发送远端滚轮并带平滑惯性 |
| 三指手势 | 交由系统处理，应用不拦截 | 交由系统处理，应用不拦截 | 交由系统处理 |

## 模式切换与首次自托管配置

### 切换大屏与小屏模式

在远程会话中可通过两处菜单随时切换并持久化保存。

1. 点击远程工具栏的屏幕图标进入显示设置，在 **屏幕模式（Screen mode）** 中选择 **大屏模式（Large screen）** 或 **小屏模式（Small screen）**。
2. 点击远程工具栏的触控/鼠标图标打开手势面板，在面板顶部切换 **大屏模式 / 小屏模式**。

### 首次自托管配置

共存版与官方版使用独立存储空间，首次安装后需自行配置自托管服务器。

1. 打开应用，进入底部 **设置（Settings） → ID/中继服务器（ID/Relay Server）**（不同版本菜单分组如有差异，可按对应设置项进入）。
2. 如设备已安装官方版并配置过自托管服务器，可在两版各自的「ID/中继服务器」对话框右上角分别使用复制（导出）与粘贴（导入）按钮快速迁移服务器配置，核对无误后点击确定保存。
3. 两版不共享本地保存的远端密码，首次连接时需按提示重新输入。

## 当前验证状态与限制

### 已完成实机确认

在 Android 17（API 37）大屏平板配合磁吸键盘触摸板、连接运行 RustDesk 1.5.5 的 Mac 被控端环境下，机主在先前（`com.carriez.flutter_hbb.padtest`）测试版中已实机确认以下行为。

- 与官方版 `com.carriez.flutter_hbb` 共存安装并保留各自数据
- 物理触摸板单指指针移动正常
- 大屏模式下由物理触摸板切回触屏后，首次双指滑动可正常滚动
- 在 Mac 本机端观察，r4 版本下物理触摸板与触屏两种双指滚动均表现流畅

### 仅完成构建与自动化核验（尚未装机）

- 统一品牌后的 `RustDeskHD` Android `arm64-v8a` APK 已完成构建、签名兼容性校验、Manifest 与资源核对及 20 项 Flutter 回归测试，尚未安装到实机。
- 小屏模式切换、旋转或重连后的坐标映射恢复、三指手势交还系统等目前通过自动化回归测试或代码逻辑核验，尚未单独完成实机覆盖。

### 尚未覆盖与已知限制

- 其他 Android 平板型号、手机以及 Windows、Linux 被控端的跨系统输入与滚动一致性尚未开展实机验证。
- 当前未发布官方预编译 Release 安装包，需本地构建使用。

## 开发者构建概览

新克隆仓库后的完整构建包含 vcpkg 原生依赖、Flutter `3.24.5` 官方补丁、`flutter pub get`、`flutter_rust_bridge_codegen` 桥接生成、Rust Android `arm64` 原生库编译与 APK 打包，详细环境版本、逐目录命令及 macOS/Linux 注意事项见 [Android 开发与构建指南](docs/ANDROID-BUILD-ZH.md)。

按顺序执行的核心步骤如下（均在对应工作目录运行，环境变量设置见构建指南）：

```sh
# 1. 克隆仓库并初始化子模块
git clone --recurse-submodules https://github.com/HessianZ/RustDeskHD.git
cd RustDeskHD

# 2. 编译 Android arm64 vcpkg 原生依赖（仓库根目录，需先按构建指南初始化 vcpkg）
VCPKG_BINARY_SOURCES=clear ./flutter/build_android_deps.sh arm64-v8a

# 3. 为 Flutter 3.24.5 应用补丁并拉取依赖（补丁在 Flutter SDK 目录应用，pub get 在 flutter/ 目录）
git -C "$FLUTTER_ROOT" apply "$(pwd)/.github/patches/flutter_3.24.4_dropdown_menu_enableFilter.diff"
(cd flutter && PATH="$FLUTTER_ROOT/bin:$PATH" flutter pub get --enforce-lockfile)

# 4. 生成 flutter_rust_bridge 桥接代码（仓库根目录）
PATH="$FLUTTER_ROOT/bin:$PATH" LIBCLANG_PATH="$LIBCLANG_PATH" \
  flutter_rust_bridge_codegen \
    --rust-input ./src/flutter_ffi.rs \
    --dart-output ./flutter/lib/generated_bridge.dart \
    --c-output ./flutter/macos/Runner/bridge_generated.h
cp ./flutter/macos/Runner/bridge_generated.h ./flutter/ios/Runner/bridge_generated.h

# 5. 编译 Rust arm64 原生库并复制到 jniLibs（仓库根目录，macOS 需传入 NDK AR/RANLIB/STRIP，见构建指南）
./flutter/ndk_arm64.sh
mkdir -p ./flutter/android/app/src/main/jniLibs/arm64-v8a
cp ./target/aarch64-linux-android/release/liblibrustdesk.so \
   ./flutter/android/app/src/main/jniLibs/arm64-v8a/librustdesk.so
cp "$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/<host-tag>/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so" \
   ./flutter/android/app/src/main/jniLibs/arm64-v8a/libc++_shared.so

# 6. 构建默认 RustDeskHD 共存 APK（flutter/ 目录，指定兼容 Gradle 8.11 的 JDK 17/21）
cd flutter
PATH="$FLUTTER_ROOT/bin:$PATH" \
  JAVA_HOME="$JAVA_HOME" \
  GRADLE_OPTS="-Xmx2g -Dorg.gradle.java.home=$JAVA_HOME" \
  flutter build apk --release --target-platform android-arm64 --split-per-abi
```

如需构建上游默认包名（`com.carriez.flutter_hbb` / `RustDesk`）或自定义包名，可在构建时传入 `RUSTDESK_ANDROID_UPSTREAM=true`（配合 `--dart-define=RUSTDESK_ANDROID_DISPLAY_NAME=RustDesk`）或 `RUSTDESK_ANDROID_APP_ID`、`RUSTDESK_ANDROID_APP_LABEL`，详见 [docs/ANDROID-BUILD-ZH.md](docs/ANDROID-BUILD-ZH.md)。

## 开源许可与上游出处

RustDeskHD 基于 [RustDesk](https://github.com/rustdesk/rustdesk) 源码构建，完整保留上游版权声明与 [AGPL-3.0](LICENCE) 许可条款。如需查阅上游多语言文档、桌面端编译说明或整体目录结构，请访问 [README.upstream.md](README.upstream.md) 与 [docs/README-ZH.md](docs/README-ZH.md)。
