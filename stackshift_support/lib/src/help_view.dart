import 'dart:async';
import 'package:flutter/material.dart';
import 'client.dart';
import 'copy.dart';
import 'models.dart';
import 'support_icon.dart';
import 'theme.dart';
import 'ui.dart';

class SupportHelpView extends StatefulWidget {
  const SupportHelpView({
    super.key,
    required this.client,
    required this.copy,
    this.autofocus = false,
  });
  final StackshiftSupportClient client;
  final SupportCopy copy;
  final bool autofocus;
  @override
  State<SupportHelpView> createState() => _SupportHelpViewState();
}

class _SupportHelpViewState extends State<SupportHelpView> {
  final _query = TextEditingController();
  Timer? _debounce;
  List<SupportHelpArticle>? _results;
  bool _loading = false, _failed = false;
  int _request = 0;

  void _changed(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _search);
  }

  Future<void> _search() async {
    _debounce?.cancel();
    final query = _query.text.trim();
    final request = ++_request;
    if (query.isEmpty) {
      setState(() {
        _results = null;
        _loading = false;
        _failed = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final results = await widget.client.searchHelp(query);
      if (mounted && request == _request) setState(() => _results = results);
    } catch (_) {
      if (mounted && request == _request) setState(() => _failed = true);
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  void _open(SupportHelpArticle article) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _SupportArticleSheet(
      client: widget.client,
      copy: widget.copy,
      article: article,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = SupportPalette.of(context), copy = widget.copy;
    final results = _results;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            controller: _query,
            autofocus: widget.autofocus,
            textInputAction: TextInputAction.search,
            onChanged: _changed,
            onSubmitted: (_) => _search(),
            style: SupportType.body.copyWith(color: p.fg),
            decoration: InputDecoration(
              hintText: copy.t(SupportText.searchHelp),
              prefixIcon: Center(
                widthFactor: 1,
                child: Padding(
                  padding: const EdgeInsets.only(left: 14, right: 10),
                  child: SupportIcon(
                    SupportIconGlyph.search,
                    size: 18,
                    color: p.muted,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_loading) const LinearProgressIndicator(),
        Expanded(
          child: _failed
              ? Center(
                  child: SupportFeedback(
                    text: copy.t(SupportText.loadError),
                    action: copy.t(SupportText.retry),
                    onAction: _search,
                  ),
                )
              : results == null || results.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      copy.t(
                        results == null
                            ? SupportText.helpHint
                            : SupportText.helpNoResults,
                      ),
                      textAlign: TextAlign.center,
                      style: SupportType.label.copyWith(color: p.muted),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  itemCount: results.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: 1, indent: 16, color: p.line),
                  itemBuilder: (_, index) {
                    final article = results[index];
                    final detail = article.summary.isNotEmpty
                        ? article.summary
                        : article.snippet;
                    return InkWell(
                      onTap: () => _open(article),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 56),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            SupportIcon(
                              SupportIconGlyph.file,
                              size: 20,
                              color: p.muted,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    article.title,
                                    style: SupportType.label.copyWith(
                                      color: p.fg,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  if (detail.isNotEmpty)
                                    Text(
                                      detail,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: SupportType.meta.copyWith(
                                        color: p.muted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            SupportIcon(
                              SupportIconGlyph.chevronRight,
                              size: 16,
                              color: p.muted,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }
}

class _SupportArticleSheet extends StatefulWidget {
  const _SupportArticleSheet({
    required this.client,
    required this.copy,
    required this.article,
  });
  final StackshiftSupportClient client;
  final SupportCopy copy;
  final SupportHelpArticle article;
  @override
  State<_SupportArticleSheet> createState() => _SupportArticleSheetState();
}

class _SupportArticleSheetState extends State<_SupportArticleSheet> {
  late Future<SupportHelpArticleDetail> _detail = widget.client.helpArticle(
    widget.article,
  );

  @override
  Widget build(BuildContext context) {
    final p = SupportPalette.of(context), copy = widget.copy;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 1,
      builder: (context, scroll) => FutureBuilder<SupportHelpArticleDetail>(
        future: _detail,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: SupportFeedback(
                text: copy.t(SupportText.loadError),
                action: copy.t(SupportText.retry),
                onAction: () => setState(
                  () => _detail = widget.client.helpArticle(widget.article),
                ),
              ),
            );
          }
          final detail = snapshot.data;
          return ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              Text(
                detail?.title ?? widget.article.title,
                style: SupportType.title.copyWith(color: p.fg, fontSize: 20),
              ),
              if ((detail?.summary ?? widget.article.summary).isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  detail?.summary ?? widget.article.summary,
                  style: SupportType.label.copyWith(color: p.muted),
                ),
              ],
              const SizedBox(height: 16),
              if (detail == null)
                const LinearProgressIndicator()
              else
                SelectableText(
                  detail.body,
                  style: SupportType.body.copyWith(color: p.fg2),
                ),
            ],
          );
        },
      ),
    );
  }
}
