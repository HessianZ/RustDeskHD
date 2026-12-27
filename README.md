<img src="flutter/assets/rustdeskhd.svg" alt="RustDeskHD" width="96">

# RustDeskHD

RustDeskHD 是基于 [RustDesk 1.5.5](https://github.com/rustdesk/rustdesk/tree/1.5.5) 的社区分支，面向使用 Android 平板远程操作电脑的用户。可以直接触控桌面，用触摸板双指滚动，或用外接键盘切换远端窗口。Android 手机也可以使用小屏模式。

在 [GitHub Releases](https://github.com/HessianZ/RustDeskHD/releases) 下载 Android ARM64 测试版及 SHA-256 校验文件，或按 [Android 构建指南](docs/ANDROID-BUILD-ZH.md) 从源码构建。若已安装同包名且签名不同的本地构建，请先备份配置，卸载后再安装。卸载会清除应用数据。上游 RustDesk 的下载链接提供官方客户端。Windows、macOS、Linux、iOS 和 Web 沿用上游实现。

## 第一次连接

1. 在电脑上运行 RustDesk，查看远程 ID。平板上的 RustDeskHD 使用独立包名 `io.github.hessianz.rustdeskhd`，可以和官方版共存，连接记录、密码和服务器配置分别保存。
2. 使用自托管服务器时，打开平板的 **设置 → ID/中继服务器**，填写服务器信息。也可在官方版同一页面复制配置，到 RustDeskHD 粘贴，核对后保存。
3. 在 **连接** 页输入电脑的 ID，点击箭头发起连接。按提示输入密码或请对端确认。

电脑暂时离线时，点击输入框右侧的 **☆ 收藏** 即可先保存 ID，之后点收藏卡片连接。重复收藏同一 ID 只保留一张卡片，收藏操作不会新增最近连接记录。下图使用模拟器和示例 ID。

![离线收藏入口和设备卡片](docs/images/android-offline-favorite.png)

切到其他应用再回来时，RustDeskHD 会继续使用仍有效的连接。已建立的会话如果因后台限制或网络中断而断开，回到前台后会自动尝试重连，最多 6 次。等待时可以取消。主动断开、认证失败或对端拒绝后停止重试。

## 调整画面与帧率

点击会话左下角关闭键旁的显示器图标，打开 **显示设置**。菜单会随窗口宽度和字号调整为一至三栏。下图展示连接 Mac 时的模拟横屏界面。

![横屏显示设置中的键盘、屏幕模式、画质、编解码和常规选项](docs/images/android-session-options.png)

RustDeskHD 在 Android 远控会话中默认请求 **60 FPS**，平衡画质也适用。要调整目标帧率，打开 **画质 → 自定义**。单台电脑已保存的值优先于全局偏好，原先保存的 30 FPS 会保留。切换画质或重新连接时会继续使用该设备的设置。

使用公共服务器且未直连时，目标上限为 30 FPS。此时或对端版本低于 1.2.0 时，帧率选项会隐藏。实际帧率随网络、画面变化和两端编解码性能调整，可开启 **显示质量监测** 查看。

## 触屏、触摸板与鼠标

首次连接时，屏幕逻辑短边达到 600 dp 默认使用大屏模式。可以在 **显示设置 → 屏幕模式** 或手势面板顶部切换，手动选择会保留。

| 操作 | 大屏模式 | 小屏模式 |
| --- | --- | --- |
| 单指操作 | 轻点定位并点击，按住拖动，长按右键 | 依触控或鼠标模式操作 |
| 双指滑动 | 滚动触点下方的远端内容 | 平移本地视口 |
| 查看桌面 | 等比适配整屏 | 双指捏合缩放 |

两种模式都支持外接触摸板悬停、点击、拖动和双指惯性滚动，三指手势交给平板系统。部分平板会把鼠标滚轮转换为单指滑动，RustDeskHD 会识别符合系统滚动步长和时序的滑动，转回远端滚轮事件。此功能无需开启键盘无障碍服务。

## 用外接键盘切换窗口

| 远端系统 | 按键 | 操作 |
| --- | --- | --- |
| Windows | Alt + Tab | 按住 Alt，连按 Tab 选择窗口，松开 Alt 确认 |
| macOS | Meta + Tab | 按住 Meta（通常为 Windows 徽标键），连按 Tab 选择应用，松开 Meta 确认 |

按住 Shift 可反向切换。也可展开会话快捷键栏，点击 Tab 旁的组合键。习惯在 Mac 上使用 Alt + Tab 时，打开 **显示设置 → 键盘 → Command ⇄ Option**。该选项按远端 Mac 保存，与 Control 和 Command 交换选项依次生效。

- **Android 17 及以上** 默认使用系统键盘捕获。在会话快捷键栏的「…」中关闭「穿透到远端」，可将快捷键交回平板。部分组合键始终由系统保留。
- **Android 16 及更早版本** 如果 Alt + Tab 打开了平板最近任务，连接 Windows 或 Mac 后可按提示启用 **RustDeskHD 键盘快捷键** 无障碍服务。也可从 **显示设置 → 键盘 → 穿透到远端** 进入系统设置。无需开启用于控制平板的 RustDeskHD Input。

自动提示需要会话允许键盘控制、已有远端画面且检测到外接键盘。选择「稍后提醒」会在下次连接时重新检查，「不再提示」会关闭本机所有会话的自动提示。手动入口始终保留。

快捷键服务默认关闭。启用后，仅在获得焦点且允许控制的前台桌面会话中过滤实体 Alt、Meta 及其与 Tab 的组合键。服务不保存按键内容，也不申请读取窗口内容或模拟触屏的权限。可随时在系统无障碍设置中关闭。

## 使用限制

- 320 dp 窄窗同时显示七个底栏按钮时，底栏可能超出 16 dp。
- 键盘上报的键码取决于设备。华为 M6 原厂键盘的地球键会发送 Shift + 空格，无法作为 Meta 使用。
- 旧版 Android 的无障碍快捷键已在华为 M6 连接 Windows 时验证。该服务连接 Mac 的表现及 Linux 被控端的输入体验仍待实测。

## 构建与许可

[Android 构建指南](docs/ANDROID-BUILD-ZH.md) 说明了 Flutter 3.24.5、原生依赖、arm64 打包和自定义包名的配置方法。修改 [图标源文件](flutter/assets/rustdeskhd.svg) 后，在仓库根目录运行 `uv run res/gen_rustdeskhd.py` 生成 Android 图标。

RustDeskHD 保留 [RustDesk](https://github.com/rustdesk/rustdesk) 的版权声明，遵循 [GNU AGPL-3.0](LICENCE)。其他平台的使用和构建说明见 [上游 README](README.upstream.md) 和 [上游中文文档](docs/README-ZH.md)。
