import 'dart:convert';
import 'package:flutter/services.dart';

/// Bilingual EN / HA string registry for Dreama.
/// Preserves Hausa hooked letters (ɓ, ɗ, ƙ, ƴ) and enforces sentence case throughout.
class DreamaStrings {
  const DreamaStrings(this.language, {this.overrides});

  final String language; // 'en' | 'ha'
  final Map<String, dynamic>? overrides;

  bool get isHausa => language == 'ha';

  /// Optionally loads contract JSON translations from bundled assets.
  static Future<Map<String, dynamic>> loadContractBundle(String language) async {
    final path = language == 'ha' ? 'assets/i18n/ha.json' : 'assets/i18n/en.json';
    try {
      final raw = await rootBundle.loadString(path);
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return const {};
    }
  }

  String _contract(String section, String key, String fallbackEn, String fallbackHa) {
    final sec = overrides?[section];
    if (sec is Map<String, dynamic>) {
      final v = sec[key];
      if (v is String && v.isNotEmpty) return v;
    }
    return isHausa ? fallbackHa : fallbackEn;
  }

  String _pick(String en, String ha) => isHausa ? ha : en;

  // --- App & disclaimers ---
  String get appName => _contract('app', 'name', 'Dreama', 'Dreama');
  String get disclaimer => _contract(
        'app',
        'disclaimer',
        'This is a screening aid and does not diagnose diabetes.',
        'Wannan taimakon tantancewa ne kawai kuma ba ya tabbatar da cutar siga.',
      );
  String get provisionalBanner => _contract(
        'app',
        'provisional_banner',
        'Estimated, will be checked when you are online.',
        'Ƙiyasi ne kawai; za a sake duba shi idan an haɗu da intanet.',
      );
  String get syncChangedNotice => _contract(
        'app',
        'sync_changed_notice',
        'Your screening result was updated after syncing with Dreama.',
        'An sabunta sakamakon tantancewar ku bayan an haɗa da uwar garken Dreama.',
      );
  String get ogttDisclaimer => _contract(
        'app',
        'ogtt_disclaimer',
        'This is a screening record and does not replace a clinical diagnosis.',
        'Wannan bayanin gwajin tantancewa ne kuma ba ya maye gurbin binciken likita.',
      );
  String get ogttFastingPrep => _contract(
        'ogtt',
        'fasting_prep',
        'Fast for 8 to 14 hours before your first reading (water is fine).',
        'Ku yi azumi na awanni 8 zuwa 14 kafin gwajin farko (ana iya shan ruwa).',
      );
  String get ogttLateNote => _contract(
        'ogtt',
        'late_note',
        'Your second reading was taken more than 10 minutes after the 2-hour mark, so this result may be less reliable.',
        "An ɗauki gwaji na biyu fiye da mintuna 10 bayan sa'o'i 2, saboda haka sakamakon na iya zama ƙasa da inganci.",
      );
  String ogttCategoryLabel(String? category) => switch (category) {
        'diabetes' => _pick('Diabetes range', 'Matakin cutar siga'),
        'prediabetes' => _pick('Prediabetes range', 'Kusa da cutar siga'),
        _ => _pick('Normal', 'Daidai'),
      };
  String get staleRulesWarning => _pick(
        'Your offline rules file is out of date. Connect to the internet before treating a new screening result as final.',
        'Fayil ɗin dokokin tantancewa ya tsufa. Haɗa da intanet kafin a ɗauki sabon sakamako a matsayin na ƙarshe.',
      );
  String get syncNowCta => _pick('Sync now', 'Haɗa yanzu');

  // --- Risk tiers & confidence ---
  String tierLabel(String tier) => switch (tier) {
        'Low' => _contract('tiers', 'Low', 'Low risk', 'Ƙaramin haɗari'),
        'Moderate' => _contract('tiers', 'Moderate', 'Moderate risk', 'Matsakaicin haɗari'),
        'High' => _contract('tiers', 'High', 'High risk', 'Babban haɗari'),
        'Very High' => _contract('tiers', 'Very High', 'Very high risk', 'Babban haɗari sosai'),
        _ => _pick('Emergency alert', 'Gargaɗin gaggawa'),
      };

  String tierShortLabel(String tier) => switch (tier) {
        'Low' => _pick('Low', 'Ƙarami'),
        'Moderate' => _pick('Moderate', 'Matsakaici'),
        'High' => _pick('High', 'Babba'),
        'Very High' => _pick('Very high', 'Babba sosai'),
        _ => tier,
      };

  String confidenceLabel(String? confidence) => switch (confidence) {
        'High' => _contract('confidence', 'High', 'High confidence', 'Babban tabbaci'),
        'Medium' => _contract('confidence', 'Medium', 'Medium confidence', 'Matsakaicin tabbaci'),
        _ => _contract('confidence', 'Low', 'Low confidence', 'Ƙaramin tabbaci'),
      };

  String nextStepCopy(String? key) => switch (key) {
        'see_doctor_24_48h' => _contract(
            'next_steps',
            'see_doctor_24_48h',
            'See a doctor within 24 to 48 hours for a fasting blood glucose or HbA1c test. Do not wait for symptoms to worsen.',
            'Ku ga likita cikin awanni 24 zuwa 48 domin yin gwajin sukarin jini ko HbA1c. Kada ku jira alamomi su ƙara tsanani.',
          ),
        'see_doctor_1_2w' => _contract(
            'next_steps',
            'see_doctor_1_2w',
            'See a doctor within 1 to 2 weeks for an HbA1c or fasting blood glucose test.',
            'Ku ga likita cikin mako 1 zuwa 2 domin yin gwajin HbA1c ko sukarin jini kafin cin abinci.',
          ),
        'clinic_check_next_visit' => _contract(
            'next_steps',
            'clinic_check_next_visit',
            'Ask a nurse or doctor for a fasting blood sugar check or OGTT at your next clinic visit, and repeat screening in 6 months.',
            "Tambayi ma'aikaciyar jinya ko likita gwajin sukarin jini ko OGTT a ziyararku ta gaba, kuma ku sake tantancewa bayan watanni 6.",
          ),
        'speak_to_clinic_pregnancy' => _contract(
            'next_steps',
            'speak_to_clinic_pregnancy',
            'Standard diabetes risk scores are not designed for pregnancy. Speak with your antenatal clinic about a pregnancy blood sugar check.',
            'Maki na tantance cutar siga ba a tsara shi don mata masu ciki ba. Ku tuntuɓi asibitin awo don gwajin sukarin jini da ya dace.',
          ),
        _ => _contract(
            'next_steps',
            'screen_again_12m',
            'Screen again in 12 months, or sooner if you notice increased thirst, passing urine often, or unexplained tiredness.',
            'Sake yin tantancewa bayan watanni 12, ko da wuri idan kun lura da ƙishirwa mai yawa, yawan fitsari, ko gajiya marar dalili.',
          ),
      };

  String reasonLabel(String key) => switch (key) {
        'high_glucose' => _contract('reasons', 'high_glucose', 'Elevated blood sugar reading', 'Sakamakon sukarin jini mai hawa'),
        'high_bmi' => _contract('reasons', 'high_bmi', 'Body weight and waist measurement', 'Nauyin jiki da auna kugu'),
        'family_history' => _contract('reasons', 'family_history', 'Family history of diabetes', 'Tarihin cutar siga a cikin iyali'),
        'age' => _contract('reasons', 'age', 'Age risk factor', 'Tasirin shekaru'),
        'high_bp' => _contract('reasons', 'high_bp', 'Elevated blood pressure or blood pressure medicine', 'Hawan jini ko shan maganin hawan jini'),
        'low_activity' => _contract('reasons', 'low_activity', 'Low weekly physical activity', 'Ƙarancin motsa jiki a mako'),
        'female_history' => _contract('reasons', 'female_history', 'History of diabetes in pregnancy, a baby over 4 kg, or PCOS', 'Tarihin cutar siga a lokacin ciki, haihuwar jariri sama da kilo 4, ko PCOS'),
        'prior_high_glucose' => _contract('reasons', 'prior_high_glucose', 'Previous high or borderline blood sugar', 'Tsohon tarihin hawan sukarin jini'),
        'diagnostic_range' => _contract('reasons', 'diagnostic_range', 'Blood sugar or HbA1c in the diabetes range', 'Sukarin jini ko HbA1c yana cikin matakin cutar siga'),
        'classic_symptoms' => _contract('reasons', 'classic_symptoms', 'Two or more key diabetes symptoms', 'Alamomin cutar siga guda biyu ko fiye'),
        'sudden_onset' => _contract('reasons', 'sudden_onset', 'Symptoms started suddenly over the last few weeks', "Alamomi sun fara ba zato ba tsammani cikin 'yan makonnin da suka wuce"),
        'symptoms' => _contract('reasons', 'symptoms', 'Reported symptoms raised your risk level', 'Alamomin da aka bayar sun ƙara matakin haɗarin ku'),
        _ => key,
      };

  // --- Alerts ---
  String get emergencyTitle => _contract('alerts', 'emergency_title', 'Get medical help now.', 'Nemi taimakon likita yanzu.');
  String get emergencyBody => _contract(
        'alerts',
        'emergency_body',
        'Your answers can be signs of a serious problem. Go to the nearest hospital.',
        'Amsoshin ku na iya zama alamar babbar matsala. Ku tafi asibiti mafi kusa nan take.',
      );
  String get hypoTitle => _contract('alerts', 'hypoglycemia_title', 'Take fast sugar now.', 'Sha abin zaƙi mai sauri yanzu.');
  String get hypoBody => _contract(
        'alerts',
        'hypoglycemia_body',
        'Your blood sugar is too low. Take 3 to 4 glucose tablets, half a glass of sweet juice, or 1 tablespoon of honey, then recheck in 15 minutes.',
        "Sukarin jinin ku ya yi ƙasa sosai. Ku sha kwayoyin glucose 3 zuwa 4, rabin kofi na ruwan 'ya'yan itace mai zaƙi, ko cokali 1 na zuma, sannan ku sake gwada bayan mintuna 15.",
      );
  String get hyperTitle => _contract('alerts', 'severe_hyperglycemia_title', 'Get medical help today.', 'Nemi taimakon likita a yau.');
  String get hyperBody => _contract(
        'alerts',
        'severe_hyperglycemia_body',
        'Your blood sugar is dangerously high. Drink water if you can and go to the nearest clinic or hospital.',
        'Sukarin jinin ku ya yi sama da haɗari. Ku sha ruwa idan za ku iya kuma ku tafi asibiti mafi kusa.',
      );
  String get callEmergency => _contract('alerts', 'call_emergency', 'Call emergency services (112)', 'Kira lambar gaggawa (112)');
  String get findHospital => _contract('alerts', 'find_hospital', 'Find the nearest hospital', 'Nemo asibiti mafi kusa');
  String get hypoConfirmCta => _pick('I took sugar — recheck in 15 min', 'Na sha abin zaƙi — sake gwada bayan minti 15');

  // --- Welcome & onboarding ---
  String get welcomeHeadline => _pick('Know your diabetes risk in five minutes.', 'San haɗarin cutar siga cikin mintuna biyar.');
  String get welcomeSubtext => _pick(
        'Answer a few health questions for adults in Nigeria. Your answers stay private.',
        'Amsa ƴan tambayoyin lafiya ga manya a Najeriya. Bayanan ku suna da sirri.',
      );
  String get chooseLanguage => _pick('Choose your language', 'Zaɓi yaren ku');
  String get startScreeningCta => _pick('Start screening', 'Fara tantancewa');
  String get signInExistingCta => _pick('Sign in to existing account', 'Shiga tsohon asusu');

  String get createAccountTitle => _pick('Create account or sign in', 'Buɗe asusu ko shiga');
  String get createAccountSubtitle => _pick(
        'Enter your email address. We will send a 6-digit one-time verification code to your inbox.',
        'Shigar da adireshin imel ɗin ku. Za mu tura lambar tabbatarwa mai lambobi 6 zuwa imel ɗin ku.',
      );
  String get emailLabel => _pick('Email address', 'Adireshin imel');
  String get emailHint => _pick('amina@example.com', 'amina@example.com');
  String get sendCodeCta => _pick('Send verification code', 'Tura lambar tabbatarwa');
  String get verifyTitle => _pick('Check your email', 'Duba imel ɗin ku');
  String get verifyCodeLabel => _pick('6-digit verification code', 'Lambar tabbatarwa mai lambobi 6');
  String get verifyCta => _pick('Verify and sign in', 'Tabbatar kuma shiga');
  String get resendCodeCta => _pick('Send a new code', 'Sake tura sabuwar lamba');

  // --- Consent ---
  String get consentTitle => _pick('Your privacy and consent', 'Sirrin ku da amincewa');
  String get consentIntro => _pick(
        'Before we collect your health answers, read how Dreama protects your information under Nigerian data protection law (NDPR).',
        'Kafin mu karɓi amsoshin lafiyar ku, karanta yadda Dreama ke kare bayananku a ƙarƙashin dokar kare bayanai ta Najeriya (NDPR).',
      );
  String get consentCollectTitle => _pick('What we collect', 'Abin da muke tattarawa');
  String get consentCollectBody => _pick(
        'Your age, body measurements, blood pressure, optional blood sugar readings, symptoms, and your state.',
        'Shekarunku, maʼaunin jiki, hawan jini, gwajin sukarin jini (idan akwai), alamomi, da jihar ku.',
      );
  String get consentWhyTitle => _pick('Why we collect it', 'Dalilin tattarawa');
  String get consentWhyBody => _pick(
        'To estimate your diabetes risk tier, flag urgent blood sugar readings, and let you review your history over time.',
        'Domin ƙiyasta matakin haɗarin cutar siga, gargaɗi kan sukarin jini mai haɗari, da kuma adana tarihinku.',
      );
  String get consentWhoTitle => _pick('Who can see it', 'Su wa ke iya gani');
  String get consentWhoBody => _pick(
        'Your health answers are encrypted and separated from your email address. You can download or delete all your data at any time.',
        'Amsoshin lafiyar ku suna da rufaffiyar tsaro kuma an raba su da adireshin imel ɗin ku. Za ku iya sauke ko goge bayananku kowane lokaci.',
      );
  String get consentCheckboxLabel => _pick(
        'I am 18 or older and agree to Dreama\'s privacy policy and screening terms (v1.0).',
        'Na kai shekara 18 ko fiye kuma na amince da manufar sirri da sharuɗɗan tantancewa na Dreama (v1.0).',
      );
  String get consentSubmitCta => _pick('Agree and save consent', 'Amince kuma adana');

  // --- Location ---
  String get locationTitle => _pick('Where do you live?', 'A ina kuke zaune?');
  String get locationNote => _pick(
        'Used only for regional health summaries. Your state and LGA never change your diabetes risk score.',
        'Ana amfani da shi ne kawai don taƙaitaccen bayanin yankuna. Jiha da ƙaramar hukumarku ba sa canza makin haɗarinku.',
      );
  String get stateLabel => _pick('State', 'Jiha');
  String get lgaLabel => _pick('Local government area (optional)', 'Ƙaramar hukuma (ba dole ba)');
  String get saveLocationCta => _pick('Save location', 'Adana wuri');
  String get skipForNow => _pick('Skip for now', 'Tsallake yanzu');

  // --- Main navigation ---
  String get navHome => _pick('Home', 'Gida');
  String get navScreen => _pick('Screen', 'Tantance');
  String get navHistory => _pick('History', 'Tarihi');
  String get navProfile => _pick('Profile', 'Bayani');

  // --- Common buttons & states ---
  String get nextStepCta => _pick('Next question', 'Tambaya ta gaba');
  String get previousStepCta => _pick('Back', 'Koma baya');
  String get submitScreeningCta => _pick('Get my risk result', 'Sami sakamakon haɗari');
  String get retryCta => _pick('Try again', 'Sake gwadawa');
  String get yes => _pick('Yes', 'Eh');
  String get no => _pick('No', 'A\'a');
  String get notSure => _pick('Not sure', 'Ban tabbata ba');
  String get male => _pick('Male', 'Namiji');
  String get female => _pick('Female', 'Mace');
  String get saveResultCta => _pick('Done', 'An gama');
  String get shareWithDoctorCta => _pick('Share with my doctor', 'Raba tare da likita');
  String get whatToDoNext => _pick('What to do next', 'Abin da za ku yi na gaba');
  String get whyThisResult => _pick('Key factors in this result', 'Manyan dalilan wannan sakamakon');
  String get indicativeOnly => _contract(
        'ogtt',
        'indicative_only',
        'Indicative only. Confirm in a laboratory.',
        'Alamomi ne kawai. Ku tabbatar a dakin gwaji (laboratory).',
      );

  // --- Questionnaire questions (Build Guide Section 3) ---
  String get qG1Title => _pick('Has a doctor ever told you that you have diabetes?', 'Shin likita ya taɓa gaya muku cewa kuna da cutar siga?');
  String get qG1Help => _pick(
        'If you already have a diagnosis, Dreama switches to blood sugar monitoring mode instead of risk screening.',
        'Idan an riga an gano kuna da cutar siga, Dreama za ta buɗe sashen bibiyar sukarin jini.',
      );
  String get qG2Title => _pick(
        'Right now, do you have any of these urgent symptoms?',
        'A yanzu haka, shin kuna da ɗaya daga cikin waɗannan alamomin gaggawa?',
      );
  String get qG2None => _pick('None of these', 'Babu ko ɗaya daga cikinsu');

  List<(String, String)> get emergencySymptomOptions => [
        ('vomiting', _pick('Repeated vomiting', 'Yawan amai')),
        ('stomach_pain', _pick('Severe stomach pain', 'Zafin ciki mai tsanani')),
        ('fruity_breath', _pick('Fruity-smelling breath', 'Warin numfashi mai ƙamshin ƴaƴan itace')),
        ('fast_breathing', _pick('Fast, deep breathing', 'Numfashi mai sauri da zurfi')),
        ('confusion', _pick('Confusion or fainting', 'Ruɗani ko suma')),
      ];

  String get qR1R2Title => _pick('Age and sex', 'Shekaru da jinsi');
  String get qR1Question => _pick('How old are you?', 'Shekarunku nawa?');
  String get qR1Under18Title => _pick('Dreama is for adults aged 18 and older', 'Dreama na manya ne masu shekara 18 zuwa sama');
  String get qR1Under18Body => _pick(
        'Diabetes risk screening scores are not validated for people under 18. If you are worried about symptoms or blood sugar, speak with a parent or guardian and visit a clinic.',
        'Makin tantance cutar siga ba na masu ƙasa da shekara 18 ba ne. Idan kuna da damuwa, tuntuɓi iyaye ku ziyarci asibiti.',
      );
  String get qR2Question => _pick('Are you male or female?', 'Shin kai namiji ne ko mace?');
  String get qR9Question => _pick('Are you pregnant now?', 'Shin kina da ciki a yanzu?');
  String get qR9Help => _pick(
        'Pregnancy uses different blood sugar checks. You will still be checked for urgent glucose readings first.',
        'Ciki yana buƙatar daban-daban gwajin sukarin jini. Za a fara duba gargaɗin gaggawa tukuna.',
      );

  String get qR3R4Title => _pick('Body measurements (optional)', 'Maʼaunin jiki (ba dole ba)');
  String get qHeightLabel => _pick('Height (cm)', 'Tsawo (cm)');
  String get qWeightLabel => _pick('Weight (kg)', 'Nauyi (kg)');
  String get qWaistLabel => _pick('Waist measurement (cm)', 'Auna kugu (cm)');
  String get qWaistHowTo => _pick(
        'How to measure: wrap a tape gently around your bare waist just above your belly button after breathing out normally.',
        'Yadda ake aunawa: zagaya tef a hankali a saman cibiyar ku bayan fitar da numfashi a hankali.',
      );

  String get qR5R10Title => _pick('Family and blood sugar history', 'Tarihin iyali da sukarin jini');
  String get qR5Question => _pick('Does a parent, brother or sister have diabetes?', 'Shin uwa, uba, ɗanʼuwa ko ƴarʼuwa suna da cutar siga?');
  String get qR5ParentSibling => _pick('Yes — parent, brother, or sister', 'Eh — uwa, uba, ɗanʼuwa, ko ƴarʼuwa');
  String get qR5OtherRelative => _pick('Yes — another relative (aunt, uncle, grandparent)', 'Eh — wani dangi daban');
  String get qR5None => _pick('No family history', 'Babu a cikin iyali');
  String get qR5Unknown => _pick('I do not know', 'Ban sani ba');
  String get qR10Question => _pick(
        'Have you ever been told your blood sugar was high or borderline (prediabetes), for example during illness, a check-up or pregnancy?',
        'Shin an taɓa gaya muku sukarin jininku ya yi sama ko yana kusa da cutar siga, misali lokacin rashin lafiya, gwaji, ko ciki?',
      );

  String get qR6R7Title => _pick('Blood pressure and activity', 'Hawan jini da motsa jiki');
  String get qSystolicLabel => _pick('Top number — systolic (mmHg)', 'Lamba ta sama — systolic (mmHg)');
  String get qDiastolicLabel => _pick('Bottom number — diastolic (mmHg)', 'Lamba ta ƙasa — diastolic (mmHg)');
  String get qOnBpMed => _pick('I take blood pressure medicine', 'Ina shan maganin hawan jini');
  String get qR7Question => _pick('How much exercise do you do in a week?', 'Nawa kuke motsa jiki a mako?');
  String get qR7Under60 => _pick('Under 60 minutes per week', 'Ƙasa da mintuna 60 a mako');
  String get qR7Mid => _pick('60 to 149 minutes per week', 'Mintuna 60 zuwa 149 a mako');
  String get qR7High => _pick('150 minutes or more per week', 'Mintuna 150 ko fiye a mako');
  String get qR8Question => _pick('Diabetes during pregnancy, a baby over 4 kg, or PCOS?', 'Cutar siga lokacin ciki, haihuwar jariri sama da kilo 4, ko PCOS?');
  String get qR11Question => _pick('Have you ever been diagnosed with heart disease, stroke or high cholesterol?', 'Shin an taɓa gano kuna da ciwon zuciya, shanyewar jiki, ko yawan kitse a jini?');
  String get qR11Note => _pick('Recorded for your health profile only; does not change your risk score.', 'Ana adana shi don bayanin lafiyarku ne kawai; ba ya canza makin haɗari.');

  String get qLabsTitle => _pick('Recent blood sugar tests (optional)', 'Gwajin sukarin jini na baya-bayan nan (ba dole ba)');
  String get qL1Label => _pick('Most recent fasting blood sugar', 'Gwajin sukarin jini kafin cin abinci');
  String get qL2Question => _pick('Did you fast at least 8 hours before this reading?', 'Shin kun yi azumi akalla awanni 8 kafin wannan gwajin?');
  String get qL3Label => _pick('Most recent HbA1c (%) — 3 to 18', 'Gwajin HbA1c na baya-bayan nan (%) — 3 zuwa 18');
  String get qL4Label => _pick('When was this measured? (YYYY-MM-DD)', 'Yaushe aka yi wannan gwajin? (YYYY-MM-DD)');
  String get qL5Question => _pick('In the 24 hours before: poor sleep, illness, high stress, or steroid medicine?', 'A cikin awanni 24 da suka gabata: ƙarancin barci, rashin lafiya, damuwa mai yawa, ko maganin steroid?');
  String get qL6Question => _pick('Where did the reading come from?', 'A ina aka yi wannan gwajin?');
  String get qLabSource => _pick('Laboratory test', 'Dakin gwaji (laboratory)');
  String get qMeterSource => _pick('Home / pharmacy meter', 'Naʼurar gwaji ta gida / kantin magani');

  String get qSymptomsTitle => _pick('Recent symptoms', 'Alamomi na baya-bayan nan');
  String get qS1Title => _pick('Have you noticed any of these key symptoms?', 'Shin kun lura da ɗaya daga cikin waɗannan manyan alamomin?');
  List<(String, String)> get classicSymptomOptions => [
        ('urination', _pick('Passing urine often, including at night', 'Yawan fitsari, har da daddare')),
        ('thirst', _pick('Constant thirst or dry mouth', 'Ƙishirwa marar yankewa ko bushewar baki')),
        ('weight_loss', _pick('Unexplained rapid weight loss', 'Ramewa da sauri ba tare da dalili ba')),
        ('hunger', _pick('Eating more than usual but still hungry', 'Cin abinci fiye da yadda aka saba amma har yanzu akwai yunwa')),
      ];
  String get qS2Title => _pick('Other symptoms (optional)', 'Sauran alamomi (ba dole ba)');
  List<(String, String)> get supportingSymptomOptions => [
        ('fatigue', _pick('Unusual tiredness', 'Gajiya marar dalili')),
        ('blurred_vision', _pick('Blurred vision', 'Dushewar gani')),
        ('slow_healing', _pick('Cuts or sores that heal slowly', 'Raunuka da ke ɗaukar lokaci su warke')),
        ('tingling', _pick('Tingling or numbness in hands or feet', 'Ƙaiƙayi ko rashin jin daɗi a hannu ko ƙafa')),
        ('infections', _pick('Frequent skin or urinary infections', 'Yawan kamuwa da cututtukan fata ko fitsari')),
      ];
  String get qS3Question => _pick('Did these symptoms start suddenly over the last few weeks?', "Shin waɗannan alamomin sun fara ba zato ba tsammani cikin 'yan makonnin da suka wuce?");

  // --- Home, Monitoring, History, Profile ---
  String get homeGreeting => _pick('Your health summary', 'Taƙaitaccen lafiyar ku');
  String get repeatScreeningCta => _pick('Start new screening', 'Fara sabuwar tantancewa');
  String get switchToMonitoring => _pick('Switch to blood sugar monitoring', 'Koma bibiyar sukarin jini');
  String get switchToScreening => _pick('Switch to risk screening mode', 'Koma yanayin tantance haɗari');
  String get ogttCardTitle => _pick('2-hour glucose drink test (OGTT)', 'Gwajin ruwan sukari na saʼoʼi 2 (OGTT)');
  String get ogttCardBody => _pick(
        'Guided 8 to 14 hour fasting check, Reading 1, persisted 2-hour timer, and Reading 2.',
        'Tsarin gwajin azumin awanni 8 zuwa 14, gwaji na 1, lokacin saʼoʼi 2, da gwaji na 2.',
      );
  String get startOgttCta => _pick('Start 2-hour OGTT', 'Fara gwajin OGTT na saʼoʼi 2');
  String get resumeOgttCta => _pick('Resume active OGTT timer', 'Ci gaba da lokacin OGTT');

  String get monitoringTitle => _pick('Blood sugar monitoring', 'Bibiyar sukarin jini');
  String get logBloodSugarCta => _pick('Log blood sugar', 'Rubuta sukarin jini');
  String get saveReadingCta => _pick('Save reading', 'Adana gwaji');
  String get recentReadingsTitle => _pick('Recent readings', 'Gwaje-gwaje na baya-bayan nan');

  String glucoseStatusLabel(String? flagged) => switch (flagged) {
        'low' => _pick('Low', 'Ƙasa sosai'),
        'very_high' => _pick('Very high', 'Sama sosai'),
        'high' => _pick('Slightly high', 'Ya ɗan yi sama'),
        _ => _pick('In range', 'Yana daidai'),
      };

  String glucoseContextLabel(String ctx) => switch (ctx) {
        'fasting' => _pick('Fasting', 'Kafin cin abinci'),
        'after_meal' => _pick('After meal', 'Bayan cin abinci'),
        'bedtime' => _pick('Bedtime', 'Kafin barci'),
        _ => _pick('Random', 'Kowane lokaci'),
      };

  String get historyTitle => _pick('Screening history', 'Tarihin tantancewa');
  String get historyEmptyTitle => _pick('No screenings saved yet', 'Babu tantancewar da aka adana tukuna');
  String get historyEmptyBody => _pick(
        'Completing your first screening records your baseline diabetes risk score so you can track changes over time.',
        'Kammala tantancewar ku ta farko yana adana matakin haɗarinku don ku ga canji a nan gaba.',
      );
  String get trendChartTitle => _pick('Risk score trend', 'Yanayin makin haɗari');

  String get profileTitle => _pick('Profile and data rights', 'Bayani da haƙƙin bayanai');
  String get downloadDataCta => _pick('Download my data', 'Sauke bayanai na');
  String get deleteDataCta => _pick('Delete my account and data', 'Goge asusuna da bayanai na');
  String get signOutCta => _pick('Sign out', 'Fita daga asusu');
  String get pregnancyTitle => _pick('Pregnancy care', 'Kula da masu ciki');
  String get pregnancyHeading => _pick('Speak to a clinic about diabetes screening', 'Tuntuɓi asibiti game da gwajin cutar siga');
  String get findAntenatalCta => _pick('Find an antenatal clinic', 'Nemo asibitin awo');
}
