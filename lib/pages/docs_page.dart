import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../core/docs.dart';
import '../l10n/l10n.dart';

/// 工具页的「使用文档」：从官网抓取文档并在启动器内重排显示，断网时使用缓存。
class DocsPage extends StatefulWidget {
  const DocsPage({super.key});

  @override
  State<DocsPage> createState() => _DocsPageState();
}

class _DocsPageState extends State<DocsPage> {
  String _pageId = docPages.first.id;
  late Future<String> _future = loadDocMarkdown(_pageId);

  List<({String id, String title})> _pages(bool aiEnabled) => [
    for (final p in docPages)
      if (aiEnabled || p.id != 'ai') p,
  ];

  void _select(String id) {
    if (id == _pageId) return;
    setState(() {
      _pageId = id;
      _future = loadDocMarkdown(id);
    });
  }

  void _reload() => setState(() => _future = loadDocMarkdown(_pageId));

  void _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  void _onLink(String? href, List<({String id, String title})> pages) {
    if (href == null || href.isEmpty || href.startsWith('#')) return;
    if (href.startsWith('http://') || href.startsWith('https://')) return _open(href);
    // 指向官网首页等站外页面
    if (href.startsWith('../')) return _open('https://pixelworld.paperzhu.com/${href.substring(3)}');
    final path = href.split('#').first;
    final name = path.split('/').last;
    if (name.endsWith('.html')) {
      final id = name.substring(0, name.length - 5);
      if (pages.any((p) => p.id == id)) return _select(id);
    }
    // 其余的相对链接按文档页面地址解析后交给浏览器
    _open(Uri.parse(docPageUrl(_pageId)).resolve(href).toString());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pages = _pages(AppScope.of(context).ai.enabled);
    var index = pages.indexWhere((p) => p.id == _pageId);
    if (index < 0) {
      index = 0;
      _pageId = pages.first.id;
      _future = loadDocMarkdown(_pageId);
    }
    final page = pages[index];
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!wide)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: DropdownButton<String>(
                  // 鼠标选完后不保留焦点高亮（否则会留一块灰底）
                  focusColor: Colors.transparent,
                  value: page.id,
                  isExpanded: true,
                  items: [for (final p in pages) DropdownMenuItem(value: p.id, child: Text(p.title))],
                  onChanged: (id) {
                    if (id != null) _select(id);
                  },
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(page.title, style: theme.textTheme.titleMedium),
                        Text(
                          context.l10n.docsFromPixelworldZhuzhiSite,
                          style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: context.l10n.docsOpenBrowser,
                    onPressed: () => _open(docPageUrl(page.id)),
                    icon: const Icon(Icons.open_in_new),
                  ),
                  IconButton(
                    tooltip: context.l10n.fileViewerRefresh,
                    onPressed: _reload,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(child: _buildBody(theme, pages)),
          ],
        );
        if (!wide) return content;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 208,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 16),
                children: [
                  for (final p in pages)
                    ListTile(
                      dense: true,
                      selected: p.id == page.id,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                      title: Text(p.title),
                      onTap: () => _select(p.id),
                    ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: content),
          ],
        );
      },
    );
  }

  Widget _buildBody(ThemeData theme, List<({String id, String title})> pages) {
    final scheme = theme.colorScheme;
    return FutureBuilder<String>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.cloud_off_outlined, size: 40, color: scheme.onSurfaceVariant),
                  const SizedBox(height: 12),
                  Text(
                    '${snap.error}',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.error),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton.tonal(onPressed: _reload, child: Text(context.l10n.deviceLoginDialogRetry)),
                      TextButton(
                        onPressed: () => _open(docPageUrl(_pageId)),
                        child: Text(context.l10n.docsOpenBrowser),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        return SelectionArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 24, 32),
            child: MarkdownBody(
              data: snap.data!,
              onTapLink: (_, href, _) => _onLink(href, pages),
              // 换页或刷新后重新读取图片
              imageBuilder: (uri, _, alt) =>
                  DocImage(key: ValueKey((_future, uri)), name: docImageName('$uri'), alt: alt ?? ''),
              styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
                h1: theme.textTheme.headlineSmall,
                h2: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w500),
                h3: theme.textTheme.titleMedium,
                p: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
                listBullet: theme.textTheme.bodyMedium,
                a: TextStyle(color: scheme.primary),
                code: TextStyle(
                  fontFamily: 'Consolas',
                  fontFamilyFallback: const ['Cascadia Mono', 'Menlo', 'monospace', 'Microsoft YaHei UI'],
                  fontSize: 13,
                  backgroundColor: scheme.surfaceContainerHigh,
                ),
                codeblockDecoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(8),
                ),
                blockquoteDecoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                tableBorder: TableBorder.all(color: scheme.outlineVariant),
                tableCellsPadding: const EdgeInsets.all(8),
                tableHead: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 文档里的图片（目前只有二维码）；加载不了时写出替代文字
class DocImage extends StatefulWidget {
  const DocImage({super.key, required this.name, required this.alt});

  /// 见 [docImageName]
  final String? name;

  /// 没有替代文字的是装饰图片，不显示
  final String alt;

  @override
  State<DocImage> createState() => _DocImageState();
}

class _DocImageState extends State<DocImage> {
  static const _size = 220.0;

  late final Future<String>? _svg = widget.name == null || widget.alt.isEmpty ? null : loadDocImage(widget.name!);

  @override
  Widget build(BuildContext context) {
    if (widget.alt.isEmpty) return const SizedBox.shrink();
    return FutureBuilder<String>(
      future: _svg,
      builder: (context, snap) {
        if (_svg == null || snap.hasError) return Text(widget.alt);
        if (!snap.hasData) return const SizedBox.square(dimension: _size);
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SvgPicture.string(
            snap.data!,
            width: _size,
            height: _size,
            semanticsLabel: widget.alt,
            errorBuilder: (_, _, _) => Text(widget.alt),
          ),
        );
      },
    );
  }
}
