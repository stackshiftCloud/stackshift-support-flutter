import 'copy.dart';

enum SupportCaseText {
  title(
    en: 'Resolution progress',
    fr: 'Suivi de résolution',
    pcm: 'How your request dey go',
  ),
  active(
    en: 'Working on your request',
    fr: 'Traitement de votre demande',
    pcm: 'We dey work on your request',
  ),
  waitingForCustomer(
    en: 'Waiting for your reply',
    fr: 'En attente de votre réponse',
    pcm: 'We dey wait for your reply',
  ),
  waitingForApproval(
    en: 'Waiting for approval',
    fr: 'En attente d’approbation',
    pcm: 'We dey wait for approval',
  ),
  waitingForExternalResult(
    en: 'Checking the result',
    fr: 'Vérification du résultat',
    pcm: 'We dey check the result',
  ),
  humanOwned(
    en: 'With the support team',
    fr: 'Transmis à l’équipe',
    pcm: 'Support team dey handle am',
  ),
  completed(
    en: 'Resolution verified',
    fr: 'Résolution vérifiée',
    pcm: 'We don confirm say e don work',
  ),
  failed(
    en: 'Needs attention',
    fr: 'Intervention nécessaire',
    pcm: 'Our team need to check am',
  ),
  cancelled(en: 'Cancelled', fr: 'Annulée', pcm: 'We don cancel am'),
  engineeringPreparing(
    en: 'Preparing an engineering investigation',
    fr: 'Préparation d’une investigation technique',
    pcm: 'Our engineers dey prepare to check am',
  ),
  engineeringEngineering(
    en: 'Engineering investigation in progress',
    fr: 'Investigation technique en cours',
    pcm: 'Our engineers dey check am',
  ),
  engineeringWaitingDeployment(
    en: 'Fix awaiting release and verification',
    fr: 'Correction en attente de livraison et de vérification',
    pcm: 'The fix dey wait to go live, then we go confirm am',
  ),
  engineeringVerified(
    en: 'Released fix verified',
    fr: 'Correction livrée et vérifiée',
    pcm: 'The fix don go live and we don confirm am',
  ),
  engineeringFailed(
    en: 'Engineering investigation needs attention',
    fr: 'L’investigation technique nécessite une intervention',
    pcm: 'Our engineers need to look into am again',
  ),
  engineeringCancelled(
    en: 'Engineering investigation cancelled',
    fr: 'Investigation technique annulée',
    pcm: 'We don stop the engineering check',
  ),
  confirm(
    en: 'Confirm this action',
    fr: 'Confirmer cette action',
    pcm: 'Confirm am',
  ),
  pending(en: 'Confirming…', fr: 'Confirmation…', pcm: 'E dey confirm…'),
  confirmed(
    en: 'Confirmed. We are still checking the result.',
    fr: 'Confirmé. Le résultat est encore en cours de vérification.',
    pcm: 'E don confirm. We still dey check the result.',
  ),
  error(
    en: 'Could not update progress. Reload before confirming.',
    fr: 'Impossible d’actualiser le suivi. Rechargez avant de confirmer.',
    pcm: 'We no fit update progress. Load am again before you confirm.',
  ),
  reload(en: 'Reload progress', fr: 'Recharger le suivi', pcm: 'Load am again'),
  expires(en: 'Expires', fr: 'Expire le', pcm: 'E go expire'),
  expired(
    en: 'This confirmation expired. Reload progress.',
    fr: 'Cette confirmation a expiré. Rechargez le suivi.',
    pcm: 'This confirmation don expire. Load am again.',
  );

  const SupportCaseText({
    required this.en,
    required this.fr,
    required this.pcm,
  });
  final String en, fr, pcm;
}

class SupportCaseCopy {
  SupportCaseCopy(String? language) : language = supportLanguage(language);
  final String language;
  String text(SupportCaseText key) =>
      supportPick(language, key.en, key.fr, key.pcm);
  String state(String value) => text(switch (value) {
    'waiting_for_customer' => SupportCaseText.waitingForCustomer,
    'waiting_for_approval' => SupportCaseText.waitingForApproval,
    'waiting_for_external_result' => SupportCaseText.waitingForExternalResult,
    'human_owned' => SupportCaseText.humanOwned,
    'completed' => SupportCaseText.completed,
    'failed' => SupportCaseText.failed,
    'cancelled' => SupportCaseText.cancelled,
    _ => SupportCaseText.active,
  });
  String? engineering(String? value) => switch (value) {
    'preparing' => text(SupportCaseText.engineeringPreparing),
    'engineering' => text(SupportCaseText.engineeringEngineering),
    'waiting_deployment' => text(SupportCaseText.engineeringWaitingDeployment),
    'verified' => text(SupportCaseText.engineeringVerified),
    'failed' => text(SupportCaseText.engineeringFailed),
    'cancelled' => text(SupportCaseText.engineeringCancelled),
    _ => null,
  };
}
