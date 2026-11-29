// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class L10nTr extends L10n {
  L10nTr([String locale = 'tr']) : super(locale);

  @override
  String get appName => 'Vardiya';

  @override
  String get courseLine => 'MIS443 ders projesi';

  @override
  String get navPlan => 'Haftalık plan';

  @override
  String get navPlanShort => 'Plan';

  @override
  String get navFloors => 'Kim nerede';

  @override
  String get navRequests => 'Talepler';

  @override
  String get navTeam => 'Ekip';

  @override
  String get navReports => 'Raporlar';

  @override
  String get navMyWeek => 'Haftam';

  @override
  String get notifications => 'Talepler';

  @override
  String get live => 'CANLI';

  @override
  String get liveSample => 'ÖRNEK HAFTA';

  @override
  String get roleManager => 'Yönetici';

  @override
  String get roleEmployee => 'Çalışan';

  @override
  String get signOut => 'Çıkış yap';

  @override
  String footerPlanVersion(int n) {
    return 'Plan v$n';
  }

  @override
  String footerUpdated(String when) {
    return 'son değişiklik $when';
  }

  @override
  String get footerSampleMode => 'örnek veri, sunucusuz';

  @override
  String get dMon => 'Pzt';

  @override
  String get dTue => 'Sal';

  @override
  String get dWed => 'Çar';

  @override
  String get dThu => 'Per';

  @override
  String get dFri => 'Cum';

  @override
  String get dSat => 'Cmt';

  @override
  String get dSun => 'Paz';

  @override
  String get dlMon => 'Pazartesi';

  @override
  String get dlTue => 'Salı';

  @override
  String get dlWed => 'Çarşamba';

  @override
  String get dlThu => 'Perşembe';

  @override
  String get dlFri => 'Cuma';

  @override
  String get dlSat => 'Cumartesi';

  @override
  String get dlSun => 'Pazar';

  @override
  String get today => 'Bugün';

  @override
  String get weekend => 'Hafta sonu';

  @override
  String get holiday => 'Bayram';

  @override
  String get shiftMorning => 'Sabah';

  @override
  String get shiftEvening => 'Akşam';

  @override
  String get shiftNight => 'Gece';

  @override
  String get shiftOff => 'İzin';

  @override
  String get shiftLeave => 'İzin';

  @override
  String get shiftSick => 'Rapor';

  @override
  String get cellOffDay => 'İzin günü';

  @override
  String get legendLeave => 'İzin · rapor';

  @override
  String get editLeave => 'Onaylı izin';

  @override
  String get dayOffSub => 'Haftalık izin günü';

  @override
  String get leaveSub => 'Talebin onaylandı';

  @override
  String get factNoViolation => 'kural ihlali yok';

  @override
  String get turnedDownNotApplied => 'Bu değişiklik plana uygulanmadı.';

  @override
  String get turnedDownNoChange => 'Plan değişmedi.';

  @override
  String get requestedChange => 'İstenen değişiklik';

  @override
  String get morningLower => 'sabah';

  @override
  String get eveningLower => 'akşam';

  @override
  String get nightLower => 'gece';

  @override
  String get allDayLower => 'tüm gün';

  @override
  String get ownerLower => 'patron';

  @override
  String get gapLower => 'eksik';

  @override
  String get floorUp => 'Üst kat';

  @override
  String get floorMid => 'Orta kat';

  @override
  String get floorLow => 'Alt kat';

  @override
  String get floorUpPlaces => 'karşılama · güvenlik · meydan · ofis';

  @override
  String get floorMidPlaces => 'restoran · bar · mutfak · akşam kasası';

  @override
  String get floorLowPlaces => 'plaj · şezlonglar · sabah kasası';

  @override
  String weekNo(int n) {
    return 'Hafta $n';
  }

  @override
  String get peakSeason => 'Sezonun zirvesi';

  @override
  String get inSeason => 'Sezon';

  @override
  String get offSeason => 'Sezon dışı';

  @override
  String get statusDraft => 'Taslak';

  @override
  String get statusPublished => 'Yayında';

  @override
  String get prevWeek => 'Önceki hafta';

  @override
  String get nextWeek => 'Sonraki hafta';

  @override
  String get prevDay => 'Önceki gün';

  @override
  String get nextDay => 'Sonraki gün';

  @override
  String get publishToTeam => 'Ekibe yayınla';

  @override
  String get publishedToTeam => 'Ekipte yayında';

  @override
  String get rebuildPlan => 'Planı yeniden kur';

  @override
  String get buildPlan => 'Planı oluştur';

  @override
  String get solvedNotice => 'Yeni plan kuruldu, taslak olarak kaydedildi.';

  @override
  String get publishedNotice => 'Plan ekibe yayınlandı.';

  @override
  String get publishBlocked =>
      'Kural ihlali olan plan yayınlanamaz. Önce işaretli hücreleri düzelt.';

  @override
  String get leadClean => 'Plan hazır, hiçbir kural çiğnenmiyor.';

  @override
  String leadViolations(int n) {
    return 'Planda $n kural ihlali var.';
  }

  @override
  String leadShort(int n, String where) {
    return '$n vardiyada kişi eksik ($where)';
  }

  @override
  String leadOwner(int n) {
    return '$n vardiyada kasaya patron geçiyor';
  }

  @override
  String get leadAllCovered => 'Her vardiya ihtiyacı kadar kişiyle dolu.';

  @override
  String get weekdayEvenings => 'hafta içi akşamlar';

  @override
  String get statViolations => 'Kural ihlali';

  @override
  String get statViolationsNone => '15 kuralın hepsi sağlandı';

  @override
  String get statViolationsSome => 'yayından önce düzeltilmeli';

  @override
  String get statHoursAll => 'Saat, herkes';

  @override
  String get statHoursMost => 'Saat, çoğunluk';

  @override
  String statHoursNoOt(int n) {
    return '$n kişi, fazla mesai yok';
  }

  @override
  String statHoursOt(int n) {
    return '$n kişi fazla mesaide';
  }

  @override
  String get statShort => 'Eksik vardiya';

  @override
  String get statShortNone => 'her vardiya dolu';

  @override
  String get statOwner => 'Patron kasada';

  @override
  String get statOwnerNone => 'kasa hep kasiyerde';

  @override
  String get onFloorNow => 'Şu an sahada';

  @override
  String get onFloorSample => 'Örnek an';

  @override
  String peopleOnFloors(int n) {
    return '$n kişi, üç katta';
  }

  @override
  String get emptyWeekTitle => 'Bu hafta için plan yok';

  @override
  String get emptyWeekBody =>
      'Genetik algoritma ekibi, talep tablosunu ve 15 kuralı hesaba katarak haftayı kurar; kural denetçisi her vardiyayı ayrı kontrol eder. Plan önce taslak olur, sen onaylayınca ekibe yayınlanır.';

  @override
  String get emptyWeekNeedsTeam =>
      'İlk haftayı kurmak için patronu, iki kasiyeri, bir bulaşıkçıyı ve bir barmeni ekle.';

  @override
  String get setUpTeam => 'Ekibi kur';

  @override
  String get emptyWeekEmployee => 'Plan henüz yayınlanmadı';

  @override
  String get emptyWeekEmployeeBody =>
      'Yönetici planı onaylayınca burada görünecek.';

  @override
  String get rosterTitleA => 'Vardiya';

  @override
  String get rosterTitleB => 'tablosu';

  @override
  String rosterSub(int n) {
    return '$n kişi · patron planın dışında';
  }

  @override
  String get rosterHint => 'anahtar kişi · yoğun saat 13:30–16:30';

  @override
  String get showPositions => 'Pozisyonları göster';

  @override
  String get filterAll => 'Tüm ekip';

  @override
  String get filterKitchen => 'Mutfak';

  @override
  String get filterFloor => 'Salon';

  @override
  String get filterSupport => 'Destek';

  @override
  String get groupKitchenBar => 'Mutfak ve bar';

  @override
  String get groupCashHost => 'Kasa ve karşılama';

  @override
  String get groupFloorPool => 'Salon ve garson-runner havuzu';

  @override
  String get groupSupport => 'Destek';

  @override
  String peopleCount(int n) {
    return '$n kişi';
  }

  @override
  String get team => 'Ekip';

  @override
  String get hoursCol => 'Saat';

  @override
  String get peopleVsNeed => 'kişi / ihtiyaç';

  @override
  String get validating => 'kurallar kontrol ediliyor';

  @override
  String get keyPerson => 'Anahtar kişi';

  @override
  String get newcomer => 'Yeni';

  @override
  String weekHoursTip(String h) {
    return 'Haftalık $h saat';
  }

  @override
  String overtimeHours(int n) {
    return '$n saat fazla mesai';
  }

  @override
  String get editShift => 'Vardiya';

  @override
  String get editPosition => 'Pozisyon ve kat';

  @override
  String get editOvertime => 'Fazla mesai';

  @override
  String get editApply => 'Uygula ve kontrol et';

  @override
  String get cancel => 'Vazgeç';

  @override
  String get ownerAtRegister => 'Patron kasada';

  @override
  String get ownerAtRegisterNone =>
      'Bu hafta kasa hep kasiyerlerde, patronun kasaya geçmesi gerekmiyor.';

  @override
  String isOff(String names) {
    return '$names izinli';
  }

  @override
  String hoursShort(int n) {
    return '$n saat';
  }

  @override
  String get weekCoverage => 'Haftanın kapsaması';

  @override
  String get noteQuoteFull => 'Her saat, her pozisyon dolu.';

  @override
  String noteQuoteGap(int n, int peak) {
    return 'Hafta boyunca $n kişi-saat açık; $peak tanesi yoğun saatte.';
  }

  @override
  String noteBodyGa(String s) {
    return 'Genetik algoritma planı $s saniyede kurdu.';
  }

  @override
  String noteBodyOther(String solver) {
    return 'Planı $solver yöntemi kurdu.';
  }

  @override
  String get noteBodyClean =>
      'Kural denetçisi her vardiyayı ayrı ayrı kontrol etti, ihlal yok.';

  @override
  String noteBodyViolations(int n) {
    return 'Kural denetçisi $n ihlal buldu; işaretli hücrelerde.';
  }

  @override
  String noteBodyCost(String real, String total) {
    return 'Gerçek maliyet $real, varsayımlarla toplam $total.';
  }

  @override
  String get tagGa => 'GENETİK ALGORİTMA';

  @override
  String get tagRules => '15 KURAL';

  @override
  String get pendingRequest => 'Bekleyen talep';

  @override
  String pendingRequestMore(int n) {
    return 'Bekleyen talep · +$n';
  }

  @override
  String get stepUnderstand => 'Anla';

  @override
  String get stepSolve => 'Çöz';

  @override
  String get stepCheck => 'Doğrula';

  @override
  String get stepExplain => 'Açıkla';

  @override
  String get checkNotYet => 'Henüz kontrol edilmedi';

  @override
  String get checkClean => '15 kuralın hepsi sağlandı';

  @override
  String get checkCleanHours =>
      '15 kuralın hepsi sağlandı · saatler 45\'i aşmıyor';

  @override
  String checkViolations(int n) {
    return '$n kural ihlali var';
  }

  @override
  String get review => 'İncele';

  @override
  String get approve => 'Onayla';

  @override
  String get intentAbsence => 'Gelemeyecek';

  @override
  String get intentLeave => 'İzin isteği';

  @override
  String get intentSwap => 'Vardiya takası';

  @override
  String get intentAvailability => 'Müsaitlik';

  @override
  String get intentOvertime => 'Ek mesai teklifi';

  @override
  String get intentLate => 'Geç kalacak';

  @override
  String get intentOther => 'Diğer';

  @override
  String get statusPending => 'Bekliyor';

  @override
  String get statusAwaitingCounterpart => 'Karşı tarafın onayında';

  @override
  String get statusCounterpartAccepted => 'Karşı taraf kabul etti';

  @override
  String get statusAwaitingYou => 'Senin cevabını bekliyor';

  @override
  String get statusYouAccepted => 'Kabul ettin, yönetici onayında';

  @override
  String get statusYouDeclined => 'Kabul etmedin';

  @override
  String get statusCounterpartDeclined => 'Karşı taraf kabul etmedi';

  @override
  String get statusApproved => 'Onaylandı';

  @override
  String get statusRejected => 'Reddedildi';

  @override
  String get statusNeedsClarification => 'Netleştirilmeli';

  @override
  String get sourceManager => 'yönetici girdi';

  @override
  String get sourceApp => 'uygulama';

  @override
  String shiftOfDay(String shift) {
    return '$shift vardiyası';
  }

  @override
  String get notParsedYet => 'Henüz çözümlenmedi';

  @override
  String get requestsTitleA => 'Talepler';

  @override
  String get requestsTitleB => 've takaslar';

  @override
  String get requestsLedeManager =>
      'WhatsApp\'tan gelen mesajı yapıştır ya da paylaş; dil modeli ne istendiğini anlar, motor planı onarır, kural denetçisi kontrol eder. Son kararı sen verirsin.';

  @override
  String get requestsLedeEmployee =>
      'İzin, takas ya da gelemeyeceğin bir gün için yaz. Takasta önce arkadaşın kabul eder, sonra yönetici onaylar.';

  @override
  String openCount(int n) {
    return '$n açık';
  }

  @override
  String get swapsToMe => 'Bana gelen takaslar';

  @override
  String get openRequests => 'Açık talepler';

  @override
  String get closedRequests => 'Kapananlar';

  @override
  String get noOpenRequests => 'Açık talep yok.';

  @override
  String get pickRequest => 'Soldan bir talep seç.';

  @override
  String get newRequest => 'Yeni talep';

  @override
  String get fromWhatsApp => 'WhatsApp\'tan geldi';

  @override
  String get composerHintAndroid =>
      'WhatsApp\'ta mesaja uzun bas, Paylaş\'a dokun ve Vardiya\'yı seç; metin buraya gelir. Ya da yaz.';

  @override
  String get composerHintDesktop =>
      'WhatsApp\'taki mesajı kopyalayıp buraya yapıştır ya da yaz.';

  @override
  String get composerPlaceholder => 'ör. abi yarın gelemiyorum annem hastanede';

  @override
  String get sampleComposerPlaceholder =>
      'ör. abi yarın gelemiyorum annem hastanede';

  @override
  String get paste => 'Yapıştır';

  @override
  String get send => 'Gönder';

  @override
  String get sender => 'Gönderen';

  @override
  String get pickSender => 'Gönderen kim?';

  @override
  String senderIs(String name) {
    return 'Gönderen: $name';
  }

  @override
  String get parsing => 'Dil modeli mesajı okuyor…';

  @override
  String get checking => 'Motor planı onarıyor, denetçi kontrol ediyor…';

  @override
  String get approving => 'Yeni plan sürümü yazılıyor…';

  @override
  String get working => 'Çalışıyor…';

  @override
  String get understood => 'Anlaşılan';

  @override
  String confidence(int n) {
    return 'güven %$n';
  }

  @override
  String get parseNow => 'Çözümle';

  @override
  String get checkNow => 'Kontrol et';

  @override
  String get settings => 'Ayarlar';

  @override
  String get settingsTitleA => 'Ayarlar';

  @override
  String get settingsTitleB => 've ekip';

  @override
  String get business => 'İşletme';

  @override
  String get save => 'Kaydet';

  @override
  String get saved => 'Kaydedildi.';

  @override
  String get shiftTimes => 'Vardiya saatleri';

  @override
  String get shiftTimesNote =>
      'İşletme ayarlarından gelir; şimdilik yalnız okunur.';

  @override
  String overtimeRule(int n, int week, int cap) {
    return 'Fazla mesai günde en çok $n, haftada $week, sezonda kişi başı $cap saat.';
  }

  @override
  String get addPerson => 'Kişi ekle';

  @override
  String get noAccount => 'hesabı yok';

  @override
  String get openAccount => 'Hesap aç';

  @override
  String accountCreated(String name) {
    return '$name için hesap açıldı.';
  }

  @override
  String get deactivate => 'Planlamadan çıkar';

  @override
  String confirmDeactivate(String name) {
    return '$name planlamadan çıkarılsın mı?';
  }

  @override
  String get deactivateNote =>
      'Personel kaydı saklanır. Daha sonra yeniden planlamaya alabilirsin.';

  @override
  String get activate => 'Planlamaya al';

  @override
  String get yourNamePerson => 'Ad';

  @override
  String get role => 'Görev';

  @override
  String get experience => 'Deneyim (1–3)';

  @override
  String accountFor(String name) {
    return '$name için hesap';
  }

  @override
  String get accountNote =>
      'Çalışan bu e-posta ve parolayla girer; parolayı ona sen ilet.';

  @override
  String get firstPassword => 'Parola (en az 8 karakter)';

  @override
  String get sampleBusinessName => 'Örnek Beach Club';

  @override
  String get roleChef => 'Şef';

  @override
  String get rolePool => 'Havuz';

  @override
  String get roleHr => 'İK · muhasebe';

  @override
  String get roleNightWatch => 'Gece bekçisi';

  @override
  String get roleOwner => 'Patron';

  @override
  String get roleSecurity => 'Güvenlik · depo';

  @override
  String get momentNight => 'gece';

  @override
  String get momentNightNote => 'gece nöbeti';

  @override
  String get ownerSleepsOnSite => 'Patron tesiste uyuyor';

  @override
  String get ownerOnSite => 'Tesiste · patron';

  @override
  String get jumpToSeason => 'Sezondan bir hafta aç';

  @override
  String get switchLanguage => 'English';

  @override
  String get ownerTimeCost => 'kasaya bağlanma bedeli (maaş değil)';

  @override
  String get nightWatch => 'Gece nöbeti 21:30–05:00';

  @override
  String clarify(String q) {
    return 'Netleştirme sorusu: $q';
  }

  @override
  String get confirmClarification => 'Netleştir ve denetle';

  @override
  String get checkNeedsClarification =>
      'Talebi denetlemek için netleştirmeyi onayla.';

  @override
  String get checkAndChange => 'Kontrol ve önerilen değişiklik';

  @override
  String get approvedChange => 'Onaylanan değişiklik';

  @override
  String get checkNeedsDate => 'Talebi denetlemek için yukarıdan gün seç.';

  @override
  String get checkNeedsDateEmployee =>
      'Yöneticinin talebi denetleyebilmesi için tarih gerekli.';

  @override
  String get checkNoChange => 'Plan değişmiyor; kurallar sağlanıyor.';

  @override
  String checkCleanN(int n) {
    return '$n hücre değişiyor, 15 kuralın hepsi sağlanıyor.';
  }

  @override
  String approvedCleanN(int n) {
    return '$n hücre değişti, 15 kuralın hepsi sağlandı.';
  }

  @override
  String get noPlanThatWeek =>
      'O haftanın planı henüz yok; onaylanırsa izin plan kurulurken hesaba katılır.';

  @override
  String get explanation => 'Açıklama';

  @override
  String get originalProposal => 'Neden önerildi?';

  @override
  String get decline => 'Reddet';

  @override
  String get acceptSwap => 'Takası kabul et';

  @override
  String get reject => 'Reddet';

  @override
  String get approveAndApply => 'Onayla, planı güncelle';

  @override
  String get waitingCounterpart => 'Karşı tarafı bekliyor';

  @override
  String decidedAt(String what, String when) {
    return 'Karar: $what, $when';
  }

  @override
  String get change => 'Değiştir';

  @override
  String get fieldIntent => 'İstek';

  @override
  String get fieldEmployee => 'Kişi';

  @override
  String get fieldCounterpart => 'Takas edilen';

  @override
  String get fieldDate => 'Gün';

  @override
  String get fieldShift => 'Vardiya';

  @override
  String get fieldReason => 'Sebep';

  @override
  String get shiftFromPlan => 'plandaki vardiyası';

  @override
  String get reasonSick => 'hastalık';

  @override
  String get reasonFamily => 'aile';

  @override
  String get reasonPersonal => 'kişisel';

  @override
  String get reasonOther => 'diğer';

  @override
  String get noPublishedPlan => 'Bu hafta için yayınlanmış plan yok.';

  @override
  String get notOnPublishedRoster =>
      'Bu haftanın yayınlanan planında henüz vardiyan yok.';

  @override
  String get noPlanYet => 'Henüz plan yok.';

  @override
  String get allPositionsFilled => 'Tüm pozisyonlar dolu';

  @override
  String get ownerAtRegisterNow => 'Patron kasada';

  @override
  String get ownerRegister => 'Kasa · patron';

  @override
  String get missing => 'Eksik';

  @override
  String get momentPeak => 'yoğun';

  @override
  String get momentMorning => 'sabah';

  @override
  String get momentEvening => 'akşam';

  @override
  String get momentPeakNote => 'iki vardiya birlikte';

  @override
  String get momentMorningNote => 'sabah vardiyası';

  @override
  String get momentEveningNote => 'akşam vardiyası';

  @override
  String peopleOnSite(int n) {
    return '$n kişi sahada';
  }

  @override
  String get whoA => 'Kim';

  @override
  String get whoB => 'nerede';

  @override
  String get whoLede =>
      'Saati kaydır, katlara kimin hangi pozisyonda olduğuna bak. Eksik pozisyonlar kırmızı, patron kasadaysa turuncu.';

  @override
  String get floorEmpty => 'Bu saatte kimse yok.';

  @override
  String get hoursTitleB => 'saat';

  @override
  String hoursLede(int week, int cap) {
    return 'Haftalık normal süre 45 saat; fazla mesai haftada en çok $week saat, sezon boyunca kişi başı $cap saat.';
  }

  @override
  String staffN(int n) {
    return '$n kişi';
  }

  @override
  String get hStatOver => '45 saati aşan';

  @override
  String get hStatOverNone => 'herkes 45 saatte';

  @override
  String get hStatOverSome => 'fazla mesai yazılacak';

  @override
  String get hStatWeekOt => 'Fazla mesai saati';

  @override
  String get hStatSeasonMax => 'Sezonda en yüksek';

  @override
  String hStatCap(int cap) {
    return 'tavan $cap saat';
  }

  @override
  String get hStatNearCap => 'Tavana yakın';

  @override
  String get hStatNearCapNote => 'tavanın %80\'i üstü';

  @override
  String get hoursCardA => 'Haftalık';

  @override
  String get hoursCardB => 'saatler';

  @override
  String get legendNormal => 'normal';

  @override
  String get legendOvertime => 'fazla mesai';

  @override
  String get legendSeason => 'sezon / 270';

  @override
  String get hoursUnit => 'saat';

  @override
  String seasonOf(String h, int cap) {
    return 'sezon $h / $cap';
  }

  @override
  String get hoursWarn => 'Fazla mesai sınırına dikkat';

  @override
  String fatigueBadge(int score, String level) {
    return 'Yorgunluk $score · $level';
  }

  @override
  String get fatigueLow => 'düşük';

  @override
  String get fatigueMedium => 'orta';

  @override
  String get fatigueHigh => 'yüksek';

  @override
  String fatigueInputs(String h, int days, int late) {
    return '$h saat · üst üste $days gün · $late akşam veya gece vardiyası';
  }

  @override
  String get fatigueHoursAndRun =>
      'Çalışma saatleri uzun ve üst üste çok gün çalışılmış.';

  @override
  String get fatigueHoursAndLate =>
      'Çalışma saatleri uzun ve akşam veya gece vardiyası çok.';

  @override
  String get fatigueLightHours => 'Bu hafta az saat çalışılmış.';

  @override
  String get fatigueNormalAndFew =>
      'Çalışma saati normal haftaya yakın veya daha az. Geç vardiya az.';

  @override
  String get fatigueNormalAndShort =>
      'Çalışma saati normal haftaya yakın veya daha az. Üst üste az gün çalışılmış.';

  @override
  String get fatigueLongRun => 'Üst üste çok gün çalışılmış.';

  @override
  String get fatigueManyLate => 'Akşam veya gece vardiyası çok.';

  @override
  String get fatigueHighHours =>
      'Çalışma saatleri uzun. Üst üste çalışılan gün ve geç vardiya sayısı az.';

  @override
  String weeksN(int n) {
    return '$n hafta';
  }

  @override
  String get currencyTry => 'TL';

  @override
  String get reportsTitleA => 'Hafta';

  @override
  String get reportsTitleB => 've sezon';

  @override
  String get reportsLede =>
      'Motor her planı aynı değerlendiriciyle puanlar. Gerçek maliyet (fazla mesai, gece primi) ile varsayıma dayanan karşılıklar (eksik personel, patronun kasaya bağlandığı zaman) ayrı tutulur.';

  @override
  String get thisWeek => 'Bu hafta';

  @override
  String get noEvaluation => 'Bu sürüm için değerlendirme yok.';

  @override
  String get mViolations => 'Kural ihlali';

  @override
  String get mViolationsNote => 'yasal ve işletme kuralları';

  @override
  String get mUnderstaffed => 'Eksik personel';

  @override
  String mUnderstaffedNote(String h) {
    return '$h saati yoğun saatte';
  }

  @override
  String get mOwnerCash => 'Patron kasada';

  @override
  String get mOvertime => 'Fazla mesai';

  @override
  String get mTurnarounds => 'Akşamdan sabaha';

  @override
  String get mTurnaroundsNote => '11 saat dinlenmeyle dönüş';

  @override
  String get mMaxWeek => 'En uzun hafta';

  @override
  String get mMaxWeekNote => 'tek kişinin haftalık saati';

  @override
  String get mRealCost => 'Gerçek maliyet';

  @override
  String get mRealCostNote => 'fazla mesai + gece primi';

  @override
  String get mObjective => 'Toplam puan';

  @override
  String get mObjectiveNote => 'varsayımlar dahil, TL karşılığı';

  @override
  String hoursValue(String h) {
    return '$h saat';
  }

  @override
  String get seasonSoFar => 'Sezon';

  @override
  String get publishedWeeks => 'yayınlanan haftalar';

  @override
  String get sRealCost => 'gerçek maliyet';

  @override
  String get sOvertime => 'fazla mesai';

  @override
  String get sOwnerCash => 'patronun kasaya bağlanma bedeli (maaş değil)';

  @override
  String get sUnderstaffed => 'eksik personel';

  @override
  String get weeklyCostChart => 'Haftalık puan (TL)';

  @override
  String get legendReal => 'gerçek';

  @override
  String get legendAssumed => 'varsayım';

  @override
  String costNote(String rate) {
    return 'Patron maaş almaz; kasada geçen saati, başka işe ayıramadığı zamanın bedeli olarak saatte $rate değerlenir. Eksik personel pozisyonun önemine göre değerlenir; hepsi işletme ayarlarından gelir.';
  }

  @override
  String hello(String name) {
    return 'Merhaba $name';
  }

  @override
  String get myWeekA => 'Benim';

  @override
  String get myWeekB => 'haftam';

  @override
  String get myHours => 'Saatlerim';

  @override
  String get noOvertimeThisWeek => 'Bu hafta fazla mesai yok.';

  @override
  String overtimeThisWeek(int n, String money) {
    return 'Bu hafta $n saat fazla mesai · $money';
  }

  @override
  String get myRequests => 'Taleplerim';

  @override
  String get noRequestsYet => 'Henüz talebin yok.';

  @override
  String swapAsksYou(String name) {
    return '$name seninle vardiya değişmek istiyor';
  }

  @override
  String get signIn => 'Giriş yap';

  @override
  String get signUpManager => 'Yönetici kaydı';

  @override
  String get yourName => 'Adın';

  @override
  String get businessName => 'İşletmenin adı';

  @override
  String get email => 'E-posta';

  @override
  String get password => 'Parola';

  @override
  String get fillAll => 'Tüm alanları doldur.';

  @override
  String get passwordShort => 'Parola en az 8 karakter olmalı.';

  @override
  String get startWithSample => 'Örnek ekiple başla';

  @override
  String get startWithSampleNote =>
      'Kurgu beach club ekibi eklenir. İstersen boş bir ekiple başlayıp kendi çalışanlarını ekleyebilirsin.';

  @override
  String get createBusiness => 'İşletmeyi aç';

  @override
  String get sampleModeTitle => 'Örnek mod';

  @override
  String get sampleModeBody =>
      'Sunucu adresi verilmedi; uygulama örnek beach club verisiyle çalışıyor. Çalışan olarak girmek için e-postaya adını yaz (ör. kaan@ornek).';

  @override
  String get tryAsManager => 'Yönetici olarak dene';

  @override
  String tryAsEmployee(String name) {
    return 'Çalışan ($name) olarak dene';
  }

  @override
  String get signInTitleA => 'Hafta';

  @override
  String get signInTitleB => 'kendini kursun';

  @override
  String get signInLede =>
      'Ekipten gelen mesajları dil modeli anlar, genetik algoritma haftayı kurar, kural denetçisi her vardiyayı kontrol eder. Onay her zaman yöneticide.';

  @override
  String get errEngineUnreachable => 'Planlama motoruna ulaşılamadı.';

  @override
  String get errSessionExpired => 'Oturumun süresi dolmuş, yeniden giriş yap.';

  @override
  String get errManagerOnly => 'Bu işlem yalnız yöneticiye açık.';

  @override
  String get errSolveLimit =>
      'Bu saat için plan oluşturma sınırına ulaşıldı. Biraz sonra yeniden dene.';

  @override
  String get errLlmLimit =>
      'Dil modelinin bugünkü kullanım sınırı doldu. Yarın yeniden dene.';

  @override
  String get errEngine =>
      'Planlama motoru bu işlemi tamamlayamadı. Yeniden dene.';

  @override
  String get errSolve => 'Plan oluşturulamadı. Yeniden dene.';

  @override
  String get errParseRequest => 'Dil modeli bu mesajı okuyamadı. Yeniden dene.';

  @override
  String get errCheckPlan => 'Plan denetlenemedi. Yeniden dene.';

  @override
  String get errDuplicateStaffName =>
      'Aktif ekipte aynı adı taşıyan iki kişi var. Ayarlar\'dan ekibi kontrol et.';

  @override
  String get errServerUnreachable =>
      'Sunucuya ulaşılamadı. Bağlantını kontrol et.';

  @override
  String get errWrongLogin => 'E-posta ya da parola yanlış.';

  @override
  String get credentialsRequired => 'E-posta ve parola gerekli.';

  @override
  String get errBadRequest =>
      'İstek reddedildi. Girdiğin bilgileri kontrol et.';

  @override
  String get errForbidden => 'Bu işlem için yetkin yok.';

  @override
  String get errNotFound => 'Kayıt bulunamadı.';

  @override
  String get errServer => 'Sunucu bu işlemi tamamlayamadı. Yeniden dene.';

  @override
  String get errNoSession => 'Oturum yok.';

  @override
  String get errPlanChanged =>
      'Plan bu arada değişti. Talep yeni plana göre yeniden kontrol edildi; sonucu görüp yeniden onayla.';

  @override
  String get navFloorsShort => 'Kim nerede';

  @override
  String get floorUpShort => 'Üst kat';

  @override
  String get floorMidShort => 'Orta kat';

  @override
  String get floorLowShort => 'Alt kat';

  @override
  String get hoursAbbr => 's';
}
