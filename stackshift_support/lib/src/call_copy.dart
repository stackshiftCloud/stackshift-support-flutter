import 'dart:math' as math;

import 'copy.dart';

enum SupportCallText {
  startCall(en: 'Start a call', fr: 'Démarrer un appel', pcm: 'Start call'),
  returnToCall(
    en: 'Return to the call',
    fr: 'Revenir à l’appel',
    pcm: 'Go back to the call',
  ),
  callBrand(en: 'Call {brand}', fr: 'Appeler {brand}', pcm: 'Call {brand} now'),
  answeredByAi(
    en: '{brand}’s AI assistant answers first. It can bring in a person from the team at any point.',
    fr: 'L’assistant IA de {brand} répond d’abord. Il peut faire venir une personne de l’équipe à tout moment.',
    pcm:
        '{brand} AI assistant go answer first. E fit bring person from the team anytime.',
  ),
  answeredByTeam(
    en: 'You’ll be connected to the team. If everyone is busy after {seconds} s, we’ll offer to call you back.',
    fr: 'Vous serez mis en relation avec l’équipe. Si tout le monde est occupé après {seconds} s, nous vous proposerons de vous rappeler.',
    pcm:
        'We go connect you to the team. If everybody busy after {seconds} s, we go offer to call you back.',
  ),
  voiceOnly(
    en: 'Uses your microphone. Voice only, no camera.',
    fr: 'Utilise votre micro. Voix uniquement, sans caméra.',
    pcm: 'E go use your microphone. Na voice only, no camera.',
  ),
  notRecorded(
    en: 'Calls aren’t recorded',
    fr: 'Les appels ne sont pas enregistrés',
    pcm: 'We no dey record calls',
  ),
  recordedFor(
    en: 'This call is recorded and kept {days} days',
    fr: 'Cet appel est enregistré et conservé {days} jours',
    pcm: 'We go record this call and keep am {days} days',
  ),
  startVoiceCall(
    en: 'Start voice call',
    fr: 'Lancer l’appel vocal',
    pcm: 'Start voice call now',
  ),
  keepChatting(
    en: 'Keep chatting',
    fr: 'Continuer à écrire',
    pcm: 'Continue to chat',
  ),
  recordingTitle(
    en: 'This call is recorded',
    fr: 'Cet appel est enregistré',
    pcm: 'We go record this call',
  ),
  recordingBody(
    en: '{brand} records calls for quality. The recording is encrypted and kept {days} days. You’ll also hear this at the start of the call.',
    fr: '{brand} enregistre les appels pour la qualité. L’enregistrement est chiffré et conservé {days} jours. Vous l’entendrez aussi au début de l’appel.',
    pcm:
        '{brand} dey record calls to make service better. We lock the recording and keep am {days} days. You go still hear this when the call start.',
  ),
  chatInstead(
    en: 'Chat instead',
    fr: 'Discuter par écrit',
    pcm: 'Make we chat instead',
  ),
  continueCall(en: 'Continue', fr: 'Continuer', pcm: 'Carry go'),
  connecting(en: 'Connecting', fr: 'Connexion', pcm: 'E dey connect'),
  connectingTo(
    en: 'Connecting to {brand}',
    fr: 'Connexion à {brand}',
    pcm: 'We dey connect you to {brand}',
  ),
  audioOnly(
    en: 'Audio only to keep the call clear on slow networks.',
    fr: 'Audio uniquement pour un appel clair sur les réseaux lents.',
    pcm: 'Na audio only so the call go clear even if network slow.',
  ),
  yourMicrophone(en: 'Your microphone', fr: 'Votre micro', pcm: 'Your mic'),
  chooseMicrophone(
    en: 'Choose a microphone',
    fr: 'Choisir un micro',
    pcm: 'Choose microphone',
  ),
  change(en: 'Change', fr: 'Changer', pcm: 'Change am'),
  weCanHearYou(
    en: 'We can hear you',
    fr: 'Nous vous entendons',
    pcm: 'We dey hear you',
  ),
  micLevel(en: 'Microphone level', fr: 'Niveau du micro', pcm: 'Mic level'),
  mute(en: 'Mute microphone', fr: 'Couper le micro', pcm: 'Off your mic'),
  unmute(
    en: 'Unmute microphone',
    fr: 'Réactiver le micro',
    pcm: 'On your mic',
  ),
  cancelCall(en: 'Cancel call', fr: 'Annuler l’appel', pcm: 'Cancel the call'),
  endCall(en: 'End call', fr: 'Raccrocher', pcm: 'End the call'),
  shareScreen(
    en: 'Share screen',
    fr: 'Partager l’écran',
    pcm: 'Share your screen',
  ),
  stopSharing(
    en: 'Stop sharing',
    fr: 'Arrêter le partage',
    pcm: 'Stop to share',
  ),
  captionsOn(
    en: 'Captions on',
    fr: 'Sous-titres activés',
    pcm: 'Captions dey on',
  ),
  captionsOff(
    en: 'Captions off',
    fr: 'Sous-titres désactivés',
    pcm: 'Captions dey off',
  ),
  talkToPerson(
    en: 'Talk to a person',
    fr: 'Parler à une personne',
    pcm: 'I wan talk to person',
  ),
  typeInstead(
    en: 'Type instead',
    fr: 'Écrire plutôt',
    pcm: 'Make I type instead',
  ),
  minimise(
    en: 'Back to chat, the call keeps going',
    fr: 'Retour au chat, l’appel continue',
    pcm: 'Go back to chat, the call go still dey',
  ),
  backToChat(en: 'Back to chat', fr: 'Retour au chat', pcm: 'Go back to chat'),
  onCall(en: 'On a call', fr: 'En appel', pcm: 'Call dey go on'),
  onCallWith(
    en: 'On a call with {name}',
    fr: 'En appel avec {name}',
    pcm: 'You dey call with {name}',
  ),
  tapToOpen(
    en: 'tap to open the call',
    fr: 'touchez pour ouvrir l’appel',
    pcm: 'tap am to open the call',
  ),
  callInProgress(
    en: 'Call in progress',
    fr: 'Appel en cours',
    pcm: 'Call still dey go',
  ),
  aiAssistantOf(
    en: '{brand}’s AI assistant',
    fr: 'Assistant IA de {brand}',
    pcm: '{brand} AI assistant',
  ),
  aiBadge(en: 'AI', fr: 'IA', pcm: 'AI'),
  speaking(en: 'Speaking', fr: 'Parle', pcm: 'E dey talk'),
  liveTranscript(
    en: 'Live transcript',
    fr: 'Transcription en direct',
    pcm: 'Wetin una dey talk now',
  ),
  you(en: 'You', fr: 'Vous', pcm: 'You'),
  assistant(en: 'Assistant', fr: 'Assistant', pcm: 'Assistant'),
  teamOf(en: '{brand} team', fr: 'Équipe {brand}', pcm: '{brand} team'),
  bringingPerson(
    en: 'Bringing in a person',
    fr: 'Une personne arrive',
    pcm: 'We dey bring person come',
  ),
  bringingPersonBody(
    en: 'They can see everything you’ve said and what the assistant checked.',
    fr: 'Elle voit tout ce que vous avez dit et ce que l’assistant a vérifié.',
    pcm: 'Dem fit see everything you don talk and wetin the assistant check.',
  ),
  ringingAttempt(
    en: 'Ringing {attempt} of {max}',
    fr: 'Appel {attempt} sur {max}',
    pcm: 'E dey ring {attempt} of {max}',
  ),
  sharingTitle(
    en: 'You’re sharing your screen',
    fr: 'Vous partagez votre écran',
    pcm: 'You dey share your screen',
  ),
  sharingBody(
    en: 'The team sees your screen only. They can’t tap or type.',
    fr: 'L’équipe voit seulement votre écran. Elle ne peut ni toucher ni écrire.',
    pcm: 'The team fit only see your screen. Dem no fit tap or type.',
  ),
  reconnecting(en: 'Reconnecting', fr: 'Reconnexion', pcm: 'E dey connect again'),
  reconnectingTitle(
    en: 'Your network changed. Reconnecting',
    fr: 'Votre réseau a changé. Reconnexion',
    pcm: 'Your network don change. E dey connect again',
  ),
  reconnectMobileData(
    en: 'Your phone switched to mobile data',
    fr: 'Votre téléphone est passé aux données mobiles',
    pcm: 'Your phone don switch to mobile data',
  ),
  reconnectNetworkChanged(
    en: 'Your network changed',
    fr: 'Votre réseau a changé',
    pcm: 'Your network don change',
  ),
  reconnectLost(
    en: 'Connection lost',
    fr: 'Connexion perdue',
    pcm: 'Connection don cut',
  ),
  reconnectTrying(
    en: 'Trying for {seconds} more seconds',
    fr: 'Encore {seconds} secondes d’essai',
    pcm: 'We go try for {seconds} more seconds',
  ),
  speaker(en: 'Speaker', fr: 'Haut-parleur', pcm: 'Loudspeaker'),
  callbackReminder(
    en: 'We’ll also email you a reminder 10 min before.',
    fr: 'Nous vous enverrons aussi un rappel par e-mail 10 min avant.',
    pcm: 'We go also email you reminder 10 min before.',
  ),
  reconnectAttempt(
    en: 'Attempt {attempt} of {max} · audio only',
    fr: 'Tentative {attempt} sur {max} · audio uniquement',
    pcm: 'Try {attempt} of {max} · na audio only',
  ),
  reconnectNote(
    en: 'Chat stays on this conversation. The team sees your messages right away.',
    fr: 'Le chat reste sur cette conversation. L’équipe voit vos messages tout de suite.',
    pcm:
        'Chat go still dey this conversation. The team go see your messages sharp sharp.',
  ),
  continueInChat(
    en: 'Continue in chat',
    fr: 'Continuer par écrit',
    pcm: 'Continue for chat',
  ),
  stillThereTitle(
    en: 'Are you still there?',
    fr: 'Êtes-vous toujours là ?',
    pcm: 'You still dey there?',
  ),
  stillThereBody(
    en: 'We haven’t heard anything for a minute. Ending the call in {seconds} s.',
    fr: 'Nous n’avons rien entendu depuis une minute. Fin de l’appel dans {seconds} s.',
    pcm: 'We never hear anything for one minute. The call go end in {seconds} s.',
  ),
  stayOnCall(
    en: 'Stay on the call',
    fr: 'Rester en ligne',
    pcm: 'Stay for the call',
  ),
  callEnded(en: 'Call ended', fr: 'Appel terminé', pcm: 'Call don end'),
  endedWith(
    en: '{duration} with {names}',
    fr: '{duration} avec {names}',
    pcm: '{duration} you talk with {names}',
  ),
  summary(en: 'Summary', fr: 'Résumé', pcm: 'Wetin happen'),
  summaryPending(
    en: 'Writing the summary…',
    fr: 'Rédaction du résumé…',
    pcm: 'We dey write the summary…',
  ),
  readTranscript(
    en: 'Read the transcript',
    fr: 'Lire la transcription',
    pcm: 'Read wetin una talk',
  ),
  hideTranscript(
    en: 'Hide the transcript',
    fr: 'Masquer la transcription',
    pcm: 'Hide wetin una talk',
  ),
  notRecordedNote(
    en: 'Not recorded. The transcript stays in this conversation.',
    fr: 'Non enregistré. La transcription reste dans cette conversation.',
    pcm: 'We no record am. The transcript go stay for this conversation.',
  ),
  recordedNote(
    en: 'Recorded and kept {days} days. The transcript stays in this conversation.',
    fr: 'Enregistré et conservé {days} jours. La transcription reste dans cette conversation.',
    pcm:
        'We record am and keep am {days} days. The transcript go stay for this conversation.',
  ),
  didItHelp(
    en: 'Did this call help?',
    fr: 'Cet appel vous a-t-il aidé ?',
    pcm: 'This call help you?',
  ),
  yes(en: 'Yes', fr: 'Oui', pcm: 'Yes o'),
  no(en: 'No', fr: 'Non', pcm: 'No o'),
  thanks(
    en: 'Thanks for telling us.',
    fr: 'Merci pour votre retour.',
    pcm: 'Thank you for telling us.',
  ),
  backInChat(
    en: 'Back in chat',
    fr: 'De retour au chat',
    pcm: 'You don come back to chat',
  ),
  droppedBody(
    en: 'We couldn’t reconnect the call, so we moved you to chat. The team is still here.',
    fr: 'Impossible de reconnecter l’appel, nous vous avons donc ramené au chat. L’équipe est toujours là.',
    pcm:
        'We no fit connect the call again, so we move you go chat. The team still dey here.',
  ),
  soFar(
    en: 'So far on the call',
    fr: 'Jusqu’ici pendant l’appel',
    pcm: 'Wetin don happen for the call',
  ),
  callAgain(en: 'Call again', fr: 'Rappeler', pcm: 'Call again o'),
  reply(en: 'Reply', fr: 'Répondre', pcm: 'Reply am'),
  nobodyFree(
    en: 'Nobody free right now',
    fr: 'Personne n’est disponible',
    pcm: 'Nobody free now',
  ),
  nobodyFreeBody(
    en: 'We rang the team for {seconds} s and everyone is busy. We’ll call you instead.',
    fr: 'Nous avons appelé l’équipe pendant {seconds} s et tout le monde est occupé. Nous vous rappellerons.',
    pcm:
        'We ring the team for {seconds} s and everybody busy. We go call you instead.',
  ),
  bookCallBody(
    en: 'Pick how we call you back.',
    fr: 'Choisissez comment nous vous rappelons.',
    pcm: 'Choose how we go call you back.',
  ),
  ringWhenFree(
    en: 'Ring me in the app when someone is free',
    fr: 'Appelez-moi dans l’app dès que quelqu’un est libre',
    pcm: 'Ring me for the app when person free',
  ),
  queuePosition(
    en: 'You’d be number {position} in line',
    fr: 'Vous seriez numéro {position} dans la file',
    pcm: 'You go be number {position} for line',
  ),
  pickTime(en: 'Pick a time', fr: 'Choisir un horaire', pcm: 'Pick time'),
  slotsNote(
    en: 'Today, {timezone}. Only times inside call hours.',
    fr: 'Aujourd’hui, {timezone}. Uniquement pendant les heures d’appel.',
    pcm: 'Today, {timezone}. Na only times inside call hours.',
  ),
  noSlots(
    en: 'No times left today.',
    fr: 'Plus aucun horaire aujourd’hui.',
    pcm: 'No time remain today.',
  ),
  bookCallback(
    en: 'Book the callback',
    fr: 'Réserver le rappel',
    pcm: 'Book the callback now',
  ),
  callbackBooked(
    en: 'Callback booked',
    fr: 'Rappel réservé',
    pcm: 'Callback don book',
  ),
  callbackBookedAt(
    en: 'We’ll ring this app at {time}',
    fr: 'Nous appellerons cette app à {time}',
    pcm: 'We go ring this app by {time}',
  ),
  callbackBookedAsap(
    en: 'We’ll ring this app when someone is free',
    fr: 'Nous appellerons cette app dès que quelqu’un est libre',
    pcm: 'We go ring this app when person free',
  ),
  callbackBookedBody(
    en: 'Keep chatting here meanwhile.',
    fr: 'Continuez à écrire ici en attendant.',
    pcm: 'Continue to chat here as you dey wait.',
  ),
  cancelCallback(
    en: 'Cancel callback',
    fr: 'Annuler le rappel',
    pcm: 'Cancel the callback',
  ),
  elsewhereTitle(
    en: 'You’re on this call on another device',
    fr: 'Vous êtes sur cet appel depuis un autre appareil',
    pcm: 'You dey this call for another device',
  ),
  elsewhereBody(
    en: 'You can only be on one call at a time. Move it here and the other device hangs up its side. The person you’re talking to stays on.',
    fr: 'Vous ne pouvez être que sur un appel à la fois. Déplacez-le ici et l’autre appareil raccroche. Votre interlocuteur reste en ligne.',
    pcm:
        'You fit only dey one call at a time. Move am come here and the other device go hang up. The person wey you dey talk with go still dey.',
  ),
  stayInChat(en: 'Stay in chat', fr: 'Rester dans le chat', pcm: 'Stay for chat'),
  moveHere(
    en: 'Move the call here',
    fr: 'Déplacer l’appel ici',
    pcm: 'Move the call come here',
  ),
  callsClosed(en: 'Calls closed', fr: 'Appels fermés', pcm: 'Calls don close'),
  closedTitle(
    en: 'Calls are closed right now',
    fr: 'Les appels sont fermés pour le moment',
    pcm: 'Calls don close for now',
  ),
  closedHours(
    en: 'Calls open {hours}.',
    fr: 'Appels ouverts : {hours}.',
    pcm: 'Calls dey open {hours}.',
  ),
  closedBody(
    en: 'Chat is open, and you can book a call for when we’re back.',
    fr: 'Le chat est ouvert, et vous pouvez réserver un appel pour notre retour.',
    pcm: 'Chat dey open, and you fit book call for when we come back.',
  ),
  closedChatOnly(
    en: 'Chat is open and we reply here.',
    fr: 'Le chat est ouvert et nous répondons ici.',
    pcm: 'Chat dey open and we go reply here.',
  ),
  bookCall(en: 'Book a call', fr: 'Réserver un appel', pcm: 'Book call'),
  chatNow(en: 'Chat now', fr: 'Écrire maintenant', pcm: 'Chat now now'),
  signInTitle(
    en: 'Sign in to call',
    fr: 'Connectez-vous pour appeler',
    pcm: 'Sign in to call us',
  ),
  signInBody(
    en: '{brand} takes calls from signed-in customers. Sign in to your account, or keep chatting.',
    fr: '{brand} prend les appels des clients connectés. Connectez-vous à votre compte ou continuez à écrire.',
    pcm:
        '{brand} dey take calls from customers wey sign in. Sign in to your account, or continue to chat.',
  ),
  rateLimitedTitle(
    en: 'Too many calls',
    fr: 'Trop d’appels',
    pcm: 'Calls don too much',
  ),
  rateLimitedBody(
    en: 'Try again in {wait}. Chat is open meanwhile.',
    fr: 'Réessayez dans {wait}. Le chat reste ouvert en attendant.',
    pcm: 'Try again after {wait}. Chat dey open for now.',
  ),
  waitMinutes(en: '{n} min', fr: '{n} min', pcm: '{n} min'),
  waitHour(en: 'about 1 hour', fr: 'environ 1 heure', pcm: 'about 1 hour'),
  waitHours(
    en: 'about {h} hours',
    fr: 'environ {h} heures',
    pcm: 'about {h} hours',
  ),
  micBlockedTitle(
    en: 'Your phone blocked the microphone',
    fr: 'Votre téléphone a bloqué le micro',
    pcm: 'Your phone don block the microphone',
  ),
  micStepSettings(
    en: 'Open Settings for this app.',
    fr: 'Ouvrez les réglages de cette app.',
    pcm: 'Open this app Settings.',
  ),
  micStepAllow(
    en: 'Allow Microphone.',
    fr: 'Autorisez le micro.',
    pcm: 'Allow Microphone for am.',
  ),
  micStepReturn(
    en: 'Come back here and try again.',
    fr: 'Revenez ici et réessayez.',
    pcm: 'Come back here and try am again.',
  ),
  failedTitle(
    en: 'The call couldn’t connect',
    fr: 'L’appel n’a pas pu se connecter',
    pcm: 'The call no fit connect',
  ),
  failedBody(
    en: 'Check your connection and try again. Chat stays open.',
    fr: 'Vérifiez votre connexion et réessayez. Le chat reste ouvert.',
    pcm: 'Check your connection and try am again. Chat still dey open.',
  ),
  tryAgain(en: 'Try again', fr: 'Réessayer', pcm: 'Try am again');

  const SupportCallText({
    required this.en,
    required this.fr,
    required this.pcm,
  });
  final String en, fr, pcm;
}

class SupportCallCopy {
  SupportCallCopy(String? language) : language = supportLanguage(language);
  final String language;
  String t(SupportCallText key) =>
      supportPick(language, key.en, key.fr, key.pcm);
  String f(SupportCallText key, Map<String, Object> values) {
    var text = t(key);
    for (final entry in values.entries) {
      text = text.replaceAll('{${entry.key}}', '${entry.value}');
    }
    return text;
  }

  String wait(int seconds) {
    final minutes = math.max(1, (seconds + 59) ~/ 60);
    if (minutes < 60) return f(SupportCallText.waitMinutes, {'n': minutes});
    final hours = math.max(1, (minutes / 60).round());
    return hours == 1
        ? t(SupportCallText.waitHour)
        : f(SupportCallText.waitHours, {'h': hours});
  }
}

String supportCallClock(Duration value) {
  final seconds = value.inSeconds < 0 ? 0 : value.inSeconds;
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  final rest = seconds % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return hours > 0
      ? '$hours:${two(minutes)}:${two(rest)}'
      : '${two(minutes)}:${two(rest)}';
}

String supportCallDuration(int seconds) {
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  if (minutes == 0) return '$rest s';
  return rest == 0 ? '$minutes min' : '$minutes min $rest s';
}
