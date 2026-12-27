# RustDeskHD Android 开发与构建指南

本文档面向全新克隆的仓库环境，提供从零构建 Android `arm64-v8a` APK 的完整可重现步骤。以下版本与脚本均与本仓库上游 CI 保持一致。

## 1. 环境与工具版本

在开始前请准备以下工具链。

- Rust 工具链，并添加目标 `aarch64-linux-android`
- Android SDK（含 Platform `android-36` 与对应 `build-tools`）
- Android NDK `r28c`（例如 `28.2.13676358`）
- JDK 17 或 JDK 21（Gradle 8.11.1 不兼容更高版本 JBR，若本机装有 Android Studio 建议显式指定 `JAVA_HOME`）
- Flutter `3.24.5`（建议使用独立目录，避免影响本机其他 Flutter 项目）
- LLVM / `libclang`（供 Rust `bindgen` 与桥接代码生成使用）
- 原生依赖构建工具 `cmake`、`ninja`、`nasm`、`autoconf`、`automake`、`libtool`、`pkg-config`

安装 Rust 目标与锁定版本的辅助工具（任意目录可执行）：

```sh
rustup target add aarch64-linux-android
cargo install cargo-ndk --version 3.1.2 --locked
cargo install cargo-expand --version 1.0.95 --locked
cargo install flutter_rust_bridge_codegen --version 1.80.1 --features "uuid" --locked
```

## 2. 获取源码与设置环境变量

克隆仓库并初始化子模块（`libs/hbb_common`）：

```sh
git clone --recurse-submodules https://github.com/HessianZ/RustDeskHD.git
cd RustDeskHD
```

按本机实际安装位置导出以下变量（以下路径均为占位示例，请替换为本机路径）：

```sh
export ANDROID_HOME=/path/to/android-sdk
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export ANDROID_NDK_HOME="$ANDROID_HOME/ndk/28.2.13676358"
export ANDROID_NDK_ROOT="$ANDROID_NDK_HOME"
export VCPKG_ROOT=/path/to/vcpkg
export FLUTTER_ROOT=/path/to/flutter-3.24.5
export JAVA_HOME=/path/to/jdk-21
export LIBCLANG_PATH=/path/to/llvm/lib
```

## 3. 初始化 vcpkg 并编译 Android 原生依赖

按 CI 锁定的 commit 初始化 vcpkg（首次执行）：

```sh
git clone https://github.com/microsoft/vcpkg.git "$VCPKG_ROOT"
git -C "$VCPKG_ROOT" checkout 9e593bb18ea69cc5095e012465dcd675a822ed0d
"$VCPKG_ROOT/bootstrap-vcpkg.sh"
```

回到仓库根目录编译并安装 `arm64-v8a` 所需的静态依赖库：

```sh
# 工作目录为仓库根目录
VCPKG_BINARY_SOURCES=clear ./flutter/build_android_deps.sh arm64-v8a
```

## 4. 应用 Flutter 官方补丁并拉取 Dart 依赖

Flutter `3.24.5` 需要先应用仓库自带的上游补丁。先记录仓库绝对路径，再在 Flutter SDK 根目录打补丁：

```sh
# 工作目录为仓库根目录
REPO_ROOT="$(pwd)"
git -C "$FLUTTER_ROOT" apply "$REPO_ROOT/.github/patches/flutter_3.24.4_dropdown_menu_enableFilter.diff"
```

进入 `flutter/` 目录拉取锁定依赖：

```sh
# 工作目录为仓库根目录/flutter
cd flutter
PATH="$FLUTTER_ROOT/bin:$PATH" flutter pub get --enforce-lockfile
cd ..
```

## 5. 生成 Rust 与 Flutter 桥接代码

仓库默认忽略生成的桥接文件（`src/bridge_generated*.rs`、`flutter/lib/generated_bridge*.dart` 与 `bridge_generated.h`），新克隆后需先生成一次。

在仓库根目录执行：

```sh
# 工作目录为仓库根目录
# macOS 上额外传入 DYLD_FALLBACK_LIBRARY_PATH 以便加载 libclang
PATH="$FLUTTER_ROOT/bin:$PATH" \
  LIBCLANG_PATH="$LIBCLANG_PATH" \
  DYLD_FALLBACK_LIBRARY_PATH="$LIBCLANG_PATH:${DYLD_FALLBACK_LIBRARY_PATH:-}" \
  flutter_rust_bridge_codegen \
    --rust-input ./src/flutter_ffi.rs \
    --dart-output ./flutter/lib/generated_bridge.dart \
    --c-output ./flutter/macos/Runner/bridge_generated.h

cp ./flutter/macos/Runner/bridge_generated.h ./flutter/ios/Runner/bridge_generated.h
```

Linux 宿主机可省略 `DYLD_FALLBACK_LIBRARY_PATH`。

## 6. 交叉编译 Rust 原生库并放置 `jniLibs`

在仓库根目录执行交叉编译脚本。`<host-tag>` 在 macOS 上通常为 `darwin-x86_64`，在 Linux 上通常为 `linux-x86_64`。

```sh
# 工作目录为仓库根目录
NDK_PREBUILT="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/<host-tag>"

# macOS 需显式传入 NDK 的 llvm-ar / llvm-ranlib / llvm-strip，避免 libsodium 静态库符号表异常
LIBCLANG_PATH="$LIBCLANG_PATH" \
  AR="$NDK_PREBUILT/bin/llvm-ar" \
  RANLIB="$NDK_PREBUILT/bin/llvm-ranlib" \
  STRIP="$NDK_PREBUILT/bin/llvm-strip" \
  ./flutter/ndk_arm64.sh

mkdir -p ./flutter/android/app/src/main/jniLibs/arm64-v8a
cp ./target/aarch64-linux-android/release/liblibrustdesk.so \
   ./flutter/android/app/src/main/jniLibs/arm64-v8a/librustdesk.so
cp "$NDK_PREBUILT/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so" \
   ./flutter/android/app/src/main/jniLibs/arm64-v8a/libc++_shared.so
```

## 7. 构建 Android `arm64-v8a` APK

### 默认 RustDeskHD 共存构建

进入 `flutter/` 目录执行构建。显式传入 `GRADLE_OPTS` 可确保 Gradle 使用指定的 JDK 17/21。

```sh
# 工作目录为仓库根目录/flutter
cd flutter
PATH="$FLUTTER_ROOT/bin:$PATH" \
  JAVA_HOME="$JAVA_HOME" \
  GRADLE_OPTS="-Xmx2g -Dorg.gradle.java.home=$JAVA_HOME" \
  flutter build apk --release --target-platform android-arm64 --split-per-abi
```

产物位于 `flutter/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`，默认配置如下。

- 包名 `io.github.hessianz.rustdeskhd`（与官方包 `com.carriez.flutter_hbb` 和旧测试版 `com.carriez.flutter_hbb.padtest` 共存，旧包数据须另行迁移）
- 桌面显示名 `RustDeskHD`，无障碍服务名 `RustDeskHD Input`
- 若存在 `flutter/android/key.properties` 则使用 release 签名，未提供时非官方包名默认使用本机 debug 签名以便本地安装与同签名保留数据升级

### 构建首个 HD 测试版

复现本版时，在第 2 步克隆命令中加入 `--branch v0.1.0-beta.1`。第 6 步编译前可设置 `RUSTFLAGS="--remap-path-prefix=$HOME=/build/home --remap-path-prefix=$PWD=/build/src"` 并导出，避免在 Rust 诊断信息中保留本机路径。

在 `flutter/` 目录使用默认包名和显示名执行以下命令。此模式保留 RustDesk 核心版本 1.5.5，将 Android 版本设为 `0.1.0-beta.1`，ARM64 分包版本号为 2074。

```sh
RUSTDESK_HD_RELEASE=1 PATH="$FLUTTER_ROOT/bin:$PATH" \
  GRADLE_OPTS="-Xmx2g -Dorg.gradle.java.home=$JAVA_HOME" \
  flutter build apk --release --target-platform android-arm64 --split-per-abi
```

未签名文件位于 `build/app/outputs/apk/release/app-arm64-v8a-release-unsigned.apk`。使用 Android SDK Build Tools 的 `zipalign` 对齐后，用 `apksigner sign` 和自己的专用密钥签名，再运行 `apksigner verify --verbose --print-certs` 核验。后续覆盖安装须沿用相同签名并递增版本号。自行签名的 APK 与项目发布包签名不同，切换前请备份数据。

### 切回上游默认配置或自定义包名

在 `flutter/` 目录下可通过环境变量或 Gradle 属性覆盖默认设置：

```sh
# 还原上游默认包名与名称（com.carriez.flutter_hbb / RustDesk）
RUSTDESK_ANDROID_UPSTREAM=true \
PATH="$FLUTTER_ROOT/bin:$PATH" \
  JAVA_HOME="$JAVA_HOME" \
  GRADLE_OPTS="-Xmx2g -Dorg.gradle.java.home=$JAVA_HOME" \
  flutter build apk --release --target-platform android-arm64 --split-per-abi \
    --dart-define=RUSTDESK_ANDROID_DISPLAY_NAME=RustDesk

# 自定义共存包名与显示名
RUSTDESK_ANDROID_APP_ID=com.example.rustdeskhd \
RUSTDESK_ANDROID_APP_LABEL="RustDeskHD Dev" \
PATH="$FLUTTER_ROOT/bin:$PATH" \
  JAVA_HOME="$JAVA_HOME" \
  GRADLE_OPTS="-Xmx2g -Dorg.gradle.java.home=$JAVA_HOME" \
  flutter build apk --release --target-platform android-arm64 --split-per-abi \
    --dart-define=RUSTDESK_ANDROID_DISPLAY_NAME="RustDeskHD Dev"
```

Gradle 侧同样支持 `-PrustdeskUpstreamBuild=true`、`-PrustdeskApplicationId=...` 与 `-PrustdeskAppLabel=...`。

## 8. 运行回归测试

在 `flutter/` 目录运行与本次改造相关的 Flutter 单元测试：

```sh
# 工作目录为仓库根目录/flutter
PATH="$FLUTTER_ROOT/bin:$PATH" flutter test \
  test/android_brand_test.dart \
  test/android_screen_mode_test.dart \
  test/android_touchpad_hover_test.dart \
  test/to_release_keys_test.dart \
  test/floating_mouse_safe_area_test.dart
```
