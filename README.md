# RustDeskHD

RustDeskHD 是面向 Android 平板的 [RustDesk](https://github.com/rustdesk/rustdesk) 社区分支。用手指直接操作远端桌面，用触摸板双指滚动页面，或用实体键盘切换远端应用。设备离线时也能先收藏 ID，切到其他应用再回来时可以自动恢复中断的会话。

本项目遵循上游 [GNU Affero General Public License v3.0 (AGPL-3.0)](LICENCE)，保留上游协议、JNI 导出规范与其他平台原有实现，不增加额外服务器、统计追踪或自动更新机制。

- 仓库地址 `https://github.com/HessianZ/RustDeskHD`
- 上游原始文档 [README.upstream.md](README.upstream.md) | [上游中文文档](docs/README-ZH.md) | [许可证 LICENCE](LICENCE)
- 发布边界说明 上游 `rustdesk/rustdesk` 的 GitHub Releases、Nightly、F-Droid、Flathub 与 `rustdesk.com` 官方链接均属于上游 RustDesk 发行版，与 RustDeskHD 相互独立。RustDeskHD 目前尚未提供预编译 Release 分发包，需由开发者从源码本地构建。

## 平板横屏下的会话设置

点会话左下角关闭键旁的**显示器图标**。在宽屏平板上，键盘和屏幕模式位于左栏，画质和编解码位于中栏，光标、声音等常规选项位于右栏。分屏、旋转或放大字号时，菜单会根据可用空间调整为一至三栏。

| RustDeskHD r7 · 单栏滚动 | RustDeskHD r8 · 分组平铺 |
| --- | --- |
| ![r7 横屏设置中需要向下滚动查看其余选项](docs/images/android-session-options-r7.png) | ![r8 横屏设置中可直接切换键位、屏幕模式和画质](docs/images/android-session-options-r8.png) |

两图均由对应版本的 Flutter 界面在相同的模拟 Mac 会话中渲染，视口为 1557 × 973 dp。

## 先收藏 ID，稍后再连接

在「连接」页输入远程 ID，点输入框右侧的 **☆ 收藏**。窄屏上只显示星标。设备会出现在本机的「收藏」列表中，点卡片即可发起连接。无需登录地址簿，也无需等对端上线。

![RustDeskHD 连接页，输入框右侧有星标，收藏列表中显示一台未连接的设备](docs/images/android-offline-favorite.png)

上图使用断网的 Android 模拟器和示例 ID。首次连接前，卡片显示通用设备图标。成功连接后可查看设备信息并重命名。重复收藏同一 ID 只保留一张卡片。手动收藏不会新增「最近连接」记录。

## 切回 RustDeskHD 时恢复会话

切到其他应用再返回 RustDeskHD 时，仍然有效的连接会继续使用。如果 Android 在后台关闭了连接，或网络暂时不可用，已建立的会话会在回到前台后自动尝试重连，最多 6 次。等待期间可以取消。主动断开、认证失败或对端拒绝时，自动重试会停止。

## 适用范围与共存机制

当前改造聚焦 Android 大屏移动设备与外接触摸板场景，Windows、macOS、Linux、iOS 与 Web 端沿用上游原有实现。

Android 默认构建使用独立包名 `io.github.hessianz.rustdeskhd`，桌面名称为 `RustDeskHD`。应用数据目录与 ContentProvider 权限范围与官方版 `com.carriez.flutter_hbb` 及旧测试版 `com.carriez.flutter_hbb.padtest` 相互隔离，可在同一台设备上独立安装并共存，互不覆盖。内部配置目录与本地配置文件名保持兼容，同包名且同签名升级安装可保留既有连接记录与服务器设置。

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

### 用鼠标滚轮滚动远端页面

部分平板会把实体滚轮的每一格转换为单指滑动，导致远端光标移动，甚至触发左键。r13 在远控会话中自动将这类滑动还原为滚轮事件，滚动时光标停在原处。无需开启键盘快捷键服务。

识别依据是系统提供的滚动步长和实际输入序列，不限定平板或鼠标型号。接入带滚轮的鼠标后，只有虚拟触点在 40 毫秒内沿竖直方向连续移动两个同向半步，才会触发转换。普通滚轮和手指触屏沿用原有处理方式。

### 用实体键盘切换远端应用

| 远端系统 | 实体键盘操作 | 屏幕快捷键 |
| --- | --- | --- |
| Windows | 按住 Alt，连按 Tab 选择窗口，松开 Alt 确认 | Alt + Tab |
| macOS | 按住 Meta（通常是 Windows 徽标键），连按 Tab 选择应用，松开 Meta 确认 | Cmd + Tab |

按住 Shift 可反向切换。实体键被平板系统占用时，也可以展开会话快捷键栏，点击 Tab 旁的组合键按钮。

**Android 17 及以上** 默认使用系统键盘捕获。若想让平板处理快捷键，展开会话快捷键栏的「…」，关闭「穿透到远端」。部分组合键始终由系统保留。

**Android 16 及更早版本** 如果 Alt + Tab 打开了平板的最近任务，可以启用「RustDeskHD 键盘快捷键」无障碍服务。

从 r14 起，连接 Windows 或 Mac 并看到远端画面后，如果会话允许键盘控制、检测到外接键盘且服务尚未开启，应用会提示「用外接键盘切换远端窗口」。会话中途接入键盘也能触发提示。

| 选择 | 效果 |
| --- | --- |
| 前往开启 | 打开系统无障碍设置，由你手动授权 |
| 稍后提醒 | 本次会话不再提示，下次连接时重新检查 |
| 不再提示 | 关闭这台平板上所有远端会话的自动提示，保留手动入口 |

没有看到提示或想稍后设置时，点会话左下角关闭键旁的显示器图标，选择 **键盘 → 穿透到远端**。

在系统无障碍设置中打开 **RustDeskHD 键盘快捷键**。华为 M6 上的入口位于「已安装的服务」。无需开启用于控制平板本身的 `RustDeskHD Input`。返回应用后会显示服务状态，关闭菜单即可试用快捷键，无需重新连接。要停用此功能，在系统无障碍设置中关闭同一服务。

该服务默认关闭。开启后，RustDeskHD 仅在允许控制且获得焦点的前台桌面会话中请求过滤键盘事件，转发实体 Alt、Meta 及其与 Tab 的组合键。服务不保存按键内容，也不申请读取窗口内容或模拟触屏的权限。

**在 Mac 上使用 Alt + Tab** 时，打开「显示设置 → 键盘 → Command ⇄ Option」。默认情况下 Meta 对应 Command，Alt 对应 Option。交换设置按远端 Mac 保存。若同时启用「交换 Control 键和 Command 键」，两项交换会依次生效。连接 Windows 无需交换键位。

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

在联想小新 Pad Pro 13（Android 17）搭配原厂磁吸键盘、连接运行 RustDesk 1.5.5 的 Mac 时，已实测以下操作。

- RustDeskHD 与官方版及旧测试版共存，使用独立的服务器配置。
- 触摸板单指移动、按下拖动、双指滚动，以及大屏模式下的触屏双指滚动。
- 使用 Meta + Tab 切换 Mac 应用，开启键位交换后使用 Alt + Tab 切换。
- 在横屏显示设置中切换键位，关闭菜单后继续使用实体键盘。
- 切到系统设置 2 秒后返回，原连接保持正常。分别停留 12 秒和 65 秒后返回，系统已关闭原连接，两次均在回到前台约 1 秒时观察到新连接和画面刷新。恢复时间取决于网络和设备状态。

华为平板 M6（Android 10，EMUI 12）搭配蓝牙鼠标和原厂磁吸键盘，已实测以下操作。

- r14 保留数据升级后，原有快捷键授权仍然有效。仅接入罗技 M585/M590 鼠标时，键盘检测会排除该鼠标。未授权时的引导选项和返回提示已通过模拟验证。
- r13 使用罗技 M585/M590 蓝牙鼠标控制 Windows，实体滚轮可正常滚动页面，光标保持原位，未出现误点击。
- r12 开启「RustDeskHD 键盘快捷键」后，按住左 Alt 连按两次 Tab，Windows 端正常切换窗口。平板保持在远控会话，松手后修饰键状态归零。
- 这款键盘的地球键上报 Shift + 空格，地球键 + Tab 上报 Shift + 空格 + Tab。RustDeskHD 保留其原有行为，未将地球键映射为 Meta。
- r11 修复了单指轻点误触右键的问题，实测单指轻点恢复左键。
- 已验证迁移自托管服务器配置、保留数据升级，以及直接收藏 Mac 和 Windows 的 ID。

断网收藏、去重、冷启动后保留和移除已在 Android 13 模拟器上验证。

双栏、窄窗、深色主题和放大字号的布局经过 Flutter 组件测试。在 320 dp 宽的窗口中，同时显示七个底栏按钮时，底栏会超出 16 dp。旧版 Android 的无障碍快捷键穿透已在 M6 连接 Windows 时验证，连接 Mac 时的表现以及 Linux 被控端的输入体验仍待实测。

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
