<div align="center">

<img src=".github/images/logo.png" width="128" alt="Pixel World 图标">

# Pixel World

**好看、顺手的跨平台 Minecraft Java 版启动器**

Material Design 3 界面 · Windows / macOS / Linux / Android · 开源免费<br>
<sub>第三方启动器，与 Mojang、Microsoft 和 PCL 官方无关</sub>

[![最新版本](https://img.shields.io/github/v/release/zhuzhi-09/PixelWorld?label=%E6%9C%80%E6%96%B0%E7%89%88%E6%9C%AC&color=1370F3)](https://github.com/zhuzhi-09/PixelWorld/releases/latest)
[![总下载量](https://img.shields.io/github/downloads/zhuzhi-09/PixelWorld/total?label=%E6%80%BB%E4%B8%8B%E8%BD%BD%E9%87%8F&color=1370F3)](https://github.com/zhuzhi-09/PixelWorld/releases)
[![许可证](https://img.shields.io/badge/%E8%AE%B8%E5%8F%AF%E8%AF%81-Apache--2.0-1370F3)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.47.9-1370F3?logo=flutter&logoColor=white)](https://flutter.dev)
[![Bilibili](https://img.shields.io/badge/Bilibili-%E7%AB%B9%E7%BA%B8-FB7299?logo=bilibili&logoColor=white)](https://space.bilibili.com/513302877)

[![Windows](https://img.shields.io/badge/Windows-x64%20%7C%20ARM64-0078D4?style=flat)](https://github.com/zhuzhi-09/PixelWorld/releases/latest)
[![Android](https://img.shields.io/badge/Android-8.0%2B-3DDC84?style=flat&logo=android&logoColor=white)](https://github.com/zhuzhi-09/PixelWorld/releases/latest)
[![macOS](https://img.shields.io/badge/macOS-12%2B-555555?style=flat&logo=apple&logoColor=white)](https://github.com/zhuzhi-09/PixelWorld/releases/latest)
[![Linux](https://img.shields.io/badge/Linux-%E6%B5%8B%E8%AF%95%E7%89%88-E95420?style=flat&logo=linux&logoColor=white)](https://github.com/zhuzhi-09/PixelWorld/releases/tag/nightly)

[**下载**](https://github.com/zhuzhi-09/PixelWorld/releases/latest) · [官网](https://pixelworld.paperzhu.com) · [使用文档](https://pixelworld.paperzhu.com/docs/) · [反馈问题](https://github.com/zhuzhi-09/PixelWorld/issues) · [赞助](https://afdian.com/a/Paper_Zhu)

<img src=".github/images/home-split.webp" width="860" alt="首页的「上下」布局：背景图片铺满窗口，操作栏变成毛玻璃">

</div>

## 三种首页，随你换

<table>
<tr>
<td width="50%"><img src=".github/images/home-standard.webp" alt="「标准」布局"></td>
<td width="50%"><img src=".github/images/home-minimal.webp" alt="「极简」布局"></td>
</tr>
<tr>
<td align="center"><b>标准</b>：常用功能都在第一屏</td>
<td align="center"><b>极简</b>：底部一条操作栏，其余都留给壁纸</td>
</tr>
</table>

上面的大图是「上下」布局。换上自己的壁纸，面板会变成毛玻璃，主题色从图里自动取。

## 亮点

<table>
<tr><td nowrap>🧩 <b>九种加载器</b></td><td>Forge、NeoForge、Fabric、Quilt、OptiFine 等直接在启动器里装，安卓上也能装 Forge 和 NeoForge</td></tr>
<tr><td nowrap>📦 <b>装模组不求人</b></td><td>直接搜索 Modrinth，前置自动装好；常用模组可以用中文名搜（0.3.6 起）</td></tr>
<tr><td nowrap>📱 <b>手机也能玩</b></td><td>安卓内置游戏运行时，支持 1.7 到 26.x，自带触屏按键</td></tr>
<tr><td nowrap>🤖 <b>AI 帮你排错</b></td><td>游戏崩了让 AI 读日志，还能帮你装模组；接口自己填，不想用可以全部关掉（0.3.6 起）</td></tr>
<tr><td nowrap>🔄 <b>电脑手机互传</b></td><td>同一 Wi-Fi 下直接传存档、模组和配置</td></tr>
<tr><td nowrap>🔒 <b>不收集数据</b></td><td>没有统计，也没有崩溃上报</td></tr>
</table>

## 下载

项目仍在开发中，已经可以日常使用。

| 平台 | 选哪个文件 | 说明 |
|---|---|---|
| **Windows**（x64） | `*-windows-x64-setup.exe`，或便携版 `*-windows-x64-portable.zip` | 大多数电脑选这个 |
| **Windows**（ARM64，测试版） | `*-windows-arm64-setup.exe`，或便携版 `*-windows-arm64-portable.zip` | 骁龙等 ARM 处理器的电脑 |
| **Android** | `*-android-arm64.apk` | 需要 Android 8.0 及以上、64 位 ARM |
| **macOS** | `*-macos.dmg` | 需要 macOS 12 及以上，Apple 芯片与 Intel 通用；没有经过 Apple 公证 |
| **Linux** | deb、rpm、Arch 包、AppImage、tar.gz | 测试中，只在 [Nightly](https://github.com/zhuzhi-09/PixelWorld/releases/tag/nightly) 里提供，支持 x86_64 与 ARM64；需要 Ubuntu 24.04 及以上，或 glibc 2.39 及以上的发行版 |

- [**正式版**](https://github.com/zhuzhi-09/PixelWorld/releases/latest)：推荐大多数人使用。
- [**Nightly**](https://github.com/zhuzhi-09/PixelWorld/releases/tag/nightly)：`main` 分支每次更新后自动构建，包含最新改动，可能不稳定。版本号为「正式版本号-日期-提交号」，例如 `0.3.5-270101-b59213a`。

## 关于本项目

Pixel World 使用 Flutter 开发，视觉上遵循 Google 的 Material Design 3 设计语言。本项目为轻度使用 PCL 仓储库，二级与三级菜单界面布局参考 [PCL 社区版（PCL-CE）](https://www.pclc.cc)。

> [!IMPORTANT]
> **Pixel World 是第三方 Minecraft 启动器，本项目为轻度使用 [Plain Craft Launcher（PCL）](https://github.com/Meloong-Git/PCL) 仓储库**，由第三方开发和维护，与 PCL 及其作者龙腾猫跃无关，也不代表 PCL 官方。请勿就本软件的问题打扰 PCL 作者。

本项目遵循 PCL 的[《PCL 存储库合理使用指南》](PCL-GUIDE.md)，保留必要的 PCL 署名、兼容说明，并公开源代码。

<details>
<summary><b>完整功能列表</b></summary>

- **版本**：下载与安装原版（正式版、快照、远古版、愚人节版本）；版本选择、改名、复制、删除；版本隔离（与 PCL-CE 规则相同）；每个版本单独的 Java、内存、参数等设置。
- **模组加载器**：Forge、NeoForge、Fabric、Quilt、Legacy Fabric、LiteLoader、Cleanroom、OptiFine（独立安装，或作为模组与加载器一起安装）、LabyMod。需要运行安装器的 Forge、NeoForge、Cleanroom 与 OptiFine 在安卓上也能直接安装。
- **资源**：从 Modrinth 搜索并安装模组、整合包（.mrpack）、光影包、资源包、数据包，自动安装必需的前置模组；常用模组可以用中文名搜索，中文界面同时显示中文名和原名，没收录的可以跳转到 MC 百科搜索（0.3.6 起，Nightly 已包含）；模组启用与禁用；存档、截图等文件管理。
- **下载**：官方源与 BMCLAPI 镜像，失败自动回退；多线程下载；SHA-1 校验；结尾的慢连接自动换节点。
- **账户**：微软正版登录（官方设备代码流程，安卓上切到浏览器授权后被系统杀掉也能接着完成）；为了正版验证，需要先登录一次拥有 Minecraft 的微软账户，之后才能使用离线账户和外置登录（authlib-injector）。账户在 Windows 上用 DPAPI 加密保存，不经过任何作者自建的服务器。
- **Java**：自动查找本机 Java，缺少时按版本需要自动下载。
- **隐私与更新**：没有统计和崩溃上报；检查更新时只接受带发布签名的更新信息。隐私说明见[官网](https://pixelworld.paperzhu.com/docs/privacy.html)。
- **启动与排错**：启动游戏、游戏日志、崩溃分析；可选的 AI 排障助手（自填接口），可以查看日志、搜索并安装模组、修改配置文件、备份与恢复，修改前会先问你（可以选择在本次对话中允许同类操作）。
- **AI 助手的扩展**：联网搜索；AI 自己的工作区；接入外部 MCP 服务；安卓上可以在游戏里直接提问。不需要的话可以在「设置 → 其他」里关闭全部 AI 功能（0.3.6 起，Nightly 已包含）。
- **工具**：电脑和手机在同一 Wi-Fi 下互传存档、模组和配置；皮肤与头像；服务器查询。
- **个性化**：背景图片（面板变毛玻璃，主题色从图里自动取）；首页「标准 / 上下 / 极简」三种布局；界面支持简体中文、繁体中文和英文。
- **从 PCL-CE 迁移**：导入全局设置、游戏文件夹与账户；直接使用 PCL-CE 的版本文件夹与版本设置。
- **安卓**：内置游戏运行时，支持 1.7 及以上的 Java 版（到 26.x）；渲染器可选 Krypton Wrapper（大多数版本的默认选择）、MobileGlues、Zink（Adreno 上使用 Turnip）、系统 GLES；触屏操作按键与摇杆，也可以一键装 TouchController 模组。

安卓的游戏运行时见 [android/runtime](android/runtime/NOTICE.md)。macOS 的 Apple 芯片上，1.12.2 到最新版本均已实测。

</details>

<details>
<summary><b>接下来打算做的</b></summary>

- 安卓上运行自选的 jar 文件。
- 安卓与 macOS 上用系统密钥库（Android Keystore、钥匙串）加密账户与 API Key。
- Linux 正式版与更多发行版验证。
- CurseForge 整合包安装。
- 安卓：手柄、自定义按键布局。

</details>

<details>
<summary><b>自己构建</b></summary>

需要 Flutter 3.47.9（与 CI 一致）。Windows 构建另需 Visual Studio 2022 的“使用 C++ 的桌面开发”工作负载（含 C++ CMake 工具）。

```bash
flutter pub get
flutter run -d windows
flutter build windows --release --no-tree-shake-icons
```

发布构建需要加 `--no-tree-shake-icons`：当前 Flutter 版本裁剪图标字体时会漏掉部分图标。

自己构建的版本没有内置微软登录用的 Client ID：构建时加上 `--dart-define=PCLPW_MS_CLIENT_ID=<你的 Azure 应用 Client ID>`，或者在「设置 → 其他」里填写，否则不能登录微软账户。

打包 Windows 安装程序与便携版（输出到 `dist/`）：

```bash
dart run tool/build_installer.dart
```

安装程序只为当前用户安装，不需要管理员权限；外壳用系统自带的 .NET Framework 编译器编译。

安卓版（arm64）：

```bash
flutter build apk --release --target-platform android-arm64 --no-tree-shake-icons
```

自动发布由 [.github/workflows/release.yml](.github/workflows/release.yml) 完成，PR 的自动检查与试用包由 [.github/workflows/ci.yml](.github/workflows/ci.yml) 完成。官网的更新信息用仓库 Secret `UPDATE_SIGNING_KEY`（Ed25519）签名。安卓的发布签名来自仓库 Secrets：`ANDROID_KEYSTORE_BASE64`（密钥库的 base64）、`ANDROID_KEYSTORE_PASSWORD`、`ANDROID_KEY_ALIAS`、`ANDROID_KEY_PASSWORD`；没有配置时使用调试签名。

</details>

## 许可证

Pixel World 自身的代码以 [Apache-2.0](LICENSE) 协议开源。版权、参考过 PCL 与 PCL-CE 的部分及第三方内容见 [NOTICE](NOTICE)。PCL 的相关规则见 [PCL-GUIDE.md](PCL-GUIDE.md)。

Minecraft 是 Mojang Studios 的商标。本软件不是官方 Minecraft 产品，未经 Mojang 或 Microsoft 批准，也与其无关。

## 赞助作者

你可以在爱发电赞助 Pixel World 的开发者竹纸：[afdian.com/a/Paper_Zhu](https://afdian.com/a/Paper_Zhu)。

感谢爱发电提供平台支持！
