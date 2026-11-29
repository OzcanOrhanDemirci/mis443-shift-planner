// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class L10nEn extends L10n {
  L10nEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Shift Planner';

  @override
  String get courseLine => 'MIS443 course project';

  @override
  String get navPlan => 'Weekly plan';

  @override
  String get navPlanShort => 'Plan';

  @override
  String get navFloors => 'Who\'s where';

  @override
  String get navRequests => 'Requests';

  @override
  String get navTeam => 'Team';

  @override
  String get navReports => 'Reports';

  @override
  String get navMyWeek => 'My week';

  @override
  String get notifications => 'Requests';

  @override
  String get live => 'LIVE';

  @override
  String get liveSample => 'SAMPLE WEEK';

  @override
  String get roleManager => 'Manager';

  @override
  String get roleEmployee => 'Employee';

  @override
  String get signOut => 'Sign out';

  @override
  String footerPlanVersion(int n) {
    return 'Plan v$n';
  }

  @override
  String footerUpdated(String when) {
    return 'last change $when';
  }

  @override
  String get footerSampleMode => 'sample data, no server';

  @override
  String get dMon => 'Mon';

  @override
  String get dTue => 'Tue';

  @override
  String get dWed => 'Wed';

  @override
  String get dThu => 'Thu';

  @override
  String get dFri => 'Fri';

  @override
  String get dSat => 'Sat';

  @override
  String get dSun => 'Sun';

  @override
  String get dlMon => 'Monday';

  @override
  String get dlTue => 'Tuesday';

  @override
  String get dlWed => 'Wednesday';

  @override
  String get dlThu => 'Thursday';

  @override
  String get dlFri => 'Friday';

  @override
  String get dlSat => 'Saturday';

  @override
  String get dlSun => 'Sunday';

  @override
  String get today => 'Today';

  @override
  String get weekend => 'Weekend';

  @override
  String get holiday => 'Holiday';

  @override
  String get shiftMorning => 'Morning';

  @override
  String get shiftEvening => 'Evening';

  @override
  String get shiftNight => 'Night';

  @override
  String get shiftOff => 'Day off';

  @override
  String get shiftLeave => 'Leave';

  @override
  String get shiftSick => 'Sick leave';

  @override
  String get cellOffDay => 'Day off';

  @override
  String get legendLeave => 'Leave · sick';

  @override
  String get editLeave => 'Approved leave';

  @override
  String get dayOffSub => 'Weekly day off';

  @override
  String get leaveSub => 'Your request was approved';

  @override
  String get factNoViolation => 'no rule is broken';

  @override
  String get turnedDownNotApplied => 'This change was not applied to the plan.';

  @override
  String get turnedDownNoChange => 'The plan did not change.';

  @override
  String get requestedChange => 'Requested change';

  @override
  String get morningLower => 'morning';

  @override
  String get eveningLower => 'evening';

  @override
  String get nightLower => 'night';

  @override
  String get allDayLower => 'all day';

  @override
  String get ownerLower => 'owner';

  @override
  String get gapLower => 'short-staffed';

  @override
  String get floorUp => 'Upper floor';

  @override
  String get floorMid => 'Middle floor';

  @override
  String get floorLow => 'Lower floor';

  @override
  String get floorUpPlaces => 'reception · security · grounds · office';

  @override
  String get floorMidPlaces => 'restaurant · bar · kitchen · register';

  @override
  String get floorLowPlaces => 'beach · loungers · morning register';

  @override
  String weekNo(int n) {
    return 'Week $n';
  }

  @override
  String get peakSeason => 'Peak season';

  @override
  String get inSeason => 'Season';

  @override
  String get offSeason => 'Off season';

  @override
  String get statusDraft => 'Draft';

  @override
  String get statusPublished => 'Published';

  @override
  String get prevWeek => 'Previous week';

  @override
  String get nextWeek => 'Next week';

  @override
  String get prevDay => 'Previous day';

  @override
  String get nextDay => 'Next day';

  @override
  String get publishToTeam => 'Publish to team';

  @override
  String get publishedToTeam => 'Published to team';

  @override
  String get rebuildPlan => 'Rebuild plan';

  @override
  String get buildPlan => 'Build plan';

  @override
  String get solvedNotice => 'New plan built and saved as a draft.';

  @override
  String get publishedNotice => 'Plan published to the team.';

  @override
  String get publishBlocked =>
      'A plan that breaks a rule cannot be published. Fix the marked cells first.';

  @override
  String get leadClean => 'The plan is ready and breaks no rule.';

  @override
  String leadViolations(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'The plan breaks $n rules.',
      one: 'The plan breaks 1 rule.',
    );
    return '$_temp0';
  }

  @override
  String leadShort(int n, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n shifts are short of staff ($where)',
      one: '1 shift is short of staff ($where)',
    );
    return '$_temp0';
  }

  @override
  String leadOwner(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'the owner covers the register on $n shifts',
      one: 'the owner covers the register on 1 shift',
    );
    return '$_temp0';
  }

  @override
  String get leadAllCovered => 'Every shift is fully staffed.';

  @override
  String get weekdayEvenings => 'weekday evenings';

  @override
  String get statViolations => 'Rule violations';

  @override
  String get statViolationsNone => 'all 15 rules hold';

  @override
  String get statViolationsSome => 'fix before publishing';

  @override
  String get statHoursAll => 'Hours, everyone';

  @override
  String get statHoursMost => 'Hours, most staff';

  @override
  String statHoursNoOt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n people, no overtime',
      one: '1 person, no overtime',
    );
    return '$_temp0';
  }

  @override
  String statHoursOt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n people on overtime',
      one: '1 person on overtime',
    );
    return '$_temp0';
  }

  @override
  String get statShort => 'Short-staffed';

  @override
  String get statShortNone => 'every shift staffed';

  @override
  String get statOwner => 'Owner at register';

  @override
  String get statOwnerNone => 'cashiers cover the register';

  @override
  String get onFloorNow => 'On the floor now';

  @override
  String get onFloorSample => 'Sample moment';

  @override
  String peopleOnFloors(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n people on three floors',
      one: '1 person on three floors',
    );
    return '$_temp0';
  }

  @override
  String get emptyWeekTitle => 'No plan for this week';

  @override
  String get emptyWeekBody =>
      'The genetic algorithm builds the week from the staff, the demand table and the 15 rules; the rule checker checks every shift. The plan starts as a draft and reaches the team when you publish it.';

  @override
  String get emptyWeekNeedsTeam =>
      'Add the owner, two people for the register, one for dishes and one for the bar. Then you can build your first week.';

  @override
  String get setUpTeam => 'Set up team';

  @override
  String get emptyWeekEmployee => 'The plan is not published yet';

  @override
  String get emptyWeekEmployeeBody =>
      'It shows here once the manager approves it.';

  @override
  String get rosterTitleA => 'Shift';

  @override
  String get rosterTitleB => 'roster';

  @override
  String rosterSub(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n people · the owner is not planned',
      one: '1 person · the owner is not planned',
    );
    return '$_temp0';
  }

  @override
  String get rosterHint => 'key person · peak 13:30–16:30';

  @override
  String get showPositions => 'Show positions';

  @override
  String get filterAll => 'Everyone';

  @override
  String get filterKitchen => 'Kitchen';

  @override
  String get filterFloor => 'Floor';

  @override
  String get filterSupport => 'Support';

  @override
  String get groupKitchenBar => 'Kitchen and bar';

  @override
  String get groupCashHost => 'Register and reception';

  @override
  String get groupFloorPool => 'Restaurant and waiter pool';

  @override
  String get groupSupport => 'Support';

  @override
  String peopleCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String get team => 'Team';

  @override
  String get hoursCol => 'Hours';

  @override
  String get peopleVsNeed => 'staff / need';

  @override
  String get validating => 'checking rules';

  @override
  String get keyPerson => 'Key person';

  @override
  String get newcomer => 'New';

  @override
  String weekHoursTip(String h) {
    return '$h hours this week';
  }

  @override
  String overtimeHours(int n) {
    return '$n h overtime';
  }

  @override
  String get editShift => 'Shift';

  @override
  String get editPosition => 'Position and floor';

  @override
  String get editOvertime => 'Overtime';

  @override
  String get editApply => 'Apply and check';

  @override
  String get cancel => 'Cancel';

  @override
  String get ownerAtRegister => 'Owner at the register';

  @override
  String get ownerAtRegisterNone => 'The cashiers cover the register all week.';

  @override
  String isOff(String names) {
    return '$names off';
  }

  @override
  String hoursShort(int n) {
    return '$n h';
  }

  @override
  String get weekCoverage => 'Coverage this week';

  @override
  String get noteQuoteFull => 'Every hour, every position is staffed.';

  @override
  String noteQuoteGap(int n, int peak) {
    return '$n person-hours open this week; $peak of them at peak.';
  }

  @override
  String noteBodyGa(String s) {
    return 'The genetic algorithm built the plan in $s seconds.';
  }

  @override
  String noteBodyOther(String solver) {
    return 'Built with the $solver method.';
  }

  @override
  String get noteBodyClean =>
      'The rule checker checked every shift: no violations.';

  @override
  String noteBodyViolations(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'The rule checker found $n violations, marked in the cells.',
      one: 'The rule checker found 1 violation, marked in its cell.',
    );
    return '$_temp0';
  }

  @override
  String noteBodyCost(String real, String total) {
    return 'Real cost $real, $total with assumptions.';
  }

  @override
  String get tagGa => 'GENETIC ALGORITHM';

  @override
  String get tagRules => '15 RULES';

  @override
  String get pendingRequest => 'Pending request';

  @override
  String pendingRequestMore(int n) {
    return 'Pending request · +$n';
  }

  @override
  String get stepUnderstand => 'Read';

  @override
  String get stepSolve => 'Solve';

  @override
  String get stepCheck => 'Check';

  @override
  String get stepExplain => 'Explain';

  @override
  String get checkNotYet => 'Not checked yet';

  @override
  String get checkClean => 'All 15 rules hold';

  @override
  String get checkCleanHours => 'All 15 rules hold · nobody above 45 h';

  @override
  String checkViolations(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n rule violations',
      one: '1 rule violation',
    );
    return '$_temp0';
  }

  @override
  String get review => 'Review';

  @override
  String get approve => 'Approve';

  @override
  String get intentAbsence => 'Absence';

  @override
  String get intentLeave => 'Leave request';

  @override
  String get intentSwap => 'Shift swap';

  @override
  String get intentAvailability => 'Availability';

  @override
  String get intentOvertime => 'Overtime offer';

  @override
  String get intentLate => 'Running late';

  @override
  String get intentOther => 'Other';

  @override
  String get statusPending => 'Pending';

  @override
  String get statusAwaitingCounterpart => 'Waiting for colleague';

  @override
  String get statusCounterpartAccepted => 'Colleague accepted';

  @override
  String get statusAwaitingYou => 'Waiting for your answer';

  @override
  String get statusYouAccepted => 'Accepted · awaiting manager';

  @override
  String get statusYouDeclined => 'You declined';

  @override
  String get statusCounterpartDeclined => 'Declined by colleague';

  @override
  String get statusApproved => 'Approved';

  @override
  String get statusRejected => 'Rejected';

  @override
  String get statusNeedsClarification => 'Needs clarification';

  @override
  String get sourceManager => 'entered by manager';

  @override
  String get sourceApp => 'app';

  @override
  String shiftOfDay(String shift) {
    return '$shift shift';
  }

  @override
  String get notParsedYet => 'Not read yet';

  @override
  String get requestsTitleA => 'Requests';

  @override
  String get requestsTitleB => 'and swaps';

  @override
  String get requestsLedeManager =>
      'Paste or share the WhatsApp message; the language model reads it, the engine repairs the plan and the rule checker checks it. You decide.';

  @override
  String get requestsLedeEmployee =>
      'Write for leave, a swap or a day you cannot come. A swap needs your colleague\'s yes, then the manager\'s.';

  @override
  String openCount(int n) {
    return '$n open';
  }

  @override
  String get swapsToMe => 'Swaps sent to me';

  @override
  String get openRequests => 'Open requests';

  @override
  String get closedRequests => 'Closed';

  @override
  String get noOpenRequests => 'No open requests.';

  @override
  String get pickRequest => 'Pick a request on the left.';

  @override
  String get newRequest => 'New request';

  @override
  String get fromWhatsApp => 'From WhatsApp';

  @override
  String get composerHintAndroid =>
      'In WhatsApp long-press the message, tap Share and pick this app; the text lands here. Or type it.';

  @override
  String get composerHintDesktop =>
      'Copy the WhatsApp message and paste it here, or type it.';

  @override
  String get composerPlaceholder =>
      'e.g. can\'t come tomorrow, my mother is in hospital';

  @override
  String get sampleComposerPlaceholder =>
      'e.g. “abi yarın gelemiyorum annem hastanede”';

  @override
  String get paste => 'Paste';

  @override
  String get send => 'Send';

  @override
  String get sender => 'Sender';

  @override
  String get pickSender => 'Who sent it?';

  @override
  String senderIs(String name) {
    return 'From: $name';
  }

  @override
  String get parsing => 'The language model is reading the message…';

  @override
  String get checking =>
      'The engine is repairing the plan and the checker is checking…';

  @override
  String get approving => 'Writing the new plan version…';

  @override
  String get working => 'Working…';

  @override
  String get understood => 'Understood';

  @override
  String confidence(int n) {
    return 'confidence $n%';
  }

  @override
  String get parseNow => 'Read it';

  @override
  String get checkNow => 'Check now';

  @override
  String get settings => 'Settings';

  @override
  String get settingsTitleA => 'Settings';

  @override
  String get settingsTitleB => 'and team';

  @override
  String get business => 'Business';

  @override
  String get save => 'Save';

  @override
  String get saved => 'Saved.';

  @override
  String get shiftTimes => 'Shift times';

  @override
  String get shiftTimesNote => 'From the business settings; read-only for now.';

  @override
  String overtimeRule(int n, int week, int cap) {
    return 'Overtime at most $n h a day, $week h a week and $cap h per person a season.';
  }

  @override
  String get addPerson => 'Add person';

  @override
  String get noAccount => 'no account';

  @override
  String get openAccount => 'Open account';

  @override
  String accountCreated(String name) {
    return 'Account opened for $name.';
  }

  @override
  String get deactivate => 'Take off the roster';

  @override
  String confirmDeactivate(String name) {
    return 'Take $name off the roster?';
  }

  @override
  String get deactivateNote =>
      'Their staff record is kept. You can put them back on the roster later.';

  @override
  String get activate => 'Put on the roster';

  @override
  String get yourNamePerson => 'Name';

  @override
  String get role => 'Role';

  @override
  String get experience => 'Experience (1–3)';

  @override
  String accountFor(String name) {
    return 'Account for $name';
  }

  @override
  String get accountNote =>
      'The employee signs in with this email and password; pass the password on yourself.';

  @override
  String get firstPassword => 'Password (at least 8 characters)';

  @override
  String get sampleBusinessName => 'Sample Beach Club';

  @override
  String get roleChef => 'Chef';

  @override
  String get rolePool => 'Pool';

  @override
  String get roleHr => 'HR · accounts';

  @override
  String get roleNightWatch => 'Night watch';

  @override
  String get roleOwner => 'Owner';

  @override
  String get roleSecurity => 'Security';

  @override
  String get momentNight => 'night';

  @override
  String get momentNightNote => 'night watch';

  @override
  String get ownerSleepsOnSite => 'The owner sleeps on site';

  @override
  String get ownerOnSite => 'On site · owner';

  @override
  String get jumpToSeason => 'Open a season week';

  @override
  String get switchLanguage => 'Türkçe';

  @override
  String get ownerTimeCost => 'cost of being tied to the till (not pay)';

  @override
  String get nightWatch => 'Night watch 21:30–05:00';

  @override
  String clarify(String q) {
    return 'Question to ask: $q';
  }

  @override
  String get confirmClarification => 'Confirm and check';

  @override
  String get checkNeedsClarification =>
      'Confirm the clarification to check this request.';

  @override
  String get checkAndChange => 'Check and proposed change';

  @override
  String get approvedChange => 'Approved change';

  @override
  String get checkNeedsDate => 'Pick a day above to check this request.';

  @override
  String get checkNeedsDateEmployee =>
      'The manager needs a date to check this request.';

  @override
  String get checkNoChange => 'The plan does not change; the rules hold.';

  @override
  String checkCleanN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n cells change and all 15 rules hold.',
      one: '1 cell changes and all 15 rules hold.',
    );
    return '$_temp0';
  }

  @override
  String approvedCleanN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n cells changed and all 15 rules passed.',
      one: '1 cell changed and all 15 rules passed.',
    );
    return '$_temp0';
  }

  @override
  String get noPlanThatWeek =>
      'That week has no plan yet; once approved, the leave goes into the plan.';

  @override
  String get explanation => 'Explanation';

  @override
  String get originalProposal => 'Why it was proposed';

  @override
  String get decline => 'Decline';

  @override
  String get acceptSwap => 'Accept swap';

  @override
  String get reject => 'Reject';

  @override
  String get approveAndApply => 'Approve and update plan';

  @override
  String get waitingCounterpart => 'Waiting for colleague';

  @override
  String decidedAt(String what, String when) {
    return 'Decision: $what, $when';
  }

  @override
  String get change => 'Change';

  @override
  String get fieldIntent => 'Request';

  @override
  String get fieldEmployee => 'Person';

  @override
  String get fieldCounterpart => 'Swap with';

  @override
  String get fieldDate => 'Day';

  @override
  String get fieldShift => 'Shift';

  @override
  String get fieldReason => 'Reason';

  @override
  String get shiftFromPlan => 'their planned shift';

  @override
  String get reasonSick => 'illness';

  @override
  String get reasonFamily => 'family';

  @override
  String get reasonPersonal => 'personal';

  @override
  String get reasonOther => 'other';

  @override
  String get noPublishedPlan => 'No published plan for this week.';

  @override
  String get notOnPublishedRoster =>
      'This week\'s published plan has no shifts for you yet.';

  @override
  String get noPlanYet => 'No plan yet.';

  @override
  String get allPositionsFilled => 'Every position filled';

  @override
  String get ownerAtRegisterNow => 'Owner at the register';

  @override
  String get ownerRegister => 'Register · owner';

  @override
  String get missing => 'Missing';

  @override
  String get momentPeak => 'peak';

  @override
  String get momentMorning => 'morning';

  @override
  String get momentEvening => 'evening';

  @override
  String get momentPeakNote => 'both shifts on';

  @override
  String get momentMorningNote => 'morning shift';

  @override
  String get momentEveningNote => 'evening shift';

  @override
  String peopleOnSite(int n) {
    return '$n on site';
  }

  @override
  String get whoA => 'Who\'s';

  @override
  String get whoB => 'where';

  @override
  String get whoLede =>
      'Slide the hour and see who works where on each floor. Missing positions in red, the owner at the register in orange.';

  @override
  String get floorEmpty => 'Nobody here at this hour.';

  @override
  String get hoursTitleB => 'hours';

  @override
  String hoursLede(int week, int cap) {
    return 'The normal week is 45 h; overtime is at most $week h a week and $cap h per person over the season.';
  }

  @override
  String staffN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String get hStatOver => 'Above 45 h';

  @override
  String get hStatOverNone => 'everyone at 45 h';

  @override
  String get hStatOverSome => 'overtime to be paid';

  @override
  String get hStatWeekOt => 'Overtime hours';

  @override
  String get hStatSeasonMax => 'Highest this season';

  @override
  String hStatCap(int cap) {
    return 'cap $cap h';
  }

  @override
  String get hStatNearCap => 'Near the cap';

  @override
  String get hStatNearCapNote => 'above 80% of the cap';

  @override
  String get hoursCardA => 'Weekly';

  @override
  String get hoursCardB => 'hours';

  @override
  String get legendNormal => 'normal';

  @override
  String get legendOvertime => 'overtime';

  @override
  String get legendSeason => 'season / 270';

  @override
  String get hoursUnit => 'h';

  @override
  String seasonOf(String h, int cap) {
    return 'season $h / $cap';
  }

  @override
  String get hoursWarn => 'Watch the overtime limit';

  @override
  String fatigueBadge(int score, String level) {
    return 'Fatigue $score · $level';
  }

  @override
  String get fatigueLow => 'low';

  @override
  String get fatigueMedium => 'medium';

  @override
  String get fatigueHigh => 'high';

  @override
  String fatigueInputs(String h, int days, int late) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days in a row',
      one: '1 day',
    );
    String _temp1 = intl.Intl.pluralLogic(
      late,
      locale: localeName,
      other: '$late late shifts',
      one: '1 late shift',
    );
    return '$h h · $_temp0 · $_temp1';
  }

  @override
  String get fatigueHoursAndRun => 'Long hours and a long run of working days.';

  @override
  String get fatigueHoursAndLate =>
      'Long hours and many evening or night shifts.';

  @override
  String get fatigueLightHours => 'Few hours worked this week.';

  @override
  String get fatigueNormalAndFew =>
      'Hours near or below the normal week, with few late shifts.';

  @override
  String get fatigueNormalAndShort =>
      'Hours near or below the normal week, with a short run of working days.';

  @override
  String get fatigueLongRun => 'A long run of working days.';

  @override
  String get fatigueManyLate => 'Many evening or night shifts.';

  @override
  String get fatigueHighHours =>
      'Long hours, with a short run of working days and few late shifts.';

  @override
  String weeksN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n weeks',
      one: '1 week',
    );
    return '$_temp0';
  }

  @override
  String get currencyTry => 'TRY';

  @override
  String get reportsTitleA => 'Week';

  @override
  String get reportsTitleB => 'and season';

  @override
  String get reportsLede =>
      'The engine scores every plan with the same evaluator. Real cost (overtime, night premium) is kept apart from assumption-based equivalents (understaffing, the owner\'s hours at the register).';

  @override
  String get thisWeek => 'This week';

  @override
  String get noEvaluation => 'No evaluation for this version.';

  @override
  String get mViolations => 'Rule violations';

  @override
  String get mViolationsNote => 'legal and business rules';

  @override
  String get mUnderstaffed => 'Understaffing';

  @override
  String mUnderstaffedNote(String h) {
    return '$h h at peak';
  }

  @override
  String get mOwnerCash => 'Owner at register';

  @override
  String get mOvertime => 'Overtime';

  @override
  String get mTurnarounds => 'Evening to morning';

  @override
  String get mTurnaroundsNote => 'turnarounds with 11 h rest';

  @override
  String get mMaxWeek => 'Longest week';

  @override
  String get mMaxWeekNote => 'one person\'s weekly hours';

  @override
  String get mRealCost => 'Real cost';

  @override
  String get mRealCostNote => 'overtime + night premium';

  @override
  String get mObjective => 'Total score';

  @override
  String get mObjectiveNote => 'incl. assumptions, in TRY';

  @override
  String hoursValue(String h) {
    return '$h h';
  }

  @override
  String get seasonSoFar => 'Season';

  @override
  String get publishedWeeks => 'published weeks';

  @override
  String get sRealCost => 'real cost';

  @override
  String get sOvertime => 'overtime';

  @override
  String get sOwnerCash => 'owner tied to the till, time cost (not pay)';

  @override
  String get sUnderstaffed => 'understaffing';

  @override
  String get weeklyCostChart => 'Weekly score (TRY)';

  @override
  String get legendReal => 'real';

  @override
  String get legendAssumed => 'assumed';

  @override
  String costNote(String rate) {
    return 'The owner takes no salary; time at the till is valued at $rate an hour as the cost of time not spent elsewhere. Understaffing is valued by position weight; all from the business settings.';
  }

  @override
  String hello(String name) {
    return 'Hello $name';
  }

  @override
  String get myWeekA => 'My';

  @override
  String get myWeekB => 'week';

  @override
  String get myHours => 'My hours';

  @override
  String get noOvertimeThisWeek => 'No overtime this week.';

  @override
  String overtimeThisWeek(int n, String money) {
    return '$n h overtime this week · $money';
  }

  @override
  String get myRequests => 'My requests';

  @override
  String get noRequestsYet => 'No requests yet.';

  @override
  String swapAsksYou(String name) {
    return '$name wants to swap shifts with you';
  }

  @override
  String get signIn => 'Sign in';

  @override
  String get signUpManager => 'Sign up';

  @override
  String get yourName => 'Your name';

  @override
  String get businessName => 'Business name';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get fillAll => 'Fill in every field.';

  @override
  String get passwordShort => 'The password needs at least 8 characters.';

  @override
  String get startWithSample => 'Start with the sample team';

  @override
  String get startWithSampleNote =>
      'Adds the fictional beach club team. You can also start with an empty team and add your own staff.';

  @override
  String get createBusiness => 'Create business';

  @override
  String get sampleModeTitle => 'Sample mode';

  @override
  String get sampleModeBody =>
      'Explore the sample beach club offline. Choose a role to get started.';

  @override
  String get tryAsManager => 'Try as manager';

  @override
  String tryAsEmployee(String name) {
    return 'Try as employee ($name)';
  }

  @override
  String get signInTitleA => 'The week,';

  @override
  String get signInTitleB => 'built for you';

  @override
  String get signInLede =>
      'A language model reads the team\'s messages, a genetic algorithm builds the week and a rule checker checks every shift. The manager always approves.';

  @override
  String get errEngineUnreachable =>
      'The planning engine could not be reached.';

  @override
  String get errSessionExpired => 'Your session has expired; sign in again.';

  @override
  String get errManagerOnly => 'Only the manager can do this.';

  @override
  String get errSolveLimit =>
      'The plan-building limit for this hour is reached. Try again a little later.';

  @override
  String get errLlmLimit =>
      'The language model\'s limit for today is reached. Try again tomorrow.';

  @override
  String get errEngine =>
      'The planning engine could not complete this action. Try again.';

  @override
  String get errSolve => 'The plan could not be built. Try again.';

  @override
  String get errParseRequest =>
      'The language model could not read this message. Try again.';

  @override
  String get errCheckPlan => 'The plan could not be checked. Try again.';

  @override
  String get errDuplicateStaffName =>
      'Two active team members have the same name. Check the team in Settings.';

  @override
  String get errServerUnreachable =>
      'The server could not be reached. Check your connection.';

  @override
  String get errWrongLogin => 'Wrong email or password.';

  @override
  String get credentialsRequired => 'Enter your email and password.';

  @override
  String get errBadRequest =>
      'The request was refused. Check what you entered.';

  @override
  String get errForbidden => 'You are not allowed to do this.';

  @override
  String get errNotFound => 'Record not found.';

  @override
  String get errServer =>
      'The server could not complete this action. Try again.';

  @override
  String get errNoSession => 'Not signed in.';

  @override
  String get errPlanChanged =>
      'The plan changed in the meantime. The request was checked again against the new plan; look at the result and approve again.';

  @override
  String get navFloorsShort => 'Floors';

  @override
  String get floorUpShort => 'Upper';

  @override
  String get floorMidShort => 'Middle';

  @override
  String get floorLowShort => 'Lower';

  @override
  String get hoursAbbr => 'h';
}
