# Pixel World 使用手册

这里是 <https://pixelworld.paperzhu.com/docs/> 的源文件，用 [VitePress](https://vitepress.dev/zh/) 构建。
构建结果在 `docs/docs/`，要和源文件一起提交。

## 修改手册

需要 Node.js 20 或更高版本。以下命令都在 `manual/` 里运行：

```sh
npm ci             # 第一次使用，或依赖更新后
npm run dev        # 边改边看，打开 http://localhost:5173/docs/
npm run build      # 构建到 ../docs/docs/，并自动检查
npm run preview    # 查看构建结果，包括官网首页
```

1. 修改这里的 `.md` 文件。
2. 运行 `npm run build`，确认显示「检查通过」。
3. 把 `manual/` 和 `docs/docs/` 的改动一起提交到 `site` 分支，推送后网站自动更新。

说明：

- 网站没有线上构建。只改 `.md` 不构建（包括在 GitHub 网页上直接编辑），网站和启动器都不会变。
- `docs/docs/` 每次构建都会清空重建，不要手动修改。图标等静态文件放在 `public/`。
- `npm run dev` 只包含手册，左上角的图标和「首页」「下载」链接此时打不开，属于正常现象。
- 新增页面后，在 `.vitepress/config.mts` 的 `sidebar` 里加上链接。
- 外观是 Material Design 3 风格：颜色在 `.vitepress/theme/tokens.css`（与官网首页同一套取值，首页改色时这里也要改），组件样式在 `style.css`。

## 不能破坏的约束

启动器的「使用文档」直接抓取手册网页，转成 Markdown 显示，不执行 JavaScript。
解析代码在 `main` 分支的 `lib/core/docs.dart`。已经装在用户电脑上的旧版本改不了，所以网页必须一直保持它们认识的样子：

| 约束 | 原因 |
| --- | --- |
| 地址保持 `/docs/<id>.html`，已有页面不改名、不删除 | 地址写死在启动器里 |
| 构建结果必须提交到 `site` 分支的 `docs/docs/` | 官网打不开时，启动器改从 GitHub 读取这个分支里的文件 |
| 每页只有一个 `<article>`，只包住正文 | 启动器读取第一个 `<article>`；没有的话会把导航也显示出来 |
| 提示框带 `callout` 类 | 启动器靠它识别提示框 |
| 标题的锚点链接里没有文字 | 否则启动器会在标题后面显示多余的链接 |

这些由 `.vitepress/launcher-compat.mts` 处理，`npm run check` 会检查。升级 VitePress 后要特别留意检查结果。

写内容时：

- 标题都要写锚点，例如 `## 系统要求 {#sec-1}`。已有的锚点不要改，别处可能链接到它们。
- 提示框用 `::: info`、`::: tip`、`::: warning` 或 `::: danger`，折叠内容用 `::: details 标题`。
- 正文里的图片要写 `alt`，没有 `alt` 的启动器不显示。启动器从 0.3.6 起支持 `public/` 里的 `.svg`，文件名只用字母、数字、`-` 和 `_`。
- SVG 要用色块（`fill`）画，不要靠缩放后的描边（`stroke`），否则启动器里线条会变细。二维码 `public/qq-group.svg` 尤其要注意，会扫不出来。
- 启动器只认识标题、段落、列表、表格、代码块、提示框和折叠块。卡片等自定义 HTML 只在网页上显示，重要内容要另外写成正文。
- 加粗内容以标点结尾、后面紧跟文字时，`**` 不生效，改用 `<strong>`。
