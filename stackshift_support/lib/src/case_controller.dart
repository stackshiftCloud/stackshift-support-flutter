part of 'conversation_controller.dart';

extension SupportCaseController on SupportConversationController {
  Future<void> refreshCase() async {
    if (_disposed ||
        _id == null ||
        !client.isAuthenticated ||
        casePending != null)
      return;
    final epoch = client.generation, revision = _caseRevision;
    caseLoading = true;
    _emit();
    try {
      final value = await client.caseStatus(_id!);
      if (!_current(epoch) || revision != _caseRevision) return;
      caseStatus = value;
      caseError = false;
    } catch (error) {
      if (_current(epoch) && revision == _caseRevision) {
        caseError = true;
        if (error is SupportRequestException &&
            [403, 404].contains(error.statusCode))
          caseStatus = null;
      }
    } finally {
      if (_current(epoch) && revision == _caseRevision) {
        caseLoading = false;
        _emit();
      }
    }
  }

  Future<void> confirmCase(SupportCaseConfirmation receipt) async {
    if (_disposed ||
        _id == null ||
        !client.isAuthenticated ||
        casePending != null ||
        caseError ||
        receipt.expired ||
        !(caseStatus?.confirmations.any(
              (r) =>
                  r.receiptId == receipt.receiptId &&
                  r.revision == receipt.revision,
            ) ??
            false))
      return;
    final epoch = client.generation;
    _caseRevision++;
    casePending = receipt.receiptId;
    caseConfirmed = false;
    _emit();
    try {
      await client.confirmCaseAction(_id!, receipt.receiptId, receipt.revision);
      if (_current(epoch)) caseConfirmed = true;
    } catch (_) {
      if (_current(epoch)) caseError = true;
    } finally {
      if (_current(epoch)) {
        casePending = null;
        caseLoading = false;
        _emit();
      }
    }
    if (_current(epoch) && !caseError) await refreshCase();
  }
}
