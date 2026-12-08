import 'package:flutter/widgets.dart';

enum SupportText {
  support(en: 'Support', fr: 'Assistance', pcm: 'Support'),
  conversations(
    en: 'Conversations',
    fr: 'Vos conversations',
    pcm: 'Your chats',
  ),
  newConversation(
    en: 'New conversation',
    fr: 'Nouvelle conversation',
    pcm: 'New chat',
  ),
  empty(
    en: 'No conversations yet.',
    fr: 'Aucune conversation pour le moment.',
    pcm: 'You never start any chat.',
  ),
  unread(en: 'unread', fr: 'non lus', pcm: 'never read'),
  loadMore(en: 'Load more', fr: 'Charger la suite', pcm: 'Show more'),
  loadError(
    en: 'Unable to refresh. Check your connection and try again.',
    fr: 'Actualisation impossible. Vérifiez votre connexion et réessayez.',
    pcm: 'We no fit refresh. Check your connection and try am again.',
  ),
  refresh(en: 'Refresh', fr: 'Actualiser', pcm: 'Refresh'),
  back(en: 'Back', fr: 'Retour', pcm: 'Go back'),
  stateOpen(en: 'Open', fr: 'Ouverte', pcm: 'E dey open'),
  statePending(en: 'Pending', fr: 'En attente', pcm: 'E dey wait'),
  stateSnoozed(en: 'Snoozed', fr: 'Reportée', pcm: 'E dey pause'),
  stateResolved(en: 'Resolved', fr: 'Résolue', pcm: 'E don resolve'),
  loading(en: 'Loading…', fr: 'Chargement…', pcm: 'E dey load…'),
  retry(en: 'Try again', fr: 'Réessayer', pcm: 'Try am again'),
  welcome(
    en: 'Ask us anything, or share your feedback.',
    fr: 'Posez-nous vos questions ou partagez vos retours.',
    pcm: 'Ask us anything, or tell us wetin you think.',
  ),
  noMessages(
    en: 'No messages yet.',
    fr: 'Aucun message pour le moment.',
    pcm: 'No message dey here yet.',
  ),
  older(
    en: 'Load older messages',
    fr: 'Charger les messages précédents',
    pcm: 'Show old messages',
  ),
  latest(
    en: 'Latest messages',
    fr: 'Derniers messages',
    pcm: 'Go to new messages',
  ),
  team(en: 'Support team', fr: 'Équipe d’assistance', pcm: 'Support team'),
  ai(en: 'AI assistant', fr: 'Assistant IA', pcm: 'AI assistant'),
  system(en: 'System', fr: 'Système', pcm: 'System'),
  removed(
    en: 'Message removed',
    fr: 'Message supprimé',
    pcm: 'This message don comot',
  ),
  resolved(
    en: 'This conversation is resolved. Replying will reopen it.',
    fr: 'Cette conversation est résolue. Votre réponse la rouvrira.',
    pcm: 'This chat don resolve. If you reply, e go open again.',
  ),
  readError(
    en: 'Read status could not be saved.',
    fr: 'Impossible d’enregistrer le statut de lecture.',
    pcm: 'We no fit save read status.',
  ),
  message(en: 'Message', fr: 'Message', pcm: 'Message'),
  send(en: 'Send', fr: 'Envoyer', pcm: 'Send'),
  sending(en: 'Sending…', fr: 'Envoi…', pcm: 'E dey send…'),
  retryOriginal(
    en: 'Retry original message',
    fr: 'Réessayer le message initial',
    pcm: 'Send the first message again',
  ),
  failed(
    en: 'Message not confirmed. Retry sends the original message and keeps your newer draft.',
    fr: 'Message non confirmé. Réessayer renvoie le message initial et conserve votre nouveau brouillon.',
    pcm:
        'We never confirm this message. If you try am again, e go send the first message again, and your new draft go still dey.',
  ),
  pendingMessage(
    en: 'Message awaiting confirmation',
    fr: 'Message en attente de confirmation',
    pcm: 'This message never confirm',
  ),
  tooLong(
    en: 'Message exceeds the 16 KB limit.',
    fr: 'Le message dépasse la limite de 16 Ko.',
    pcm: 'This message don pass the 16 KB limit.',
  ),
  attach(en: 'Attach file', fr: 'Joindre un fichier', pcm: 'Add file'),
  remove(en: 'Remove file', fr: 'Retirer le fichier', pcm: 'Comot file'),
  download(en: 'Download', fr: 'Télécharger', pcm: 'Download am'),
  fileLimit(
    en: 'Up to 5 files, 10 MB each: images, PDF, text or video.',
    fr: '5 fichiers maximum, 10 Mo chacun : images, PDF, texte ou vidéo.',
    pcm: 'You fit add 5 files, 10 MB each: image, PDF, text or video.',
  ),
  uploading(en: 'Uploading', fr: 'Téléversement', pcm: 'E dey upload'),
  scanning(
    en: 'Checking file',
    fr: 'Vérification du fichier',
    pcm: 'We dey check the file',
  ),
  ready(en: 'Ready', fr: 'Prêt', pcm: 'E don ready'),
  rejected(
    en: 'File rejected. Remove it and choose another.',
    fr: 'Fichier rejeté. Retirez-le et choisissez-en un autre.',
    pcm: 'We no fit accept this file. Remove am and choose another one.',
  ),
  fileError(
    en: 'File could not be uploaded or saved. Try again.',
    fr: 'Impossible de transférer ou d’enregistrer le fichier. Réessayez.',
    pcm: 'We no fit upload or save this file. Try am again.',
  ),
  expired(
    en: 'Your session has expired. Sign in again in the app.',
    fr: 'Votre session a expiré. Reconnectez-vous dans l’application.',
    pcm: 'Your session don expire. Sign in again for the app.',
  ),
  unavailable(
    en: 'This conversation is unavailable. Go back and choose another conversation.',
    fr: 'Cette conversation est indisponible. Revenez et choisissez une autre conversation.',
    pcm: 'This chat no dey available. Go back and choose another chat.',
  ),
  invalid(
    en: 'Message not sent. Check your message and try again.',
    fr: 'Message non envoyé. Vérifiez votre message et réessayez.',
    pcm: 'We no fit send this message. Check am, then try am again.',
  ),
  home(en: 'Home', fr: 'Accueil', pcm: 'Home'),
  messages(en: 'Messages', fr: 'Messages', pcm: 'Messages'),
  help(en: 'Help', fr: 'Aide', pcm: 'Help'),
  hiName(en: 'Hi {name}', fr: 'Bonjour {name}', pcm: 'How far {name}'),
  hiThere(en: 'Hi there', fr: 'Bonjour', pcm: 'How far'),
  lead(
    en: 'Ask anything. You get an answer right away.',
    fr: 'Posez votre question. Vous obtenez une réponse tout de suite.',
    pcm: 'Ask anything. You go get answer sharp sharp.',
  ),
  whoIsHere(en: 'Who is here', fr: 'Qui est là', pcm: 'Who dey here'),
  aiDetail(
    en: 'Checks your account and answers now',
    fr: 'Vérifie votre compte et répond maintenant',
    pcm: 'E dey check your account and answer now now',
  ),
  now(en: 'Now', fr: 'Maintenant', pcm: 'Now'),
  teamAway(
    en: 'Leave a message and we’ll reply when we’re back.',
    fr: 'Laissez un message, nous répondrons à notre retour.',
    pcm: 'Leave message, we go reply when we come back.',
  ),
  askQuestion(
    en: 'Ask a question',
    fr: 'Poser une question',
    pcm: 'Ask question',
  ),
  sendQuestion(
    en: 'Send question',
    fr: 'Envoyer la question',
    pcm: 'Send question',
  ),
  continueLabel(en: 'Continue', fr: 'Reprendre', pcm: 'Continue'),
  quickQuestions(
    en: 'Quick questions',
    fr: 'Questions rapides',
    pcm: 'Quick questions',
  ),
  searchHelp(en: 'Search help', fr: 'Rechercher dans l’aide', pcm: 'Find help'),
  helpHint(
    en: 'Search our articles for an answer.',
    fr: 'Cherchez une réponse dans nos articles.',
    pcm: 'Find answer for our articles.',
  ),
  helpNoResults(
    en: 'No articles match your search.',
    fr: 'Aucun article ne correspond à votre recherche.',
    pcm: 'No article match wetin you search.',
  ),
  waitingForTeam(
    en: 'Waiting for the team',
    fr: 'En attente de l’équipe',
    pcm: 'E dey wait for the team',
  ),
  answeredByAi(
    en: 'Answered by AI',
    fr: 'Réponse de l’IA',
    pcm: 'AI don answer',
  ),
  youSaid(en: 'You: {text}', fr: 'Vous : {text}', pcm: 'You: {text}'),
  noConversations(
    en: 'No conversations yet',
    fr: 'Aucune conversation pour l’instant',
    pcm: 'No chat yet',
  ),
  noConversationsHint(
    en: 'Ask a question and get an answer right away.',
    fr: 'Posez une question et obtenez une réponse tout de suite.',
    pcm: 'Ask question and get answer sharp sharp.',
  ),
  loadFailed(
    en: 'Couldn’t load your messages',
    fr: 'Impossible de charger vos messages',
    pcm: 'We no fit load your messages',
  ),
  loadFailedHint(
    en: 'Check your connection and try again.',
    fr: 'Vérifiez votre connexion et réessayez.',
    pcm: 'Check your connection, then try am again.',
  ),
  aiAnswersNow(
    en: 'AI answers now',
    fr: 'L’IA répond maintenant',
    pcm: 'AI dey answer now',
  ),
  checkedAccount(
    en: 'Checked your account',
    fr: 'Votre compte a été vérifié',
    pcm: 'We don check your account',
  ),
  oneCheck(en: '1 check', fr: '1 vérification', pcm: '1 check'),
  checks(
    en: '{count} checks',
    fr: '{count} vérifications',
    pcm: '{count} checks',
  ),
  handedOver(
    en: 'Handed to the team',
    fr: 'Transmis à l’équipe',
    pcm: 'We don hand am to the team',
  ),
  handoverFindings(
    en: 'Sent to the team with what the AI found',
    fr: 'Envoyé à l’équipe avec ce que l’IA a trouvé',
    pcm: 'We don send wetin the AI find to the team',
  ),
  waitingFallback(
    en: 'A person will reply here soon',
    fr: 'Une personne vous répondra ici bientôt',
    pcm: 'Person go reply you here soon',
  ),
  waitingDetail(
    en: 'The AI keeps helping while you wait.',
    fr: 'L’IA continue de vous aider pendant l’attente.',
    pcm: 'The AI go still dey help you as you dey wait.',
  ),
  offline(
    en: 'You’re offline. Messages send when you’re back.',
    fr: 'Vous êtes hors ligne. Vos messages partiront à votre retour.',
    pcm: 'You no dey online. Your messages go send when you come back.',
  ),
  waitingToSend(
    en: 'Waiting to send',
    fr: 'En attente d’envoi',
    pcm: 'E dey wait to send',
  ),
  today(en: 'Today', fr: 'Aujourd’hui', pcm: 'Today'),
  yesterday(en: 'Yesterday', fr: 'Hier', pcm: 'Yesterday'),
  close(en: 'Close', fr: 'Fermer', pcm: 'Close'),
  openSupport(
    en: 'Open support',
    fr: 'Ouvrir l’assistance',
    pcm: 'Open support',
  ),
  profileTitle(
    en: 'Where should we reply if you leave?',
    fr: 'Où vous répondre si vous partez ?',
    pcm: 'Where we go reply you if you comot?',
  ),
  profileBody(
    en: 'We email you when the team answers.',
    fr: 'Nous vous écrivons par e-mail quand l’équipe répond.',
    pcm: 'We go email you when the team answer.',
  ),
  email(en: 'Email', fr: 'E-mail', pcm: 'Email'),
  save(en: 'Save', fr: 'Enregistrer', pcm: 'Save'),
  notNow(en: 'Not now', fr: 'Plus tard', pcm: 'No be now'),
  profileSaved(
    en: 'Saved. We email you when the team answers.',
    fr: 'Enregistré. Nous vous écrivons quand l’équipe répond.',
    pcm: 'We don save am. We go email you when the team answer.',
  ),
  profileInvalid(
    en: 'Check your email, then try again.',
    fr: 'Vérifiez votre e-mail, puis réessayez.',
    pcm: 'Check your email well, then try am again.',
  ),
  profileFailed(
    en: 'Your details were not saved. Try again.',
    fr: 'Vos coordonnées n’ont pas été enregistrées. Réessayez.',
    pcm: 'We no fit save your details. Try am again.',
  ),
  thatFixedIt(en: 'That fixed it', fr: 'C’est réglé', pcm: 'E don work'),
  talkToPerson(
    en: 'Talk to a person',
    fr: 'Parler à une personne',
    pcm: 'I wan talk to person',
  ),
  teamInAbout(
    en: 'team in about {n} min',
    fr: 'équipe dans environ {n} min',
    pcm: 'team go reply in about {n} min',
  ),
  teamInAboutStart(
    en: 'Team in about {n} min',
    fr: 'Équipe dans environ {n} min',
    pcm: 'Team go reply in about {n} min',
  ),
  aboutMinutes(en: 'about {n} min', fr: 'environ {n} min', pcm: 'like {n} min'),
  minutesShort(en: '{n} min', fr: '{n} min', pcm: '{n} min'),
  justNow(en: 'now', fr: 'maintenant', pcm: 'now now'),
  aiSaid(en: 'AI: {text}', fr: 'IA : {text}', pcm: 'AI: {text}'),
  nameSaid(en: '{name}: {text}', fr: '{name} : {text}', pcm: '{name}: {text}'),
  cancel(en: 'Cancel', fr: 'Annuler', pcm: 'Cancel'),
  more(en: 'More', fr: 'Plus', pcm: 'More'),
  reload(en: 'Reload', fr: 'Recharger', pcm: 'Load am again'),
  recordVoiceNote(
    en: 'Record a voice note',
    fr: 'Enregistrer un message vocal',
    pcm: 'Record voice note',
  ),
  cancelRecording(
    en: 'Cancel recording',
    fr: 'Annuler l’enregistrement',
    pcm: 'Cancel recording',
  ),
  sendVoiceNote(
    en: 'Send voice note',
    fr: 'Envoyer le message vocal',
    pcm: 'Send voice note',
  ),
  sendingVoiceNote(
    en: 'Sending voice note…',
    fr: 'Envoi du message vocal…',
    pcm: 'Voice note dey send…',
  ),
  voiceNoteFailed(
    en: 'Could not send the voice note. Please try again.',
    fr: 'Impossible d’envoyer le message vocal. Réessayez.',
    pcm: 'Voice note no send. Try am again.',
  ),
  playVoiceNote(
    en: 'Play voice note',
    fr: 'Écouter le message vocal',
    pcm: 'Play voice note',
  ),
  pauseVoiceNote(
    en: 'Pause voice note',
    fr: 'Mettre en pause le message vocal',
    pcm: 'Pause voice note',
  ),
  voiceNotePosition(
    en: 'Playback position',
    fr: 'Position de lecture',
    pcm: 'Where e dey play reach',
  ),
  voiceNoteValue(
    en: '{elapsed} of {total}',
    fr: '{elapsed} sur {total}',
    pcm: '{elapsed} from {total}',
  ),
  poweredBy(
    en: 'Powered by StackShift',
    fr: 'Powered by StackShift',
    pcm: 'Powered by StackShift',
  );

  const SupportText({required this.en, required this.fr, required this.pcm});
  final String en, fr, pcm;
}

String supportLanguage(String? tag) {
  final primary = (tag ?? '').trim().toLowerCase().split(RegExp('[-_]')).first;
  return primary == 'fr' || primary == 'pcm' ? primary : 'en';
}

String supportPick(String language, String en, String fr, String pcm) =>
    switch (language) {
      'fr' => fr,
      'pcm' => pcm,
      _ => en,
    };

class SupportCopy {
  SupportCopy(String? language) : language = supportLanguage(language);
  final String language;
  factory SupportCopy.of(BuildContext context, String? language) =>
      SupportCopy(language ?? Localizations.localeOf(context).toLanguageTag());
  String t(SupportText key) => supportPick(language, key.en, key.fr, key.pcm);
  String format(SupportText key, String name, String value) =>
      t(key).replaceAll('{$name}', value);
}

const _weekdaysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _weekdaysFr = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'];
const _monthsEn = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const _monthsFr = [
  'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin',
  'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
];

String supportWeekdayShort(String language, int weekday) =>
    (language == 'fr' ? _weekdaysFr : _weekdaysEn)[(weekday - 1) % 7];

String supportMonthShort(String language, int month) =>
    (language == 'fr' ? _monthsFr : _monthsEn)[(month - 1) % 12];
