import 'package:flutter_test/flutter_test.dart';
import 'package:stackshift_support/src/case_copy.dart';
import 'package:stackshift_support/src/copy.dart';

const sameInFrench = {'message', 'messages', 'poweredBy', 'minutesShort'};
const sameInPidgin = {
  'support',
  'message',
  'send',
  'team',
  'ai',
  'system',
  'refresh',
  'home',
  'messages',
  'help',
  'now',
  'sendQuestion',
  'continueLabel',
  'quickQuestions',
  'youSaid',
  'oneCheck',
  'checks',
  'today',
  'yesterday',
  'close',
  'openSupport',
  'email',
  'save',
  'poweredBy',
  'minutesShort',
  'aiSaid',
  'nameSaid',
  'cancel',
  'more',
  'cancelRecording',
  'sendVoiceNote',
  'playVoiceNote',
  'pauseVoiceNote',
};

void expectTranslated(
  String name,
  String en,
  String fr,
  String pcm, {
  Set<String> frenchAllowlist = const {},
  Set<String> pidginAllowlist = const {},
}) {
  for (final value in [en, fr, pcm]) {
    expect(value.trim(), isNotEmpty, reason: name);
  }
  expect(
    fr == en,
    frenchAllowlist.contains(name),
    reason: '$name French must differ from English unless allowlisted',
  );
  expect(
    pcm == en,
    pidginAllowlist.contains(name),
    reason: '$name Pidgin must differ from English unless allowlisted',
  );
}

void main() {
  test('every copy key has French and Pidgin text', () {
    for (final key in SupportText.values) {
      expectTranslated(
        key.name,
        key.en,
        key.fr,
        key.pcm,
        frenchAllowlist: sameInFrench,
        pidginAllowlist: sameInPidgin,
      );
    }
  });

  test('every case key has French and Pidgin text', () {
    for (final key in SupportCaseText.values) {
      expectTranslated('case.${key.name}', key.en, key.fr, key.pcm);
    }
  });

  test('language tags resolve to en, fr or pcm with English fallback', () {
    expect(supportLanguage('fr'), 'fr');
    expect(supportLanguage('fr-FR'), 'fr');
    expect(supportLanguage('FR_ca'), 'fr');
    expect(supportLanguage('pcm-NG'), 'pcm');
    expect(supportLanguage('de-DE'), 'en');
    expect(supportLanguage(null), 'en');
    expect(SupportCopy('fr_FR').t(SupportText.send), 'Envoyer');
    expect(SupportCopy('xx').t(SupportText.send), 'Send');
  });

  test('case states fall back and unknown engineering status is hidden', () {
    final copy = SupportCaseCopy('pcm');
    expect(
      copy.state('waiting_for_customer'),
      SupportCaseText.waitingForCustomer.pcm,
    );
    expect(copy.state('future_state'), SupportCaseText.active.pcm);
    expect(
      copy.engineering('verified'),
      SupportCaseText.engineeringVerified.pcm,
    );
    expect(copy.engineering('future_status'), isNull);
    expect(copy.engineering(null), isNull);
  });
}
