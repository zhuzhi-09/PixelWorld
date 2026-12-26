import type { MarkdownRenderer } from 'vitepress'

/**
 * 让构建出的 HTML 能被启动器解析。
 *
 * 启动器（main 分支的 lib/core/docs.dart，包括已经发布、改不了的旧版本）直接抓取
 * 手册网页，把第一个 <article> 转成 Markdown 显示，不执行 JavaScript。
 */
export function launcherCompat(md: MarkdownRenderer) {
  md.core.ruler.push('launcher_article', (state) => {
    // renderInline（页面标题、折叠块标题等）也会走到这里，只处理整页
    if (state.inlineMode) return

    // 标题锚点链接默认带一个零宽空格，启动器会把它显示成多余的链接；内容为空时会跳过
    for (const token of state.tokens) {
      for (const child of token.children ?? []) {
        if (child.content === '&ZeroWidthSpace;') child.content = ''
        if (child.attrGet('class') === 'header-anchor') {
          child.attrSet('aria-label', `「${token.content.replace(/\s*\{#.*\}$/, '')}」的链接`)
        }
      }
    }

    // 只用 <article> 包住正文；没有它，启动器会连导航一起读进去
    const open = new state.Token('html_block', '', 0)
    open.content = '<article>\n'
    const close = new state.Token('html_block', '', 0)
    close.content = '</article>\n'
    state.tokens.unshift(open)
    state.tokens.push(close)
  })

  // 提示框要有 callout 类启动器才认得；没写标题时不要自动加上「INFO」之类的标题
  for (const type of ['info', 'tip', 'warning', 'danger']) {
    md.renderer.rules[`container_${type}_open`] = (tokens, idx) => {
      const title = tokens[idx].info.trim().slice(type.length).trim()
      const heading = title ? `<p class="custom-block-title">${md.renderInline(title)}</p>\n` : ''
      return `<div class="${type} custom-block callout">\n${heading}`
    }
    md.renderer.rules[`container_${type}_close`] = () => '</div>\n'
  }

  // 站内链接写成 install.html 而不是 ./install.html，与原来的手册一致
  const linkOpen = md.renderer.rules.link_open!
  md.renderer.rules.link_open = (...args) => linkOpen(...args).replace('href="./', 'href="')
}
