# RustDeskHD

RustDeskHD 是基于开源远程桌面项目 [rustdesk/rustdesk](https://github.com/rustdesk/rustdesk) 派生的分支，面向 Android 平板等大屏移动设备优化远程桌面输入与交互体验。

本项目遵循上游 [GNU Affero General Public License v3.0 (AGPL-3.0)](LICENCE)，保留上游协议、JNI 导出规范与非 Android 平台原有实现，不包含额外后端服务、遥测追踪或自动更新机制。

- 仓库地址：`https://github.com/HessianZ/RustDeskHD`
- 上游原始文档：[README.upstream.md](README.upstream.md) | [上游中文文档](docs/README-ZH.md) | [许可证 LICENCE](LICENCE)
- 发布边界说明：上游 `rustdesk/rustdesk` 的 GitHub Releases、Nightly、F-Droid、Flathub 及 `rustdesk.com` 官方下载渠道均为上游 RustDesk 发行版，与 RustDeskHD 相互独立。当前 RustDeskHD 尚未提供预编译 Release 分发包，需由开发者从源码本地构建。

## 适用范围与共存机制

- **优化范围**：当前改造聚焦 Android 移动端（特别是大屏平板与外接磁吸/蓝牙触摸板场景）。Windows、macOS、Linux、iOS 与 Web 端保持上游原有逻辑。
- **与官方版共存**：Android 默认构建使用独立包名 `com.carriez.flutter_hbb.padtest`、桌面显示名 `RustDeskHD` 与无障碍服务名 `RustDeskHD Input`。其应用数据、ContentProvider 权限范围与官方版 `com.carriez.flutter_hbb` 完全隔离，支持在同一台设备上独立安装并共存，互不覆盖。
- **同包名升级兼容**：保留内部配置目录与本地配置文件命名，同签名升级安装可保留已保存的连接记录与自托管服务器配置。

## 核心特性

1. **大屏 / 小屏双模式**
   - **大屏模式（Large screen）**：将远端桌面完整等比适配至屏幕，切入时复位多余缩放与偏移；单指直接点击、按住拖动、长按右键；双指同向滑动直接发送远端滚轮，滚动触点对应的远端窗口，不触发本地视口平移。
   - **小屏模式（Small screen）**：保留上游原有的双指平移与捏合缩放视口习惯。
   - **自动默认与持久化**：首次进入且未手动设置时，按设备逻辑最短边 `>= 600dp` 默认启用大屏模式，手机保持小屏模式；用户手动切换后立即生效并在重连后持久化保存，不被自动检测覆盖。
2. **物理触摸板与指针输入优化**
   - 支持 Android 外接或磁吸物理触摸板的单指悬停移动（hover）、点击与拖动。
   - 物理触摸板双指滑动默认直接发送远端鼠标滚轮，避免误触发本地画布平移或重复发送事件。
   - 滚动处理引入亚像素余数累积与约 60Hz 平滑惯性衰减，缓解低速细微滚动丢失与惯性尾段掉帧感。
3. **系统三指手势避让**
   - 大屏模式与小屏模式均不抢占或依赖三指手势，保留平板系统（如 ZUI）的内置三指功能；原菜单与一二指路径覆盖全部常用操作。

## 手势与输入对照

| 输入场景 | 大屏模式（平板默认） | 小屏模式（手机默认） | 物理触摸板 / 外接鼠标 |
| --- | --- | --- | --- |
| 指针移动 | 单指直接定位 | 依触控/鼠标模式而定 | 单指悬停直接移动远端指针 |
| 左键点击 / 拖动 | 单指轻点 / 按住拖动 | 轻点 / 拖动 | 轻拍或按压点击、按住拖动 |
| 右键 | 单指长按 | 保持原有右键手势 | 右键点击或双指轻拍（依系统上报） |
| 双指滑动 | 发送远端滚轮（滚动指针/触点下方内容） | 本地视口平移与捏合缩放 | 发送远端滚轮（支持平滑惯性） |
| 三指手势 | 留给系统，应用不拦截 | 留给系统，应用不拦截 | 留给系统 |

## 模式切换与首次自托管配置

### 切换大屏 / 小屏模式

进入远程会话后，可通过以下两处菜单即时切换并持久化：

1. **显示设置菜单**：点击远程工具栏中的屏幕图标，在 **屏幕模式（Screen mode）** 区域选择 **大屏模式（Large screen）** 或 **小屏模式（Small screen）**。
2. **手势 / 触控模式面板**：点击远程工具栏中的触控/鼠标图标，在面板顶部切换 **大屏模式 / 小屏模式**。

### 首次自托管服务器配置

由于 RustDeskHD 使用独立包名并拥有独立存储空间，首次安装后需自行配置连接参数：

1. 打开 **RustDeskHD**，进入底部 **设置（Settings） → 网络（Network） → ID/中继服务器（ID/Relay Server）**。
2. 填入自托管的 ID 服务器、中继服务器（如需要）与公钥（Key）并保存。
3. 返回连接页即可使用自托管网络建立远程连接。

## 验证状态与已知限制

### 已完成验证

- **自动化回归测试**：已覆盖 Android 品牌解析、大屏/小屏默认判定与持久化、大屏单指点击与双指远端滚动、非对称双指落地无按键滞留、三指手势不抢占、物理触摸板悬停与双指滚轮及亚像素余数累积等 Flutter 单元测试。
- **实机验证**：在 Android 16 大屏平板（外接磁吸触摸板）连接 macOS 1.5.5 被控端环境下，已完成官方版与 `com.carriez.flutter_hbb.padtest` 共存安装、大屏/小屏切换、触屏与触摸板交替使用、物理触摸板单指悬停、触屏与触摸板双指流畅滚动以及三指交还系统的实机核验。

### 未覆盖项与已知限制

- **跨设备与跨被控端覆盖**：其他品牌/型号 Android 平板、手机以及 Windows、Linux 被控端的完整端到端实机表现尚未全面实测。
- **macOS 被控端原生惯性语义**：macOS 被控端仍沿用上游 `enigo` 的离散行级滚轮注入接口，未向系统发送触控板原生 `CGEvent` 惯性相位；当前平滑度改进来自 Android 侧的余数保留与高频惯性步进。
- **分发方式**：当前未发布签名后的正式 Release APK，需由开发者自行构建。

## 开发者构建指引

### 1. 环境准备

- Rust 工具链（含 `aarch64-linux-android` target）与 `cargo-ndk`
- Android SDK（`compileSdk 36`）与 Android NDK（已验证 NDK 28）
- JDK 21（Gradle 8.11 兼容）
- Flutter 3.24.5
- `libclang`（用于 `bindgen` 生成 Rust 绑定）

克隆仓库并初始化子模块：

```sh
git clone --recurse-submodules https://github.com/HessianZ/RustDeskHD.git
cd RustDeskHD
```

### 2. 构建 Android arm64 原生库（`librustdesk.so`）

配置 `ANDROID_NDK_HOME` 与 `LIBCLANG_PATH` 后，在仓库根目录执行：

```sh
NDK_PREBUILT="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/<host-tag>"
AR="$NDK_PREBUILT/bin/llvm-ar" \
RANLIB="$NDK_PREBUILT/bin/llvm-ranlib" \
STRIP="$NDK_PREBUILT/bin/llvm-strip" \
./flutter/ndk_arm64.sh

mkdir -p flutter/android/app/src/main/jniLibs/arm64-v8a
cp target/aarch64-linux-android/release/liblibrustdesk.so \
   flutter/android/app/src/main/jniLibs/arm64-v8a/librustdesk.so
cp "$NDK_PREBUILT/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so" \
   flutter/android/app/src/main/jniLibs/arm64-v8a/libc++_shared.so
```

注：`<host-tag>` 在 macOS 上通常为 `darwin-x86_64`，在 Linux 上通常为 `linux-x86_64`。

### 3. 构建 RustDeskHD 共存 APK（默认入口）

在 `flutter/` 目录执行：

```sh
cd flutter
flutter build apk --release --target-platform android-arm64 --split-per-abi
```

默认产物特征：

- 输出路径：`flutter/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
- `applicationId`：`com.carriez.flutter_hbb.padtest`
- 应用名称：`RustDeskHD`（无障碍服务名：`RustDeskHD Input`）
- 签名策略：存在 `flutter/android/key.properties` 时使用 release 签名配置；未提供 `key.properties` 时，非官方包名构建默认使用本机 debug 签名以便本地安装测试与同签名保留数据升级。

### 4. 上游兼容构建与自定义覆盖参数

如需按上游默认包名与名称构建，或自定义包名与显示名，可通过环境变量或 Gradle 属性覆盖：

```sh
# 还原上游默认配置（com.carriez.flutter_hbb / RustDesk）
RUSTDESK_ANDROID_UPSTREAM=true \
flutter build apk --release --target-platform android-arm64 --split-per-abi \
  --dart-define=RUSTDESK_ANDROID_DISPLAY_NAME=RustDesk

# 自定义共存包名与显示名
RUSTDESK_ANDROID_APP_ID=com.example.rustdeskhd \
RUSTDESK_ANDROID_APP_LABEL="RustDeskHD Dev" \
flutter build apk --release --target-platform android-arm64 --split-per-abi \
  --dart-define=RUSTDESK_ANDROID_DISPLAY_NAME="RustDeskHD Dev"
```

Gradle 侧同时支持 `-PrustdeskUpstreamBuild=true`、`-PrustdeskApplicationId=...` 与 `-PrustdeskAppLabel=...`。

### 5. 运行回归测试

```sh
cd flutter
flutter test \
  test/android_brand_test.dart \
  test/android_screen_mode_test.dart \
  test/android_touchpad_hover_test.dart \
  test/to_release_keys_test.dart \
  test/floating_mouse_safe_area_test.dart
```

## 开源许可与致谢

RustDeskHD 基于 [RustDesk](https://github.com/rustdesk/rustdesk) 源码开发，完整保留上游版权声明与 [AGPL-3.0](LICENCE) 许可条款。如需查阅上游多语言说明、桌面端编译教程或目录结构，请参考 [README.upstream.md](README.upstream.md) 与 [docs/README-ZH.md](docs/README-ZH.md)。
