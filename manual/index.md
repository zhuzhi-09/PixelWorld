---
title: 文档
titleTemplate: ':title · Pixel World'
description: Pixel World 使用文档：下载安装、第一次启动、版本与加载器、模组与资源、安卓版、常见问题与启动器接口。
---

# 文档 {#index}

Pixel World 是第三方 Minecraft 启动器，本项目为轻度使用 PCL 仓储库，支持 Windows、macOS、Linux 与 Android。这里是从安装到排错的完整说明。 {.lead}

::: info
<strong>界面正在重做，敬请期待。</strong>PCL 系列的界面在手机上不便于操作，Pixel World 已改用更适合触屏的新界面，并完成品牌更新。现有版本、存档和设置都会保留。
:::

::: info
Pixel World 由第三方独立开发和维护，与 PCL 及其作者龙腾猫跃无关，也不代表 PCL 官方。遇到本软件的问题请到 [GitHub Issues](https://github.com/zhuzhi-09/PixelWorld/issues) 反馈，不要打扰 PCL 作者。
:::

<div class="cards">
  <a class="card" href="install.html">
    <span class="icon"><img src="/icons/material/download.svg" alt=""></span>
    <span class="t">下载与安装</span>
    <span class="d">Windows、macOS、Android 的安装包与首次打开提示。</span>
  </a>
  <a class="card" href="first-run.html">
    <span class="icon"><img src="/icons/material/rocket_launch.svg" alt=""></span>
    <span class="t">第一次启动</span>
    <span class="d">游戏文件夹、账户、Java 和第一个游戏版本。</span>
  </a>
  <a class="card" href="android.html">
    <span class="icon"><img src="/icons/material/smartphone.svg" alt=""></span>
    <span class="t">安卓版</span>
    <span class="d">内置运行时、渲染器选择、触屏操作与已知限制。</span>
  </a>
</div>

## 使用指南 {#sec-1}

- [下载与安装](./install.md)：系统要求、安装版与便携版的区别、GitHub 下载慢时怎么办。
- [第一次启动](./first-run.md)：选择游戏文件夹、添加账户、准备 Java、安装并启动第一个版本。
- [版本与加载器](./versions.md)：原版与 Forge、NeoForge、Fabric、Quilt 等加载器，版本隔离与每个版本单独的设置。
- [模组与资源](./resources.md)：从 Modrinth 安装模组、光影、资源包和数据包，管理存档与截图，局域网互传。
- [安卓版](./android.md)：支持的版本、渲染器、渲染比例和安装器限制。
- [AI 排障](./ai.md)：接入自己的模型，查看日志、安装模组、改配置、备份恢复，以及启动器提供的操作接口。
- [常见问题与排错](./troubleshooting.md)：看日志、崩溃分析、更新与反馈。

## 接口 {#sec-2}

[启动器接口](./api.md) 说明了更新检查与公告读取的地址、`update.json` 与 `notices.json` 的字段和格式版本规则。

## 素材 {#sec-3}

[图标素材](./icons.md)：启动器用到的 Material 图标、加载器图标和应用图标，可以逐个下载 SVG。

## 遇到问题 {#sec-4}

先看看 [常见问题与排错](./troubleshooting.md)；仍然解决不了，请带上启动器版本、系统和游戏日志，到 [GitHub Issues](https://github.com/zhuzhi-09/PixelWorld/issues) 反馈。
