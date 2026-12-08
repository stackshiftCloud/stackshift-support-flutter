import 'package:flutter/material.dart';
import 'case_copy.dart';
import 'conversation_controller.dart';
import 'ui.dart';

class SupportCaseView extends StatelessWidget {
  const SupportCaseView({
    super.key,
    required this.controller,
    required this.language,
  });
  final SupportConversationController controller;
  final String language;
  @override
  Widget build(BuildContext context) {
    final c = controller, record = controller.caseStatus?.currentCase;
    if (record == null && !c.caseError && !c.caseLoading)
      return const SizedBox.shrink();
    final copy = SupportCaseCopy(language), theme = Theme.of(context);
    final material = MaterialLocalizations.of(context);
    String date(DateTime value) =>
        '${material.formatMediumDate(value.toLocal())} ${material.formatTimeOfDay(TimeOfDay.fromDateTime(value.toLocal()))}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: SupportSpacing.gap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            copy.text(SupportCaseText.title),
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: SupportSpacing.page),
          if (c.caseLoading) const LinearProgressIndicator(),
          if (record != null) ...[
            Text(copy.state(record.state), style: theme.textTheme.bodyLarge),
            if (copy.engineering(record.engineeringStatus) case final status?)
              Text(status, style: theme.textTheme.bodyLarge),
            for (final question in record.questions)
              Padding(
                padding: const EdgeInsets.only(top: SupportSpacing.gap),
                child: Text(
                  question.prompt[language] ?? question.prompt['en'] ?? '',
                  style: theme.textTheme.bodyLarge,
                ),
              ),
          ],
          if (c.caseConfirmed)
            SupportFeedback(text: copy.text(SupportCaseText.confirmed)),
          if (c.caseError ||
              (c.caseStatus?.confirmations.any((r) => r.expired) ?? false))
            SupportFeedback(
              text: copy.text(
                c.caseError ? SupportCaseText.error : SupportCaseText.expired,
              ),
              action: copy.text(SupportCaseText.reload),
              onAction: c.refreshCase,
            ),
          for (final receipt in c.caseStatus?.confirmations ?? [])
            Padding(
              padding: const EdgeInsets.only(top: SupportSpacing.page),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText(
                    receipt.operation,
                    style: theme.textTheme.titleMedium,
                  ),
                  for (final name in (receipt.arguments.keys.toList()..sort()))
                    Padding(
                      padding: const EdgeInsets.only(top: SupportSpacing.gap),
                      child: SelectableText(
                        '$name: ${receipt.arguments[name]}',
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                  const SizedBox(height: SupportSpacing.gap),
                  Text(
                    '${copy.text(SupportCaseText.expires)}: ${date(receipt.expiresAt)}',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (receipt.expired) Text(copy.text(SupportCaseText.expired)),
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: SupportSpacing.target,
                    ),
                    child: FilledButton(
                      onPressed:
                          c.casePending != null ||
                              c.caseError ||
                              c.caseLoading ||
                              receipt.expired
                          ? null
                          : () => c.confirmCase(receipt),
                      child: Text(
                        copy.text(
                          c.casePending == receipt.receiptId
                              ? SupportCaseText.pending
                              : SupportCaseText.confirm,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
