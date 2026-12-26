// 检查 docs/docs 里构建好的页面能否被启动器解析、站内链接和锚点是否有效。约束的来由见 README.md
import { existsSync, readFileSync, readdirSync } from 'node:fs'
import { dirname, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const site = resolve(dirname(fileURLToPath(import.meta.url)), '../../docs')
const out = resolve(site, 'docs')

// 启动器写死的页面（main 分支 lib/core/docs.dart 的 docPages），加上首页和 README 链接到的隐私说明
const required = ['index', 'install', 'first-run', 'versions', 'resources', 'android', 'ai', 'troubleshooting', 'api', 'privacy']

const errors = []
const read = (file) => readFileSync(file, 'utf8')
const idsOf = (html) => new Set([...html.matchAll(/\sid="([^"]+)"/g)].map((m) => m[1]))

for (const id of required) {
  if (!existsSync(resolve(out, `${id}.html`))) errors.push(`缺少 ${id}.html，已发布的启动器或网站会打不开这一页`)
}

const pages = readdirSync(out).filter((f) => f.endsWith('.html') && f !== '404.html')
for (const page of pages) {
  const html = read(resolve(out, page))
  const fail = (message) => errors.push(`${page}：${message}`)

  const articles = html.match(/<article[\s>]/g)?.length ?? 0
  const article = html.match(/<article>([\s\S]*?)<\/article>/)?.[1] ?? ''
  if (articles !== 1) fail(`应该正好有一个 <article>，实际有 ${articles} 个`)
  if (!/<h1[\s>]/.test(article)) fail('<article> 里没有一级标题，正文可能没有写进静态 HTML')
  if (/<(nav|aside|footer)[\s>]/.test(article)) fail('<article> 里混进了导航或页脚')
  if (/\u200b|&ZeroWidthSpace;|&#8203;/.test(article)) fail('标题锚点带有零宽空格，启动器会显示多余的链接')
  for (const [, cls] of article.matchAll(/<div class="([^"]*\bcustom-block\b[^"]*)"/g)) {
    if (!/\bcallout\b/.test(cls)) fail(`提示框缺少 callout 类：${cls}`)
  }
  for (const [, id] of article.matchAll(/<h[1-6] id="([^"]*)"/g)) {
    if (!/^[\w-]+$/.test(id)) fail(`标题要显式写锚点，例如 {#sec-1}：${decodeURIComponent(id)}`)
  }

  for (const [, raw] of html.matchAll(/\s(?:href|src)="([^"]*)"/g)) {
    const url = new URL(raw.replaceAll('&amp;', '&'), `http://site/docs/${page}`)
    if (url.host !== 'site') continue
    let file = resolve(site, `.${decodeURIComponent(url.pathname)}`)
    if (url.pathname.endsWith('/')) file = resolve(file, 'index.html')
    if (!existsSync(file)) fail(`链接的文件不存在：${raw}`)
    else if (url.hash && file.endsWith('.html') && !idsOf(read(file)).has(decodeURIComponent(url.hash.slice(1)))) {
      fail(`锚点不存在：${raw}`)
    }
  }
}

if (errors.length) {
  console.error(errors.join('\n'))
  process.exit(1)
}
console.log(`检查通过，共 ${pages.length} 页`)
