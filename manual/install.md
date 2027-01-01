---
title: 下载与安装
description: Pixel World 在 Windows、macOS、Android、Linux 上的系统要求、安装步骤和首次打开提示。
---

# 下载与安装 {#install}

所有版本都在 [GitHub Releases](https://github.com/zhuzhi-09/PixelWorld/releases) 发布。正式版最稳定，Nightly 是 `main` 分支每次更新后自动构建的测试版。 {.lead}

## 系统要求 {#sec-1}

| 平台 | 要求 | 安装包 |
| --- | --- | --- |
| Windows（x64） | Windows 10 及以上，64 位 | 安装版 `*-windows-x64-setup.exe`、便携版 `*-windows-x64-portable.zip` |
| Windows（ARM64，测试版） | 骁龙等 ARM 处理器的电脑 | `*-windows-arm64-setup.exe`、`*-windows-arm64-portable.zip` |
| macOS | macOS 12 及以上，Apple 芯片与 Intel 通用 | `*-macos.dmg` |
| Android | Android 8.0 及以上，64 位 ARM | `*-android-arm64.apk` |
| Linux（测试中） | Ubuntu 24.04 及以上，或 glibc 2.39 及以上的发行版；x86_64 或 ARM64 | 只在 Nightly 里提供，见 [Linux](#linux) |

## Windows {#sec-2}

### 安装版（推荐） {#sec-3}

1. 下载 `PixelWorld-版本号-windows-x64-setup.exe` 并运行，ARM 处理器的电脑选 `windows-arm64`。
2. 安装程序只为当前用户安装，不需要管理员权限，默认装到 `%LOCALAPPDATA%\Programs\Pixel World`，安装目录可以修改。
3. 安装版可以在启动器里检查并自动更新。

首次运行时 Windows SmartScreen 可能提示「Windows 已保护你的电脑」，点「更多信息」→「仍要运行」即可。安装包来自本项目的 GitHub Releases，可以在那里核对文件来源。

### 便携版 {#sec-4}

下载 `*-portable.zip` 解压到任意目录，运行其中的 `Pixel World.exe`。适合放在 U 盘里，或者不想安装的时候使用。便携版也能在启动器内更新，更新时会替换程序文件。

安装版与便携版共用同一份用户数据（设置、账户、默认游戏文件夹），换一种方式打开不会丢配置。

## macOS {#sec-5}

1. 下载 `*-macos.dmg`，打开后把 Pixel World 拖进「应用程序」文件夹。
2. 第一次打开时，如果提示「无法验证开发者」或「Apple 无法检查 App 是否包含恶意软件」，打开「系统设置 → 隐私与安全性」，在下方点「仍要打开」；也可以右键 App 选择「打开」。

::: warning
Pixel World 没有经过 Apple 公证，所以会有上面的提示。应用本身是开源的，可以自行从源码构建。更新时打开下载好的 dmg，把新的 Pixel World 拖进「应用程序」覆盖旧版本即可，游戏文件不受影响。
:::

## Android {#sec-6}

1. 下载 `*-android-arm64.apk`，用文件管理器或浏览器打开。
2. 系统会提示「禁止安装未知应用」，按提示允许当前应用安装，然后确认安装。
3. 要求 Android 8.0 及以上、64 位 ARM 处理器；x86 设备暂时不支持。

安卓版不在应用商店上架。覆盖安装会保留游戏、账户和设置；第一次打开时会询问游戏文件夹放在哪里，详见 [安卓版](./android.md)。

## Linux（测试中） {#linux}

Linux 版目前只在 [Nightly](https://github.com/zhuzhi-09/PixelWorld/releases/tag/nightly) 里提供，正式版里还没有。需要 Ubuntu 24.04 及以上，或 glibc 2.39 及以上的发行版。普通电脑选文件名带 `amd64`、`x86_64` 或 `x64` 的，ARM64 电脑选 `arm64` 或 `aarch64`。

| 安装包 | 适合 |
| --- | --- |
| `*.deb` | Debian、Ubuntu |
| `*.rpm` | Fedora、openSUSE、RHEL |
| `*.pkg.tar.zst` | Arch、CachyOS、Manjaro，用 `sudo pacman -U 文件名` 安装 |
| `*.AppImage` | 其他发行版，`chmod +x` 后直接运行 |
| `*.tar.gz` | 解压后运行 `PixelWorld/pcl_pw` |

## Nightly 测试版 {#sec-7}

`main` 分支每次更新后，会自动构建 Nightly，发布在 [nightly 标签](https://github.com/zhuzhi-09/PixelWorld/releases/tag/nightly)下，包含最新的改动，也可能不稳定。想尝鲜或者帮忙测试时可以下载；日常使用建议选正式版。

Nightly 的版本号是「正式版本号-日期-提交号」，例如 `0.3.4-261230-c6fce8c`：在 0.3.4 之后、2026 年 12 月 30 日（北京时间）的提交 `c6fce8c`。文件名里也带着它，例如 `PixelWorld-0.3.4-261230-c6fce8c-windows-x64-setup.exe`。反馈问题时，请写上「设置 → 关于」里显示的完整版本号。

## 下载慢或打不开 GitHub {#sec-8}

可以先到 [竹纸软件下载站](https://download.paperzhu.com) 下载，那里会同步最新正式版。启动器内的游戏下载也支持 BMCLAPI 镜像：在「设置 → 其他 → 下载」里把下载源换成 BMCLAPI，失败时还会自动回退到官方源。

## 校验下载的文件 {#sec-9}

`update.json` 中每个发布文件都有 `size` 与 `sha256`，可以用系统自带的工具核对，例如 Windows 上：

```
certutil -hashfile PixelWorld-0.3.5-windows-x64-setup.exe SHA256
```

启动器自己下载更新时也会核对大小与 SHA-256，校验不通过会删除文件并报错。
