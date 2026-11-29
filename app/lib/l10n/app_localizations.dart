import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L10n
/// returned by `L10n.of(context)`.
///
/// Applications need to include `L10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L10n.localizationsDelegates,
///   supportedLocales: L10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L10n.supportedLocales
/// property.
abstract class L10n {
  L10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L10n of(BuildContext context) {
    return Localizations.of<L10n>(context, L10n)!;
  }

  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tr'),
  ];

  /// No description provided for @appName.
  ///
  /// In tr, this message translates to:
  /// **'Vardiya'**
  String get appName;

  /// No description provided for @courseLine.
  ///
  /// In tr, this message translates to:
  /// **'MIS443 ders projesi'**
  String get courseLine;

  /// No description provided for @navPlan.
  ///
  /// In tr, this message translates to:
  /// **'Haftalık plan'**
  String get navPlan;

  /// No description provided for @navPlanShort.
  ///
  /// In tr, this message translates to:
  /// **'Plan'**
  String get navPlanShort;

  /// No description provided for @navFloors.
  ///
  /// In tr, this message translates to:
  /// **'Kim nerede'**
  String get navFloors;

  /// No description provided for @navRequests.
  ///
  /// In tr, this message translates to:
  /// **'Talepler'**
  String get navRequests;

  /// No description provided for @navTeam.
  ///
  /// In tr, this message translates to:
  /// **'Ekip'**
  String get navTeam;

  /// No description provided for @navReports.
  ///
  /// In tr, this message translates to:
  /// **'Raporlar'**
  String get navReports;

  /// No description provided for @navMyWeek.
  ///
  /// In tr, this message translates to:
  /// **'Haftam'**
  String get navMyWeek;

  /// No description provided for @notifications.
  ///
  /// In tr, this message translates to:
  /// **'Talepler'**
  String get notifications;

  /// No description provided for @live.
  ///
  /// In tr, this message translates to:
  /// **'CANLI'**
  String get live;

  /// No description provided for @liveSample.
  ///
  /// In tr, this message translates to:
  /// **'ÖRNEK HAFTA'**
  String get liveSample;

  /// No description provided for @roleManager.
  ///
  /// In tr, this message translates to:
  /// **'Yönetici'**
  String get roleManager;

  /// No description provided for @roleEmployee.
  ///
  /// In tr, this message translates to:
  /// **'Çalışan'**
  String get roleEmployee;

  /// No description provided for @signOut.
  ///
  /// In tr, this message translates to:
  /// **'Çıkış yap'**
  String get signOut;

  /// No description provided for @footerPlanVersion.
  ///
  /// In tr, this message translates to:
  /// **'Plan v{n}'**
  String footerPlanVersion(int n);

  /// No description provided for @footerUpdated.
  ///
  /// In tr, this message translates to:
  /// **'son değişiklik {when}'**
  String footerUpdated(String when);

  /// No description provided for @footerSampleMode.
  ///
  /// In tr, this message translates to:
  /// **'örnek veri, sunucusuz'**
  String get footerSampleMode;

  /// No description provided for @dMon.
  ///
  /// In tr, this message translates to:
  /// **'Pzt'**
  String get dMon;

  /// No description provided for @dTue.
  ///
  /// In tr, this message translates to:
  /// **'Sal'**
  String get dTue;

  /// No description provided for @dWed.
  ///
  /// In tr, this message translates to:
  /// **'Çar'**
  String get dWed;

  /// No description provided for @dThu.
  ///
  /// In tr, this message translates to:
  /// **'Per'**
  String get dThu;

  /// No description provided for @dFri.
  ///
  /// In tr, this message translates to:
  /// **'Cum'**
  String get dFri;

  /// No description provided for @dSat.
  ///
  /// In tr, this message translates to:
  /// **'Cmt'**
  String get dSat;

  /// No description provided for @dSun.
  ///
  /// In tr, this message translates to:
  /// **'Paz'**
  String get dSun;

  /// No description provided for @dlMon.
  ///
  /// In tr, this message translates to:
  /// **'Pazartesi'**
  String get dlMon;

  /// No description provided for @dlTue.
  ///
  /// In tr, this message translates to:
  /// **'Salı'**
  String get dlTue;

  /// No description provided for @dlWed.
  ///
  /// In tr, this message translates to:
  /// **'Çarşamba'**
  String get dlWed;

  /// No description provided for @dlThu.
  ///
  /// In tr, this message translates to:
  /// **'Perşembe'**
  String get dlThu;

  /// No description provided for @dlFri.
  ///
  /// In tr, this message translates to:
  /// **'Cuma'**
  String get dlFri;

  /// No description provided for @dlSat.
  ///
  /// In tr, this message translates to:
  /// **'Cumartesi'**
  String get dlSat;

  /// No description provided for @dlSun.
  ///
  /// In tr, this message translates to:
  /// **'Pazar'**
  String get dlSun;

  /// No description provided for @today.
  ///
  /// In tr, this message translates to:
  /// **'Bugün'**
  String get today;

  /// No description provided for @weekend.
  ///
  /// In tr, this message translates to:
  /// **'Hafta sonu'**
  String get weekend;

  /// No description provided for @holiday.
  ///
  /// In tr, this message translates to:
  /// **'Bayram'**
  String get holiday;

  /// No description provided for @shiftMorning.
  ///
  /// In tr, this message translates to:
  /// **'Sabah'**
  String get shiftMorning;

  /// No description provided for @shiftEvening.
  ///
  /// In tr, this message translates to:
  /// **'Akşam'**
  String get shiftEvening;

  /// No description provided for @shiftNight.
  ///
  /// In tr, this message translates to:
  /// **'Gece'**
  String get shiftNight;

  /// No description provided for @shiftOff.
  ///
  /// In tr, this message translates to:
  /// **'İzin'**
  String get shiftOff;

  /// No description provided for @shiftLeave.
  ///
  /// In tr, this message translates to:
  /// **'İzin'**
  String get shiftLeave;

  /// No description provided for @shiftSick.
  ///
  /// In tr, this message translates to:
  /// **'Rapor'**
  String get shiftSick;

  /// No description provided for @cellOffDay.
  ///
  /// In tr, this message translates to:
  /// **'İzin günü'**
  String get cellOffDay;

  /// No description provided for @legendLeave.
  ///
  /// In tr, this message translates to:
  /// **'İzin · rapor'**
  String get legendLeave;

  /// No description provided for @editLeave.
  ///
  /// In tr, this message translates to:
  /// **'Onaylı izin'**
  String get editLeave;

  /// No description provided for @dayOffSub.
  ///
  /// In tr, this message translates to:
  /// **'Haftalık izin günü'**
  String get dayOffSub;

  /// No description provided for @leaveSub.
  ///
  /// In tr, this message translates to:
  /// **'Talebin onaylandı'**
  String get leaveSub;

  /// No description provided for @factNoViolation.
  ///
  /// In tr, this message translates to:
  /// **'kural ihlali yok'**
  String get factNoViolation;

  /// No description provided for @turnedDownNotApplied.
  ///
  /// In tr, this message translates to:
  /// **'Bu değişiklik plana uygulanmadı.'**
  String get turnedDownNotApplied;

  /// No description provided for @turnedDownNoChange.
  ///
  /// In tr, this message translates to:
  /// **'Plan değişmedi.'**
  String get turnedDownNoChange;

  /// No description provided for @requestedChange.
  ///
  /// In tr, this message translates to:
  /// **'İstenen değişiklik'**
  String get requestedChange;

  /// No description provided for @morningLower.
  ///
  /// In tr, this message translates to:
  /// **'sabah'**
  String get morningLower;

  /// No description provided for @eveningLower.
  ///
  /// In tr, this message translates to:
  /// **'akşam'**
  String get eveningLower;

  /// No description provided for @nightLower.
  ///
  /// In tr, this message translates to:
  /// **'gece'**
  String get nightLower;

  /// No description provided for @allDayLower.
  ///
  /// In tr, this message translates to:
  /// **'tüm gün'**
  String get allDayLower;

  /// No description provided for @ownerLower.
  ///
  /// In tr, this message translates to:
  /// **'patron'**
  String get ownerLower;

  /// No description provided for @gapLower.
  ///
  /// In tr, this message translates to:
  /// **'eksik'**
  String get gapLower;

  /// No description provided for @floorUp.
  ///
  /// In tr, this message translates to:
  /// **'Üst kat'**
  String get floorUp;

  /// No description provided for @floorMid.
  ///
  /// In tr, this message translates to:
  /// **'Orta kat'**
  String get floorMid;

  /// No description provided for @floorLow.
  ///
  /// In tr, this message translates to:
  /// **'Alt kat'**
  String get floorLow;

  /// No description provided for @floorUpPlaces.
  ///
  /// In tr, this message translates to:
  /// **'karşılama · güvenlik · meydan · ofis'**
  String get floorUpPlaces;

  /// No description provided for @floorMidPlaces.
  ///
  /// In tr, this message translates to:
  /// **'restoran · bar · mutfak · akşam kasası'**
  String get floorMidPlaces;

  /// No description provided for @floorLowPlaces.
  ///
  /// In tr, this message translates to:
  /// **'plaj · şezlonglar · sabah kasası'**
  String get floorLowPlaces;

  /// No description provided for @weekNo.
  ///
  /// In tr, this message translates to:
  /// **'Hafta {n}'**
  String weekNo(int n);

  /// No description provided for @peakSeason.
  ///
  /// In tr, this message translates to:
  /// **'Sezonun zirvesi'**
  String get peakSeason;

  /// No description provided for @inSeason.
  ///
  /// In tr, this message translates to:
  /// **'Sezon'**
  String get inSeason;

  /// No description provided for @offSeason.
  ///
  /// In tr, this message translates to:
  /// **'Sezon dışı'**
  String get offSeason;

  /// No description provided for @statusDraft.
  ///
  /// In tr, this message translates to:
  /// **'Taslak'**
  String get statusDraft;

  /// No description provided for @statusPublished.
  ///
  /// In tr, this message translates to:
  /// **'Yayında'**
  String get statusPublished;

  /// No description provided for @prevWeek.
  ///
  /// In tr, this message translates to:
  /// **'Önceki hafta'**
  String get prevWeek;

  /// No description provided for @nextWeek.
  ///
  /// In tr, this message translates to:
  /// **'Sonraki hafta'**
  String get nextWeek;

  /// No description provided for @prevDay.
  ///
  /// In tr, this message translates to:
  /// **'Önceki gün'**
  String get prevDay;

  /// No description provided for @nextDay.
  ///
  /// In tr, this message translates to:
  /// **'Sonraki gün'**
  String get nextDay;

  /// No description provided for @publishToTeam.
  ///
  /// In tr, this message translates to:
  /// **'Ekibe yayınla'**
  String get publishToTeam;

  /// No description provided for @publishedToTeam.
  ///
  /// In tr, this message translates to:
  /// **'Ekipte yayında'**
  String get publishedToTeam;

  /// No description provided for @rebuildPlan.
  ///
  /// In tr, this message translates to:
  /// **'Planı yeniden kur'**
  String get rebuildPlan;

  /// No description provided for @buildPlan.
  ///
  /// In tr, this message translates to:
  /// **'Planı oluştur'**
  String get buildPlan;

  /// No description provided for @solvedNotice.
  ///
  /// In tr, this message translates to:
  /// **'Yeni plan kuruldu, taslak olarak kaydedildi.'**
  String get solvedNotice;

  /// No description provided for @publishedNotice.
  ///
  /// In tr, this message translates to:
  /// **'Plan ekibe yayınlandı.'**
  String get publishedNotice;

  /// No description provided for @publishBlocked.
  ///
  /// In tr, this message translates to:
  /// **'Kural ihlali olan plan yayınlanamaz. Önce işaretli hücreleri düzelt.'**
  String get publishBlocked;

  /// No description provided for @leadClean.
  ///
  /// In tr, this message translates to:
  /// **'Plan hazır, hiçbir kural çiğnenmiyor.'**
  String get leadClean;

  /// No description provided for @leadViolations.
  ///
  /// In tr, this message translates to:
  /// **'Planda {n} kural ihlali var.'**
  String leadViolations(int n);

  /// No description provided for @leadShort.
  ///
  /// In tr, this message translates to:
  /// **'{n} vardiyada kişi eksik ({where})'**
  String leadShort(int n, String where);

  /// No description provided for @leadOwner.
  ///
  /// In tr, this message translates to:
  /// **'{n} vardiyada kasaya patron geçiyor'**
  String leadOwner(int n);

  /// No description provided for @leadAllCovered.
  ///
  /// In tr, this message translates to:
  /// **'Her vardiya ihtiyacı kadar kişiyle dolu.'**
  String get leadAllCovered;

  /// No description provided for @weekdayEvenings.
  ///
  /// In tr, this message translates to:
  /// **'hafta içi akşamlar'**
  String get weekdayEvenings;

  /// No description provided for @statViolations.
  ///
  /// In tr, this message translates to:
  /// **'Kural ihlali'**
  String get statViolations;

  /// No description provided for @statViolationsNone.
  ///
  /// In tr, this message translates to:
  /// **'15 kuralın hepsi sağlandı'**
  String get statViolationsNone;

  /// No description provided for @statViolationsSome.
  ///
  /// In tr, this message translates to:
  /// **'yayından önce düzeltilmeli'**
  String get statViolationsSome;

  /// No description provided for @statHoursAll.
  ///
  /// In tr, this message translates to:
  /// **'Saat, herkes'**
  String get statHoursAll;

  /// No description provided for @statHoursMost.
  ///
  /// In tr, this message translates to:
  /// **'Saat, çoğunluk'**
  String get statHoursMost;

  /// No description provided for @statHoursNoOt.
  ///
  /// In tr, this message translates to:
  /// **'{n} kişi, fazla mesai yok'**
  String statHoursNoOt(int n);

  /// No description provided for @statHoursOt.
  ///
  /// In tr, this message translates to:
  /// **'{n} kişi fazla mesaide'**
  String statHoursOt(int n);

  /// No description provided for @statShort.
  ///
  /// In tr, this message translates to:
  /// **'Eksik vardiya'**
  String get statShort;

  /// No description provided for @statShortNone.
  ///
  /// In tr, this message translates to:
  /// **'her vardiya dolu'**
  String get statShortNone;

  /// No description provided for @statOwner.
  ///
  /// In tr, this message translates to:
  /// **'Patron kasada'**
  String get statOwner;

  /// No description provided for @statOwnerNone.
  ///
  /// In tr, this message translates to:
  /// **'kasa hep kasiyerde'**
  String get statOwnerNone;

  /// No description provided for @onFloorNow.
  ///
  /// In tr, this message translates to:
  /// **'Şu an sahada'**
  String get onFloorNow;

  /// No description provided for @onFloorSample.
  ///
  /// In tr, this message translates to:
  /// **'Örnek an'**
  String get onFloorSample;

  /// No description provided for @peopleOnFloors.
  ///
  /// In tr, this message translates to:
  /// **'{n} kişi, üç katta'**
  String peopleOnFloors(int n);

  /// No description provided for @emptyWeekTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu hafta için plan yok'**
  String get emptyWeekTitle;

  /// No description provided for @emptyWeekBody.
  ///
  /// In tr, this message translates to:
  /// **'Genetik algoritma ekibi, talep tablosunu ve 15 kuralı hesaba katarak haftayı kurar; kural denetçisi her vardiyayı ayrı kontrol eder. Plan önce taslak olur, sen onaylayınca ekibe yayınlanır.'**
  String get emptyWeekBody;

  /// No description provided for @emptyWeekNeedsTeam.
  ///
  /// In tr, this message translates to:
  /// **'İlk haftayı kurmak için patronu, iki kasiyeri, bir bulaşıkçıyı ve bir barmeni ekle.'**
  String get emptyWeekNeedsTeam;

  /// No description provided for @setUpTeam.
  ///
  /// In tr, this message translates to:
  /// **'Ekibi kur'**
  String get setUpTeam;

  /// No description provided for @emptyWeekEmployee.
  ///
  /// In tr, this message translates to:
  /// **'Plan henüz yayınlanmadı'**
  String get emptyWeekEmployee;

  /// No description provided for @emptyWeekEmployeeBody.
  ///
  /// In tr, this message translates to:
  /// **'Yönetici planı onaylayınca burada görünecek.'**
  String get emptyWeekEmployeeBody;

  /// No description provided for @rosterTitleA.
  ///
  /// In tr, this message translates to:
  /// **'Vardiya'**
  String get rosterTitleA;

  /// No description provided for @rosterTitleB.
  ///
  /// In tr, this message translates to:
  /// **'tablosu'**
  String get rosterTitleB;

  /// No description provided for @rosterSub.
  ///
  /// In tr, this message translates to:
  /// **'{n} kişi · patron planın dışında'**
  String rosterSub(int n);

  /// No description provided for @rosterHint.
  ///
  /// In tr, this message translates to:
  /// **'anahtar kişi · yoğun saat 13:30–16:30'**
  String get rosterHint;

  /// No description provided for @showPositions.
  ///
  /// In tr, this message translates to:
  /// **'Pozisyonları göster'**
  String get showPositions;

  /// No description provided for @filterAll.
  ///
  /// In tr, this message translates to:
  /// **'Tüm ekip'**
  String get filterAll;

  /// No description provided for @filterKitchen.
  ///
  /// In tr, this message translates to:
  /// **'Mutfak'**
  String get filterKitchen;

  /// No description provided for @filterFloor.
  ///
  /// In tr, this message translates to:
  /// **'Salon'**
  String get filterFloor;

  /// No description provided for @filterSupport.
  ///
  /// In tr, this message translates to:
  /// **'Destek'**
  String get filterSupport;

  /// No description provided for @groupKitchenBar.
  ///
  /// In tr, this message translates to:
  /// **'Mutfak ve bar'**
  String get groupKitchenBar;

  /// No description provided for @groupCashHost.
  ///
  /// In tr, this message translates to:
  /// **'Kasa ve karşılama'**
  String get groupCashHost;

  /// No description provided for @groupFloorPool.
  ///
  /// In tr, this message translates to:
  /// **'Salon ve garson-runner havuzu'**
  String get groupFloorPool;

  /// No description provided for @groupSupport.
  ///
  /// In tr, this message translates to:
  /// **'Destek'**
  String get groupSupport;

  /// No description provided for @peopleCount.
  ///
  /// In tr, this message translates to:
  /// **'{n} kişi'**
  String peopleCount(int n);

  /// No description provided for @team.
  ///
  /// In tr, this message translates to:
  /// **'Ekip'**
  String get team;

  /// No description provided for @hoursCol.
  ///
  /// In tr, this message translates to:
  /// **'Saat'**
  String get hoursCol;

  /// No description provided for @peopleVsNeed.
  ///
  /// In tr, this message translates to:
  /// **'kişi / ihtiyaç'**
  String get peopleVsNeed;

  /// No description provided for @validating.
  ///
  /// In tr, this message translates to:
  /// **'kurallar kontrol ediliyor'**
  String get validating;

  /// No description provided for @keyPerson.
  ///
  /// In tr, this message translates to:
  /// **'Anahtar kişi'**
  String get keyPerson;

  /// No description provided for @newcomer.
  ///
  /// In tr, this message translates to:
  /// **'Yeni'**
  String get newcomer;

  /// No description provided for @weekHoursTip.
  ///
  /// In tr, this message translates to:
  /// **'Haftalık {h} saat'**
  String weekHoursTip(String h);

  /// No description provided for @overtimeHours.
  ///
  /// In tr, this message translates to:
  /// **'{n} saat fazla mesai'**
  String overtimeHours(int n);

  /// No description provided for @editShift.
  ///
  /// In tr, this message translates to:
  /// **'Vardiya'**
  String get editShift;

  /// No description provided for @editPosition.
  ///
  /// In tr, this message translates to:
  /// **'Pozisyon ve kat'**
  String get editPosition;

  /// No description provided for @editOvertime.
  ///
  /// In tr, this message translates to:
  /// **'Fazla mesai'**
  String get editOvertime;

  /// No description provided for @editApply.
  ///
  /// In tr, this message translates to:
  /// **'Uygula ve kontrol et'**
  String get editApply;

  /// No description provided for @cancel.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç'**
  String get cancel;

  /// No description provided for @ownerAtRegister.
  ///
  /// In tr, this message translates to:
  /// **'Patron kasada'**
  String get ownerAtRegister;

  /// No description provided for @ownerAtRegisterNone.
  ///
  /// In tr, this message translates to:
  /// **'Bu hafta kasa hep kasiyerlerde, patronun kasaya geçmesi gerekmiyor.'**
  String get ownerAtRegisterNone;

  /// No description provided for @isOff.
  ///
  /// In tr, this message translates to:
  /// **'{names} izinli'**
  String isOff(String names);

  /// No description provided for @hoursShort.
  ///
  /// In tr, this message translates to:
  /// **'{n} saat'**
  String hoursShort(int n);

  /// No description provided for @weekCoverage.
  ///
  /// In tr, this message translates to:
  /// **'Haftanın kapsaması'**
  String get weekCoverage;

  /// No description provided for @noteQuoteFull.
  ///
  /// In tr, this message translates to:
  /// **'Her saat, her pozisyon dolu.'**
  String get noteQuoteFull;

  /// No description provided for @noteQuoteGap.
  ///
  /// In tr, this message translates to:
  /// **'Hafta boyunca {n} kişi-saat açık; {peak} tanesi yoğun saatte.'**
  String noteQuoteGap(int n, int peak);

  /// No description provided for @noteBodyGa.
  ///
  /// In tr, this message translates to:
  /// **'Genetik algoritma planı {s} saniyede kurdu.'**
  String noteBodyGa(String s);

  /// No description provided for @noteBodyOther.
  ///
  /// In tr, this message translates to:
  /// **'Planı {solver} yöntemi kurdu.'**
  String noteBodyOther(String solver);

  /// No description provided for @noteBodyClean.
  ///
  /// In tr, this message translates to:
  /// **'Kural denetçisi her vardiyayı ayrı ayrı kontrol etti, ihlal yok.'**
  String get noteBodyClean;

  /// No description provided for @noteBodyViolations.
  ///
  /// In tr, this message translates to:
  /// **'Kural denetçisi {n} ihlal buldu; işaretli hücrelerde.'**
  String noteBodyViolations(int n);

  /// No description provided for @noteBodyCost.
  ///
  /// In tr, this message translates to:
  /// **'Gerçek maliyet {real}, varsayımlarla toplam {total}.'**
  String noteBodyCost(String real, String total);

  /// No description provided for @tagGa.
  ///
  /// In tr, this message translates to:
  /// **'GENETİK ALGORİTMA'**
  String get tagGa;

  /// No description provided for @tagRules.
  ///
  /// In tr, this message translates to:
  /// **'15 KURAL'**
  String get tagRules;

  /// No description provided for @pendingRequest.
  ///
  /// In tr, this message translates to:
  /// **'Bekleyen talep'**
  String get pendingRequest;

  /// No description provided for @pendingRequestMore.
  ///
  /// In tr, this message translates to:
  /// **'Bekleyen talep · +{n}'**
  String pendingRequestMore(int n);

  /// No description provided for @stepUnderstand.
  ///
  /// In tr, this message translates to:
  /// **'Anla'**
  String get stepUnderstand;

  /// No description provided for @stepSolve.
  ///
  /// In tr, this message translates to:
  /// **'Çöz'**
  String get stepSolve;

  /// No description provided for @stepCheck.
  ///
  /// In tr, this message translates to:
  /// **'Doğrula'**
  String get stepCheck;

  /// No description provided for @stepExplain.
  ///
  /// In tr, this message translates to:
  /// **'Açıkla'**
  String get stepExplain;

  /// No description provided for @checkNotYet.
  ///
  /// In tr, this message translates to:
  /// **'Henüz kontrol edilmedi'**
  String get checkNotYet;

  /// No description provided for @checkClean.
  ///
  /// In tr, this message translates to:
  /// **'15 kuralın hepsi sağlandı'**
  String get checkClean;

  /// No description provided for @checkCleanHours.
  ///
  /// In tr, this message translates to:
  /// **'15 kuralın hepsi sağlandı · saatler 45\'i aşmıyor'**
  String get checkCleanHours;

  /// No description provided for @checkViolations.
  ///
  /// In tr, this message translates to:
  /// **'{n} kural ihlali var'**
  String checkViolations(int n);

  /// No description provided for @review.
  ///
  /// In tr, this message translates to:
  /// **'İncele'**
  String get review;

  /// No description provided for @approve.
  ///
  /// In tr, this message translates to:
  /// **'Onayla'**
  String get approve;

  /// No description provided for @intentAbsence.
  ///
  /// In tr, this message translates to:
  /// **'Gelemeyecek'**
  String get intentAbsence;

  /// No description provided for @intentLeave.
  ///
  /// In tr, this message translates to:
  /// **'İzin isteği'**
  String get intentLeave;

  /// No description provided for @intentSwap.
  ///
  /// In tr, this message translates to:
  /// **'Vardiya takası'**
  String get intentSwap;

  /// No description provided for @intentAvailability.
  ///
  /// In tr, this message translates to:
  /// **'Müsaitlik'**
  String get intentAvailability;

  /// No description provided for @intentOvertime.
  ///
  /// In tr, this message translates to:
  /// **'Ek mesai teklifi'**
  String get intentOvertime;

  /// No description provided for @intentLate.
  ///
  /// In tr, this message translates to:
  /// **'Geç kalacak'**
  String get intentLate;

  /// No description provided for @intentOther.
  ///
  /// In tr, this message translates to:
  /// **'Diğer'**
  String get intentOther;

  /// No description provided for @statusPending.
  ///
  /// In tr, this message translates to:
  /// **'Bekliyor'**
  String get statusPending;

  /// No description provided for @statusAwaitingCounterpart.
  ///
  /// In tr, this message translates to:
  /// **'Karşı tarafın onayında'**
  String get statusAwaitingCounterpart;

  /// No description provided for @statusCounterpartAccepted.
  ///
  /// In tr, this message translates to:
  /// **'Karşı taraf kabul etti'**
  String get statusCounterpartAccepted;

  /// No description provided for @statusAwaitingYou.
  ///
  /// In tr, this message translates to:
  /// **'Senin cevabını bekliyor'**
  String get statusAwaitingYou;

  /// No description provided for @statusYouAccepted.
  ///
  /// In tr, this message translates to:
  /// **'Kabul ettin, yönetici onayında'**
  String get statusYouAccepted;

  /// No description provided for @statusYouDeclined.
  ///
  /// In tr, this message translates to:
  /// **'Kabul etmedin'**
  String get statusYouDeclined;

  /// No description provided for @statusCounterpartDeclined.
  ///
  /// In tr, this message translates to:
  /// **'Karşı taraf kabul etmedi'**
  String get statusCounterpartDeclined;

  /// No description provided for @statusApproved.
  ///
  /// In tr, this message translates to:
  /// **'Onaylandı'**
  String get statusApproved;

  /// No description provided for @statusRejected.
  ///
  /// In tr, this message translates to:
  /// **'Reddedildi'**
  String get statusRejected;

  /// No description provided for @statusNeedsClarification.
  ///
  /// In tr, this message translates to:
  /// **'Netleştirilmeli'**
  String get statusNeedsClarification;

  /// No description provided for @sourceManager.
  ///
  /// In tr, this message translates to:
  /// **'yönetici girdi'**
  String get sourceManager;

  /// No description provided for @sourceApp.
  ///
  /// In tr, this message translates to:
  /// **'uygulama'**
  String get sourceApp;

  /// No description provided for @shiftOfDay.
  ///
  /// In tr, this message translates to:
  /// **'{shift} vardiyası'**
  String shiftOfDay(String shift);

  /// No description provided for @notParsedYet.
  ///
  /// In tr, this message translates to:
  /// **'Henüz çözümlenmedi'**
  String get notParsedYet;

  /// No description provided for @requestsTitleA.
  ///
  /// In tr, this message translates to:
  /// **'Talepler'**
  String get requestsTitleA;

  /// No description provided for @requestsTitleB.
  ///
  /// In tr, this message translates to:
  /// **'ve takaslar'**
  String get requestsTitleB;

  /// No description provided for @requestsLedeManager.
  ///
  /// In tr, this message translates to:
  /// **'WhatsApp\'tan gelen mesajı yapıştır ya da paylaş; dil modeli ne istendiğini anlar, motor planı onarır, kural denetçisi kontrol eder. Son kararı sen verirsin.'**
  String get requestsLedeManager;

  /// No description provided for @requestsLedeEmployee.
  ///
  /// In tr, this message translates to:
  /// **'İzin, takas ya da gelemeyeceğin bir gün için yaz. Takasta önce arkadaşın kabul eder, sonra yönetici onaylar.'**
  String get requestsLedeEmployee;

  /// No description provided for @openCount.
  ///
  /// In tr, this message translates to:
  /// **'{n} açık'**
  String openCount(int n);

  /// No description provided for @swapsToMe.
  ///
  /// In tr, this message translates to:
  /// **'Bana gelen takaslar'**
  String get swapsToMe;

  /// No description provided for @openRequests.
  ///
  /// In tr, this message translates to:
  /// **'Açık talepler'**
  String get openRequests;

  /// No description provided for @closedRequests.
  ///
  /// In tr, this message translates to:
  /// **'Kapananlar'**
  String get closedRequests;

  /// No description provided for @noOpenRequests.
  ///
  /// In tr, this message translates to:
  /// **'Açık talep yok.'**
  String get noOpenRequests;

  /// No description provided for @pickRequest.
  ///
  /// In tr, this message translates to:
  /// **'Soldan bir talep seç.'**
  String get pickRequest;

  /// No description provided for @newRequest.
  ///
  /// In tr, this message translates to:
  /// **'Yeni talep'**
  String get newRequest;

  /// No description provided for @fromWhatsApp.
  ///
  /// In tr, this message translates to:
  /// **'WhatsApp\'tan geldi'**
  String get fromWhatsApp;

  /// No description provided for @composerHintAndroid.
  ///
  /// In tr, this message translates to:
  /// **'WhatsApp\'ta mesaja uzun bas, Paylaş\'a dokun ve Vardiya\'yı seç; metin buraya gelir. Ya da yaz.'**
  String get composerHintAndroid;

  /// No description provided for @composerHintDesktop.
  ///
  /// In tr, this message translates to:
  /// **'WhatsApp\'taki mesajı kopyalayıp buraya yapıştır ya da yaz.'**
  String get composerHintDesktop;

  /// No description provided for @composerPlaceholder.
  ///
  /// In tr, this message translates to:
  /// **'ör. abi yarın gelemiyorum annem hastanede'**
  String get composerPlaceholder;

  /// No description provided for @sampleComposerPlaceholder.
  ///
  /// In tr, this message translates to:
  /// **'ör. abi yarın gelemiyorum annem hastanede'**
  String get sampleComposerPlaceholder;

  /// No description provided for @paste.
  ///
  /// In tr, this message translates to:
  /// **'Yapıştır'**
  String get paste;

  /// No description provided for @send.
  ///
  /// In tr, this message translates to:
  /// **'Gönder'**
  String get send;

  /// No description provided for @sender.
  ///
  /// In tr, this message translates to:
  /// **'Gönderen'**
  String get sender;

  /// No description provided for @pickSender.
  ///
  /// In tr, this message translates to:
  /// **'Gönderen kim?'**
  String get pickSender;

  /// No description provided for @senderIs.
  ///
  /// In tr, this message translates to:
  /// **'Gönderen: {name}'**
  String senderIs(String name);

  /// No description provided for @parsing.
  ///
  /// In tr, this message translates to:
  /// **'Dil modeli mesajı okuyor…'**
  String get parsing;

  /// No description provided for @checking.
  ///
  /// In tr, this message translates to:
  /// **'Motor planı onarıyor, denetçi kontrol ediyor…'**
  String get checking;

  /// No description provided for @approving.
  ///
  /// In tr, this message translates to:
  /// **'Yeni plan sürümü yazılıyor…'**
  String get approving;

  /// No description provided for @working.
  ///
  /// In tr, this message translates to:
  /// **'Çalışıyor…'**
  String get working;

  /// No description provided for @understood.
  ///
  /// In tr, this message translates to:
  /// **'Anlaşılan'**
  String get understood;

  /// No description provided for @confidence.
  ///
  /// In tr, this message translates to:
  /// **'güven %{n}'**
  String confidence(int n);

  /// No description provided for @parseNow.
  ///
  /// In tr, this message translates to:
  /// **'Çözümle'**
  String get parseNow;

  /// No description provided for @checkNow.
  ///
  /// In tr, this message translates to:
  /// **'Kontrol et'**
  String get checkNow;

  /// No description provided for @settings.
  ///
  /// In tr, this message translates to:
  /// **'Ayarlar'**
  String get settings;

  /// No description provided for @settingsTitleA.
  ///
  /// In tr, this message translates to:
  /// **'Ayarlar'**
  String get settingsTitleA;

  /// No description provided for @settingsTitleB.
  ///
  /// In tr, this message translates to:
  /// **'ve ekip'**
  String get settingsTitleB;

  /// No description provided for @business.
  ///
  /// In tr, this message translates to:
  /// **'İşletme'**
  String get business;

  /// No description provided for @save.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In tr, this message translates to:
  /// **'Kaydedildi.'**
  String get saved;

  /// No description provided for @shiftTimes.
  ///
  /// In tr, this message translates to:
  /// **'Vardiya saatleri'**
  String get shiftTimes;

  /// No description provided for @shiftTimesNote.
  ///
  /// In tr, this message translates to:
  /// **'İşletme ayarlarından gelir; şimdilik yalnız okunur.'**
  String get shiftTimesNote;

  /// No description provided for @overtimeRule.
  ///
  /// In tr, this message translates to:
  /// **'Fazla mesai günde en çok {n}, haftada {week}, sezonda kişi başı {cap} saat.'**
  String overtimeRule(int n, int week, int cap);

  /// No description provided for @addPerson.
  ///
  /// In tr, this message translates to:
  /// **'Kişi ekle'**
  String get addPerson;

  /// No description provided for @noAccount.
  ///
  /// In tr, this message translates to:
  /// **'hesabı yok'**
  String get noAccount;

  /// No description provided for @openAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hesap aç'**
  String get openAccount;

  /// No description provided for @accountCreated.
  ///
  /// In tr, this message translates to:
  /// **'{name} için hesap açıldı.'**
  String accountCreated(String name);

  /// No description provided for @deactivate.
  ///
  /// In tr, this message translates to:
  /// **'Planlamadan çıkar'**
  String get deactivate;

  /// No description provided for @confirmDeactivate.
  ///
  /// In tr, this message translates to:
  /// **'{name} planlamadan çıkarılsın mı?'**
  String confirmDeactivate(String name);

  /// No description provided for @deactivateNote.
  ///
  /// In tr, this message translates to:
  /// **'Personel kaydı saklanır. Daha sonra yeniden planlamaya alabilirsin.'**
  String get deactivateNote;

  /// No description provided for @activate.
  ///
  /// In tr, this message translates to:
  /// **'Planlamaya al'**
  String get activate;

  /// No description provided for @yourNamePerson.
  ///
  /// In tr, this message translates to:
  /// **'Ad'**
  String get yourNamePerson;

  /// No description provided for @role.
  ///
  /// In tr, this message translates to:
  /// **'Görev'**
  String get role;

  /// No description provided for @experience.
  ///
  /// In tr, this message translates to:
  /// **'Deneyim (1–3)'**
  String get experience;

  /// No description provided for @accountFor.
  ///
  /// In tr, this message translates to:
  /// **'{name} için hesap'**
  String accountFor(String name);

  /// No description provided for @accountNote.
  ///
  /// In tr, this message translates to:
  /// **'Çalışan bu e-posta ve parolayla girer; parolayı ona sen ilet.'**
  String get accountNote;

  /// No description provided for @firstPassword.
  ///
  /// In tr, this message translates to:
  /// **'Parola (en az 8 karakter)'**
  String get firstPassword;

  /// No description provided for @sampleBusinessName.
  ///
  /// In tr, this message translates to:
  /// **'Örnek Beach Club'**
  String get sampleBusinessName;

  /// No description provided for @roleChef.
  ///
  /// In tr, this message translates to:
  /// **'Şef'**
  String get roleChef;

  /// No description provided for @rolePool.
  ///
  /// In tr, this message translates to:
  /// **'Havuz'**
  String get rolePool;

  /// No description provided for @roleHr.
  ///
  /// In tr, this message translates to:
  /// **'İK · muhasebe'**
  String get roleHr;

  /// No description provided for @roleNightWatch.
  ///
  /// In tr, this message translates to:
  /// **'Gece bekçisi'**
  String get roleNightWatch;

  /// No description provided for @roleOwner.
  ///
  /// In tr, this message translates to:
  /// **'Patron'**
  String get roleOwner;

  /// No description provided for @roleSecurity.
  ///
  /// In tr, this message translates to:
  /// **'Güvenlik · depo'**
  String get roleSecurity;

  /// No description provided for @momentNight.
  ///
  /// In tr, this message translates to:
  /// **'gece'**
  String get momentNight;

  /// No description provided for @momentNightNote.
  ///
  /// In tr, this message translates to:
  /// **'gece nöbeti'**
  String get momentNightNote;

  /// No description provided for @ownerSleepsOnSite.
  ///
  /// In tr, this message translates to:
  /// **'Patron tesiste uyuyor'**
  String get ownerSleepsOnSite;

  /// No description provided for @ownerOnSite.
  ///
  /// In tr, this message translates to:
  /// **'Tesiste · patron'**
  String get ownerOnSite;

  /// No description provided for @jumpToSeason.
  ///
  /// In tr, this message translates to:
  /// **'Sezondan bir hafta aç'**
  String get jumpToSeason;

  /// No description provided for @switchLanguage.
  ///
  /// In tr, this message translates to:
  /// **'English'**
  String get switchLanguage;

  /// No description provided for @ownerTimeCost.
  ///
  /// In tr, this message translates to:
  /// **'kasaya bağlanma bedeli (maaş değil)'**
  String get ownerTimeCost;

  /// No description provided for @nightWatch.
  ///
  /// In tr, this message translates to:
  /// **'Gece nöbeti 21:30–05:00'**
  String get nightWatch;

  /// No description provided for @clarify.
  ///
  /// In tr, this message translates to:
  /// **'Netleştirme sorusu: {q}'**
  String clarify(String q);

  /// No description provided for @confirmClarification.
  ///
  /// In tr, this message translates to:
  /// **'Netleştir ve denetle'**
  String get confirmClarification;

  /// No description provided for @checkNeedsClarification.
  ///
  /// In tr, this message translates to:
  /// **'Talebi denetlemek için netleştirmeyi onayla.'**
  String get checkNeedsClarification;

  /// No description provided for @checkAndChange.
  ///
  /// In tr, this message translates to:
  /// **'Kontrol ve önerilen değişiklik'**
  String get checkAndChange;

  /// No description provided for @approvedChange.
  ///
  /// In tr, this message translates to:
  /// **'Onaylanan değişiklik'**
  String get approvedChange;

  /// No description provided for @checkNeedsDate.
  ///
  /// In tr, this message translates to:
  /// **'Talebi denetlemek için yukarıdan gün seç.'**
  String get checkNeedsDate;

  /// No description provided for @checkNeedsDateEmployee.
  ///
  /// In tr, this message translates to:
  /// **'Yöneticinin talebi denetleyebilmesi için tarih gerekli.'**
  String get checkNeedsDateEmployee;

  /// No description provided for @checkNoChange.
  ///
  /// In tr, this message translates to:
  /// **'Plan değişmiyor; kurallar sağlanıyor.'**
  String get checkNoChange;

  /// No description provided for @checkCleanN.
  ///
  /// In tr, this message translates to:
  /// **'{n} hücre değişiyor, 15 kuralın hepsi sağlanıyor.'**
  String checkCleanN(int n);

  /// No description provided for @approvedCleanN.
  ///
  /// In tr, this message translates to:
  /// **'{n} hücre değişti, 15 kuralın hepsi sağlandı.'**
  String approvedCleanN(int n);

  /// No description provided for @noPlanThatWeek.
  ///
  /// In tr, this message translates to:
  /// **'O haftanın planı henüz yok; onaylanırsa izin plan kurulurken hesaba katılır.'**
  String get noPlanThatWeek;

  /// No description provided for @explanation.
  ///
  /// In tr, this message translates to:
  /// **'Açıklama'**
  String get explanation;

  /// No description provided for @originalProposal.
  ///
  /// In tr, this message translates to:
  /// **'Neden önerildi?'**
  String get originalProposal;

  /// No description provided for @decline.
  ///
  /// In tr, this message translates to:
  /// **'Reddet'**
  String get decline;

  /// No description provided for @acceptSwap.
  ///
  /// In tr, this message translates to:
  /// **'Takası kabul et'**
  String get acceptSwap;

  /// No description provided for @reject.
  ///
  /// In tr, this message translates to:
  /// **'Reddet'**
  String get reject;

  /// No description provided for @approveAndApply.
  ///
  /// In tr, this message translates to:
  /// **'Onayla, planı güncelle'**
  String get approveAndApply;

  /// No description provided for @waitingCounterpart.
  ///
  /// In tr, this message translates to:
  /// **'Karşı tarafı bekliyor'**
  String get waitingCounterpart;

  /// No description provided for @decidedAt.
  ///
  /// In tr, this message translates to:
  /// **'Karar: {what}, {when}'**
  String decidedAt(String what, String when);

  /// No description provided for @change.
  ///
  /// In tr, this message translates to:
  /// **'Değiştir'**
  String get change;

  /// No description provided for @fieldIntent.
  ///
  /// In tr, this message translates to:
  /// **'İstek'**
  String get fieldIntent;

  /// No description provided for @fieldEmployee.
  ///
  /// In tr, this message translates to:
  /// **'Kişi'**
  String get fieldEmployee;

  /// No description provided for @fieldCounterpart.
  ///
  /// In tr, this message translates to:
  /// **'Takas edilen'**
  String get fieldCounterpart;

  /// No description provided for @fieldDate.
  ///
  /// In tr, this message translates to:
  /// **'Gün'**
  String get fieldDate;

  /// No description provided for @fieldShift.
  ///
  /// In tr, this message translates to:
  /// **'Vardiya'**
  String get fieldShift;

  /// No description provided for @fieldReason.
  ///
  /// In tr, this message translates to:
  /// **'Sebep'**
  String get fieldReason;

  /// No description provided for @shiftFromPlan.
  ///
  /// In tr, this message translates to:
  /// **'plandaki vardiyası'**
  String get shiftFromPlan;

  /// No description provided for @reasonSick.
  ///
  /// In tr, this message translates to:
  /// **'hastalık'**
  String get reasonSick;

  /// No description provided for @reasonFamily.
  ///
  /// In tr, this message translates to:
  /// **'aile'**
  String get reasonFamily;

  /// No description provided for @reasonPersonal.
  ///
  /// In tr, this message translates to:
  /// **'kişisel'**
  String get reasonPersonal;

  /// No description provided for @reasonOther.
  ///
  /// In tr, this message translates to:
  /// **'diğer'**
  String get reasonOther;

  /// No description provided for @noPublishedPlan.
  ///
  /// In tr, this message translates to:
  /// **'Bu hafta için yayınlanmış plan yok.'**
  String get noPublishedPlan;

  /// No description provided for @notOnPublishedRoster.
  ///
  /// In tr, this message translates to:
  /// **'Bu haftanın yayınlanan planında henüz vardiyan yok.'**
  String get notOnPublishedRoster;

  /// No description provided for @noPlanYet.
  ///
  /// In tr, this message translates to:
  /// **'Henüz plan yok.'**
  String get noPlanYet;

  /// No description provided for @allPositionsFilled.
  ///
  /// In tr, this message translates to:
  /// **'Tüm pozisyonlar dolu'**
  String get allPositionsFilled;

  /// No description provided for @ownerAtRegisterNow.
  ///
  /// In tr, this message translates to:
  /// **'Patron kasada'**
  String get ownerAtRegisterNow;

  /// No description provided for @ownerRegister.
  ///
  /// In tr, this message translates to:
  /// **'Kasa · patron'**
  String get ownerRegister;

  /// No description provided for @missing.
  ///
  /// In tr, this message translates to:
  /// **'Eksik'**
  String get missing;

  /// No description provided for @momentPeak.
  ///
  /// In tr, this message translates to:
  /// **'yoğun'**
  String get momentPeak;

  /// No description provided for @momentMorning.
  ///
  /// In tr, this message translates to:
  /// **'sabah'**
  String get momentMorning;

  /// No description provided for @momentEvening.
  ///
  /// In tr, this message translates to:
  /// **'akşam'**
  String get momentEvening;

  /// No description provided for @momentPeakNote.
  ///
  /// In tr, this message translates to:
  /// **'iki vardiya birlikte'**
  String get momentPeakNote;

  /// No description provided for @momentMorningNote.
  ///
  /// In tr, this message translates to:
  /// **'sabah vardiyası'**
  String get momentMorningNote;

  /// No description provided for @momentEveningNote.
  ///
  /// In tr, this message translates to:
  /// **'akşam vardiyası'**
  String get momentEveningNote;

  /// No description provided for @peopleOnSite.
  ///
  /// In tr, this message translates to:
  /// **'{n} kişi sahada'**
  String peopleOnSite(int n);

  /// No description provided for @whoA.
  ///
  /// In tr, this message translates to:
  /// **'Kim'**
  String get whoA;

  /// No description provided for @whoB.
  ///
  /// In tr, this message translates to:
  /// **'nerede'**
  String get whoB;

  /// No description provided for @whoLede.
  ///
  /// In tr, this message translates to:
  /// **'Saati kaydır, katlara kimin hangi pozisyonda olduğuna bak. Eksik pozisyonlar kırmızı, patron kasadaysa turuncu.'**
  String get whoLede;

  /// No description provided for @floorEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Bu saatte kimse yok.'**
  String get floorEmpty;

  /// No description provided for @hoursTitleB.
  ///
  /// In tr, this message translates to:
  /// **'saat'**
  String get hoursTitleB;

  /// No description provided for @hoursLede.
  ///
  /// In tr, this message translates to:
  /// **'Haftalık normal süre 45 saat; fazla mesai haftada en çok {week} saat, sezon boyunca kişi başı {cap} saat.'**
  String hoursLede(int week, int cap);

  /// No description provided for @staffN.
  ///
  /// In tr, this message translates to:
  /// **'{n} kişi'**
  String staffN(int n);

  /// No description provided for @hStatOver.
  ///
  /// In tr, this message translates to:
  /// **'45 saati aşan'**
  String get hStatOver;

  /// No description provided for @hStatOverNone.
  ///
  /// In tr, this message translates to:
  /// **'herkes 45 saatte'**
  String get hStatOverNone;

  /// No description provided for @hStatOverSome.
  ///
  /// In tr, this message translates to:
  /// **'fazla mesai yazılacak'**
  String get hStatOverSome;

  /// No description provided for @hStatWeekOt.
  ///
  /// In tr, this message translates to:
  /// **'Fazla mesai saati'**
  String get hStatWeekOt;

  /// No description provided for @hStatSeasonMax.
  ///
  /// In tr, this message translates to:
  /// **'Sezonda en yüksek'**
  String get hStatSeasonMax;

  /// No description provided for @hStatCap.
  ///
  /// In tr, this message translates to:
  /// **'tavan {cap} saat'**
  String hStatCap(int cap);

  /// No description provided for @hStatNearCap.
  ///
  /// In tr, this message translates to:
  /// **'Tavana yakın'**
  String get hStatNearCap;

  /// No description provided for @hStatNearCapNote.
  ///
  /// In tr, this message translates to:
  /// **'tavanın %80\'i üstü'**
  String get hStatNearCapNote;

  /// No description provided for @hoursCardA.
  ///
  /// In tr, this message translates to:
  /// **'Haftalık'**
  String get hoursCardA;

  /// No description provided for @hoursCardB.
  ///
  /// In tr, this message translates to:
  /// **'saatler'**
  String get hoursCardB;

  /// No description provided for @legendNormal.
  ///
  /// In tr, this message translates to:
  /// **'normal'**
  String get legendNormal;

  /// No description provided for @legendOvertime.
  ///
  /// In tr, this message translates to:
  /// **'fazla mesai'**
  String get legendOvertime;

  /// No description provided for @legendSeason.
  ///
  /// In tr, this message translates to:
  /// **'sezon / 270'**
  String get legendSeason;

  /// No description provided for @hoursUnit.
  ///
  /// In tr, this message translates to:
  /// **'saat'**
  String get hoursUnit;

  /// No description provided for @seasonOf.
  ///
  /// In tr, this message translates to:
  /// **'sezon {h} / {cap}'**
  String seasonOf(String h, int cap);

  /// No description provided for @hoursWarn.
  ///
  /// In tr, this message translates to:
  /// **'Fazla mesai sınırına dikkat'**
  String get hoursWarn;

  /// No description provided for @fatigueBadge.
  ///
  /// In tr, this message translates to:
  /// **'Yorgunluk {score} · {level}'**
  String fatigueBadge(int score, String level);

  /// No description provided for @fatigueLow.
  ///
  /// In tr, this message translates to:
  /// **'düşük'**
  String get fatigueLow;

  /// No description provided for @fatigueMedium.
  ///
  /// In tr, this message translates to:
  /// **'orta'**
  String get fatigueMedium;

  /// No description provided for @fatigueHigh.
  ///
  /// In tr, this message translates to:
  /// **'yüksek'**
  String get fatigueHigh;

  /// No description provided for @fatigueInputs.
  ///
  /// In tr, this message translates to:
  /// **'{h} saat · üst üste {days} gün · {late} akşam veya gece vardiyası'**
  String fatigueInputs(String h, int days, int late);

  /// No description provided for @fatigueHoursAndRun.
  ///
  /// In tr, this message translates to:
  /// **'Çalışma saatleri uzun ve üst üste çok gün çalışılmış.'**
  String get fatigueHoursAndRun;

  /// No description provided for @fatigueHoursAndLate.
  ///
  /// In tr, this message translates to:
  /// **'Çalışma saatleri uzun ve akşam veya gece vardiyası çok.'**
  String get fatigueHoursAndLate;

  /// No description provided for @fatigueLightHours.
  ///
  /// In tr, this message translates to:
  /// **'Bu hafta az saat çalışılmış.'**
  String get fatigueLightHours;

  /// No description provided for @fatigueNormalAndFew.
  ///
  /// In tr, this message translates to:
  /// **'Çalışma saati normal haftaya yakın veya daha az. Geç vardiya az.'**
  String get fatigueNormalAndFew;

  /// No description provided for @fatigueNormalAndShort.
  ///
  /// In tr, this message translates to:
  /// **'Çalışma saati normal haftaya yakın veya daha az. Üst üste az gün çalışılmış.'**
  String get fatigueNormalAndShort;

  /// No description provided for @fatigueLongRun.
  ///
  /// In tr, this message translates to:
  /// **'Üst üste çok gün çalışılmış.'**
  String get fatigueLongRun;

  /// No description provided for @fatigueManyLate.
  ///
  /// In tr, this message translates to:
  /// **'Akşam veya gece vardiyası çok.'**
  String get fatigueManyLate;

  /// No description provided for @fatigueHighHours.
  ///
  /// In tr, this message translates to:
  /// **'Çalışma saatleri uzun. Üst üste çalışılan gün ve geç vardiya sayısı az.'**
  String get fatigueHighHours;

  /// No description provided for @weeksN.
  ///
  /// In tr, this message translates to:
  /// **'{n} hafta'**
  String weeksN(int n);

  /// No description provided for @currencyTry.
  ///
  /// In tr, this message translates to:
  /// **'TL'**
  String get currencyTry;

  /// No description provided for @reportsTitleA.
  ///
  /// In tr, this message translates to:
  /// **'Hafta'**
  String get reportsTitleA;

  /// No description provided for @reportsTitleB.
  ///
  /// In tr, this message translates to:
  /// **'ve sezon'**
  String get reportsTitleB;

  /// No description provided for @reportsLede.
  ///
  /// In tr, this message translates to:
  /// **'Motor her planı aynı değerlendiriciyle puanlar. Gerçek maliyet (fazla mesai, gece primi) ile varsayıma dayanan karşılıklar (eksik personel, patronun kasaya bağlandığı zaman) ayrı tutulur.'**
  String get reportsLede;

  /// No description provided for @thisWeek.
  ///
  /// In tr, this message translates to:
  /// **'Bu hafta'**
  String get thisWeek;

  /// No description provided for @noEvaluation.
  ///
  /// In tr, this message translates to:
  /// **'Bu sürüm için değerlendirme yok.'**
  String get noEvaluation;

  /// No description provided for @mViolations.
  ///
  /// In tr, this message translates to:
  /// **'Kural ihlali'**
  String get mViolations;

  /// No description provided for @mViolationsNote.
  ///
  /// In tr, this message translates to:
  /// **'yasal ve işletme kuralları'**
  String get mViolationsNote;

  /// No description provided for @mUnderstaffed.
  ///
  /// In tr, this message translates to:
  /// **'Eksik personel'**
  String get mUnderstaffed;

  /// No description provided for @mUnderstaffedNote.
  ///
  /// In tr, this message translates to:
  /// **'{h} saati yoğun saatte'**
  String mUnderstaffedNote(String h);

  /// No description provided for @mOwnerCash.
  ///
  /// In tr, this message translates to:
  /// **'Patron kasada'**
  String get mOwnerCash;

  /// No description provided for @mOvertime.
  ///
  /// In tr, this message translates to:
  /// **'Fazla mesai'**
  String get mOvertime;

  /// No description provided for @mTurnarounds.
  ///
  /// In tr, this message translates to:
  /// **'Akşamdan sabaha'**
  String get mTurnarounds;

  /// No description provided for @mTurnaroundsNote.
  ///
  /// In tr, this message translates to:
  /// **'11 saat dinlenmeyle dönüş'**
  String get mTurnaroundsNote;

  /// No description provided for @mMaxWeek.
  ///
  /// In tr, this message translates to:
  /// **'En uzun hafta'**
  String get mMaxWeek;

  /// No description provided for @mMaxWeekNote.
  ///
  /// In tr, this message translates to:
  /// **'tek kişinin haftalık saati'**
  String get mMaxWeekNote;

  /// No description provided for @mRealCost.
  ///
  /// In tr, this message translates to:
  /// **'Gerçek maliyet'**
  String get mRealCost;

  /// No description provided for @mRealCostNote.
  ///
  /// In tr, this message translates to:
  /// **'fazla mesai + gece primi'**
  String get mRealCostNote;

  /// No description provided for @mObjective.
  ///
  /// In tr, this message translates to:
  /// **'Toplam puan'**
  String get mObjective;

  /// No description provided for @mObjectiveNote.
  ///
  /// In tr, this message translates to:
  /// **'varsayımlar dahil, TL karşılığı'**
  String get mObjectiveNote;

  /// No description provided for @hoursValue.
  ///
  /// In tr, this message translates to:
  /// **'{h} saat'**
  String hoursValue(String h);

  /// No description provided for @seasonSoFar.
  ///
  /// In tr, this message translates to:
  /// **'Sezon'**
  String get seasonSoFar;

  /// No description provided for @publishedWeeks.
  ///
  /// In tr, this message translates to:
  /// **'yayınlanan haftalar'**
  String get publishedWeeks;

  /// No description provided for @sRealCost.
  ///
  /// In tr, this message translates to:
  /// **'gerçek maliyet'**
  String get sRealCost;

  /// No description provided for @sOvertime.
  ///
  /// In tr, this message translates to:
  /// **'fazla mesai'**
  String get sOvertime;

  /// No description provided for @sOwnerCash.
  ///
  /// In tr, this message translates to:
  /// **'patronun kasaya bağlanma bedeli (maaş değil)'**
  String get sOwnerCash;

  /// No description provided for @sUnderstaffed.
  ///
  /// In tr, this message translates to:
  /// **'eksik personel'**
  String get sUnderstaffed;

  /// No description provided for @weeklyCostChart.
  ///
  /// In tr, this message translates to:
  /// **'Haftalık puan (TL)'**
  String get weeklyCostChart;

  /// No description provided for @legendReal.
  ///
  /// In tr, this message translates to:
  /// **'gerçek'**
  String get legendReal;

  /// No description provided for @legendAssumed.
  ///
  /// In tr, this message translates to:
  /// **'varsayım'**
  String get legendAssumed;

  /// No description provided for @costNote.
  ///
  /// In tr, this message translates to:
  /// **'Patron maaş almaz; kasada geçen saati, başka işe ayıramadığı zamanın bedeli olarak saatte {rate} değerlenir. Eksik personel pozisyonun önemine göre değerlenir; hepsi işletme ayarlarından gelir.'**
  String costNote(String rate);

  /// No description provided for @hello.
  ///
  /// In tr, this message translates to:
  /// **'Merhaba {name}'**
  String hello(String name);

  /// No description provided for @myWeekA.
  ///
  /// In tr, this message translates to:
  /// **'Benim'**
  String get myWeekA;

  /// No description provided for @myWeekB.
  ///
  /// In tr, this message translates to:
  /// **'haftam'**
  String get myWeekB;

  /// No description provided for @myHours.
  ///
  /// In tr, this message translates to:
  /// **'Saatlerim'**
  String get myHours;

  /// No description provided for @noOvertimeThisWeek.
  ///
  /// In tr, this message translates to:
  /// **'Bu hafta fazla mesai yok.'**
  String get noOvertimeThisWeek;

  /// No description provided for @overtimeThisWeek.
  ///
  /// In tr, this message translates to:
  /// **'Bu hafta {n} saat fazla mesai · {money}'**
  String overtimeThisWeek(int n, String money);

  /// No description provided for @myRequests.
  ///
  /// In tr, this message translates to:
  /// **'Taleplerim'**
  String get myRequests;

  /// No description provided for @noRequestsYet.
  ///
  /// In tr, this message translates to:
  /// **'Henüz talebin yok.'**
  String get noRequestsYet;

  /// No description provided for @swapAsksYou.
  ///
  /// In tr, this message translates to:
  /// **'{name} seninle vardiya değişmek istiyor'**
  String swapAsksYou(String name);

  /// No description provided for @signIn.
  ///
  /// In tr, this message translates to:
  /// **'Giriş yap'**
  String get signIn;

  /// No description provided for @signUpManager.
  ///
  /// In tr, this message translates to:
  /// **'Yönetici kaydı'**
  String get signUpManager;

  /// No description provided for @yourName.
  ///
  /// In tr, this message translates to:
  /// **'Adın'**
  String get yourName;

  /// No description provided for @businessName.
  ///
  /// In tr, this message translates to:
  /// **'İşletmenin adı'**
  String get businessName;

  /// No description provided for @email.
  ///
  /// In tr, this message translates to:
  /// **'E-posta'**
  String get email;

  /// No description provided for @password.
  ///
  /// In tr, this message translates to:
  /// **'Parola'**
  String get password;

  /// No description provided for @fillAll.
  ///
  /// In tr, this message translates to:
  /// **'Tüm alanları doldur.'**
  String get fillAll;

  /// No description provided for @passwordShort.
  ///
  /// In tr, this message translates to:
  /// **'Parola en az 8 karakter olmalı.'**
  String get passwordShort;

  /// No description provided for @startWithSample.
  ///
  /// In tr, this message translates to:
  /// **'Örnek ekiple başla'**
  String get startWithSample;

  /// No description provided for @startWithSampleNote.
  ///
  /// In tr, this message translates to:
  /// **'Kurgu beach club ekibi eklenir. İstersen boş bir ekiple başlayıp kendi çalışanlarını ekleyebilirsin.'**
  String get startWithSampleNote;

  /// No description provided for @createBusiness.
  ///
  /// In tr, this message translates to:
  /// **'İşletmeyi aç'**
  String get createBusiness;

  /// No description provided for @sampleModeTitle.
  ///
  /// In tr, this message translates to:
  /// **'Örnek mod'**
  String get sampleModeTitle;

  /// No description provided for @sampleModeBody.
  ///
  /// In tr, this message translates to:
  /// **'Sunucu adresi verilmedi; uygulama örnek beach club verisiyle çalışıyor. Çalışan olarak girmek için e-postaya adını yaz (ör. kaan@ornek).'**
  String get sampleModeBody;

  /// No description provided for @tryAsManager.
  ///
  /// In tr, this message translates to:
  /// **'Yönetici olarak dene'**
  String get tryAsManager;

  /// No description provided for @tryAsEmployee.
  ///
  /// In tr, this message translates to:
  /// **'Çalışan ({name}) olarak dene'**
  String tryAsEmployee(String name);

  /// No description provided for @signInTitleA.
  ///
  /// In tr, this message translates to:
  /// **'Hafta'**
  String get signInTitleA;

  /// No description provided for @signInTitleB.
  ///
  /// In tr, this message translates to:
  /// **'kendini kursun'**
  String get signInTitleB;

  /// No description provided for @signInLede.
  ///
  /// In tr, this message translates to:
  /// **'Ekipten gelen mesajları dil modeli anlar, genetik algoritma haftayı kurar, kural denetçisi her vardiyayı kontrol eder. Onay her zaman yöneticide.'**
  String get signInLede;

  /// No description provided for @errEngineUnreachable.
  ///
  /// In tr, this message translates to:
  /// **'Planlama motoruna ulaşılamadı.'**
  String get errEngineUnreachable;

  /// No description provided for @errSessionExpired.
  ///
  /// In tr, this message translates to:
  /// **'Oturumun süresi dolmuş, yeniden giriş yap.'**
  String get errSessionExpired;

  /// No description provided for @errManagerOnly.
  ///
  /// In tr, this message translates to:
  /// **'Bu işlem yalnız yöneticiye açık.'**
  String get errManagerOnly;

  /// No description provided for @errSolveLimit.
  ///
  /// In tr, this message translates to:
  /// **'Bu saat için plan oluşturma sınırına ulaşıldı. Biraz sonra yeniden dene.'**
  String get errSolveLimit;

  /// No description provided for @errLlmLimit.
  ///
  /// In tr, this message translates to:
  /// **'Dil modelinin bugünkü kullanım sınırı doldu. Yarın yeniden dene.'**
  String get errLlmLimit;

  /// No description provided for @errEngine.
  ///
  /// In tr, this message translates to:
  /// **'Planlama motoru bu işlemi tamamlayamadı. Yeniden dene.'**
  String get errEngine;

  /// No description provided for @errSolve.
  ///
  /// In tr, this message translates to:
  /// **'Plan oluşturulamadı. Yeniden dene.'**
  String get errSolve;

  /// No description provided for @errParseRequest.
  ///
  /// In tr, this message translates to:
  /// **'Dil modeli bu mesajı okuyamadı. Yeniden dene.'**
  String get errParseRequest;

  /// No description provided for @errCheckPlan.
  ///
  /// In tr, this message translates to:
  /// **'Plan denetlenemedi. Yeniden dene.'**
  String get errCheckPlan;

  /// No description provided for @errDuplicateStaffName.
  ///
  /// In tr, this message translates to:
  /// **'Aktif ekipte aynı adı taşıyan iki kişi var. Ayarlar\'dan ekibi kontrol et.'**
  String get errDuplicateStaffName;

  /// No description provided for @errServerUnreachable.
  ///
  /// In tr, this message translates to:
  /// **'Sunucuya ulaşılamadı. Bağlantını kontrol et.'**
  String get errServerUnreachable;

  /// No description provided for @errWrongLogin.
  ///
  /// In tr, this message translates to:
  /// **'E-posta ya da parola yanlış.'**
  String get errWrongLogin;

  /// No description provided for @credentialsRequired.
  ///
  /// In tr, this message translates to:
  /// **'E-posta ve parola gerekli.'**
  String get credentialsRequired;

  /// No description provided for @errBadRequest.
  ///
  /// In tr, this message translates to:
  /// **'İstek reddedildi. Girdiğin bilgileri kontrol et.'**
  String get errBadRequest;

  /// No description provided for @errForbidden.
  ///
  /// In tr, this message translates to:
  /// **'Bu işlem için yetkin yok.'**
  String get errForbidden;

  /// No description provided for @errNotFound.
  ///
  /// In tr, this message translates to:
  /// **'Kayıt bulunamadı.'**
  String get errNotFound;

  /// No description provided for @errServer.
  ///
  /// In tr, this message translates to:
  /// **'Sunucu bu işlemi tamamlayamadı. Yeniden dene.'**
  String get errServer;

  /// No description provided for @errNoSession.
  ///
  /// In tr, this message translates to:
  /// **'Oturum yok.'**
  String get errNoSession;

  /// No description provided for @errPlanChanged.
  ///
  /// In tr, this message translates to:
  /// **'Plan bu arada değişti. Talep yeni plana göre yeniden kontrol edildi; sonucu görüp yeniden onayla.'**
  String get errPlanChanged;

  /// No description provided for @navFloorsShort.
  ///
  /// In tr, this message translates to:
  /// **'Kim nerede'**
  String get navFloorsShort;

  /// No description provided for @floorUpShort.
  ///
  /// In tr, this message translates to:
  /// **'Üst kat'**
  String get floorUpShort;

  /// No description provided for @floorMidShort.
  ///
  /// In tr, this message translates to:
  /// **'Orta kat'**
  String get floorMidShort;

  /// No description provided for @floorLowShort.
  ///
  /// In tr, this message translates to:
  /// **'Alt kat'**
  String get floorLowShort;

  /// No description provided for @hoursAbbr.
  ///
  /// In tr, this message translates to:
  /// **'s'**
  String get hoursAbbr;
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  Future<L10n> load(Locale locale) {
    return SynchronousFuture<L10n>(lookupL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_L10nDelegate old) => false;
}

L10n lookupL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return L10nEn();
    case 'tr':
      return L10nTr();
  }

  throw FlutterError(
    'L10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
