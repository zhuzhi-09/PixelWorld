import { defineConfig } from 'vitepress'
import { launcherCompat } from './launcher-compat.mts'

const repo = 'https://github.com/zhuzhi-09/PixelWorld'

export default defineConfig({
  lang: 'zh-CN',
  title: 'Pixel World',
  titleTemplate: ':title · Pixel World 文档',
  description: 'Pixel World 使用文档',

  // 地址必须保持 /docs/<id>.html，旧版启动器写死了这个地址，见 README.md
  base: '/docs/',
  cleanUrls: false,
  outDir: '../docs/docs',
  srcExclude: ['README.md'],
  // 逐页处理，让搜索索引的顺序固定：内容没变时重新构建不产生改动
  buildConcurrency: 1,

  // 所有页面都在同一层，用相对路径引用官网首页的图标，不另存一份
  head: [
    ['link', { rel: 'icon', href: '../favicon.png' }],
  ],

  markdown: {
    // > [!NOTE] 一类的提示框没有 callout 类，统一用 ::: info / warning
    gfmAlerts: false,
    codeCopyButtonTitle: '复制代码',
    config: launcherCompat,
  },

  themeConfig: {
    logo: { src: '../favicon.png', alt: '' },
    // 首页不属于手册，要整页跳转（target），不能走 VitePress 的站内路由
    logoLink: { link: '../index.html', target: '_self' },
    nav: [
      { text: '首页', link: '../index.html', target: '_self' },
      { text: '下载', link: '../index.html#download', target: '_self' },
      { text: '文档', link: '/', activeMatch: '.' },
    ],
    socialLinks: [{ icon: 'github', link: repo }],

    sidebar: [
      {
        text: '使用指南',
        items: [
          { text: '总览', link: '/' },
          { text: '下载与安装', link: '/install' },
          { text: '第一次启动', link: '/first-run' },
          { text: '版本与加载器', link: '/versions' },
          { text: '模组与资源', link: '/resources' },
          { text: '安卓版', link: '/android' },
          { text: 'AI 排障', link: '/ai' },
          { text: '常见问题与排错', link: '/troubleshooting' },
        ],
      },
      { text: '社区', items: [{ text: 'QQ 群机器人', link: '/qq-bot' }] },
      { text: '接口', items: [{ text: '启动器接口', link: '/api' }] },
      { text: '素材', items: [{ text: '图标素材', link: '/icons' }] },
      { text: '其他', items: [{ text: '隐私说明 · Privacy', link: '/privacy' }] },
    ],

    editLink: { pattern: `${repo}/edit/site/manual/:path`, text: '在 GitHub 上编辑此页' },
    footer: {
      message: `Pixel World（PixelsWorld 修改版）· <a href="${repo}/blob/main/LICENSE">开源许可</a> · <a href="privacy.html">隐私说明</a> · <a href="../index.html" target="_self">官网首页</a> · <a href="${repo}">GitHub</a>`,
      copyright: '非 PCL 官方网站 · 与 Mojang Studios、Microsoft 无关',
    },

    outline: { level: [2, 3], label: '本页目录' },
    docFooter: { prev: '上一篇', next: '下一篇' },
    sidebarMenuLabel: '文档目录',
    returnToTopLabel: '回到顶部',
    skipToContentLabel: '跳到正文',
    darkModeSwitchLabel: '外观',
    lightModeSwitchTitle: '切换到浅色模式',
    darkModeSwitchTitle: '切换到深色模式',
    notFound: {
      title: '找不到页面',
      quote: '这个页面不存在，或者已经移走。',
      linkLabel: '回到文档总览',
      linkText: '回到文档总览',
    },

    search: {
      provider: 'local',
      options: {
        miniSearch: {
          options: {
            // 默认按空格分词，搜不到句子中间的中文。这里把连续的中文切成两字一组，
            // 配合 AND 和前缀匹配，效果接近按原文查找。
            // 函数会被转成文本放进网页，不能引用外部变量，所以搜索词的切法在下面另写一份。
            tokenize: (text) =>
              (text.toLowerCase().match(/[\u3400-\u9fff]+|[^\s\p{P}\p{S}\u3400-\u9fff]+/gu) ?? []).flatMap((run) =>
                /[\u3400-\u9fff]/.test(run) ? [...run].map((_, i) => run.slice(i, i + 2)) : run,
              ),
          },
          searchOptions: {
            combineWith: 'AND',
            prefix: true,
            fuzzy: 0,
            // 与上面相同，只是不要末尾落单的字，免得结果里到处高亮这个字
            tokenize: (text) =>
              (text.toLowerCase().match(/[\u3400-\u9fff]+|[^\s\p{P}\p{S}\u3400-\u9fff]+/gu) ?? []).flatMap((run) =>
                /[\u3400-\u9fff]{2}/.test(run) ? [...run].slice(1).map((_, i) => run.slice(i, i + 2)) : run,
              ),
          },
        },
        translations: {
          button: { buttonText: '搜索文档', buttonAriaLabel: '搜索文档' },
          modal: {
            displayDetails: '显示详细内容',
            resetButtonTitle: '清空',
            backButtonTitle: '关闭搜索',
            noResultsText: '没有找到',
            footer: {
              selectText: '打开',
              selectKeyAriaLabel: '回车',
              navigateText: '选择',
              navigateUpKeyAriaLabel: '上箭头',
              navigateDownKeyAriaLabel: '下箭头',
              closeText: '关闭',
              closeKeyAriaLabel: 'Esc',
            },
          },
        },
      },
    },
  },
})
