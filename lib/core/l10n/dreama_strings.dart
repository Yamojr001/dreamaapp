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
        'prediabetes_range' => _contract(
            'reasons',
            'prediabetes_range',
            'Elevated blood sugar or impaired OGTT in the prediabetes range (ADA cutoff: 100 mg/dL / 5.6 mmol/L)',
            'Sukarin jini mai ɗan hawa ko OGTT a matakin kusa da cutar siga (ƙaʼidar ADA: 100 mg/dL / 5.6 mmol/L)',
          ),
        'random_high_with_symptoms' => _contract(
            'reasons',
            'random_high_with_symptoms',
            'High random blood sugar (>= 200 mg/dL / 11.1 mmol/L) with symptoms — please confirm at a clinic',
            'Sukarin jini mai yawa (>= 200 mg/dL / 11.1 mmol/L) tare da alamomi — don Allah ku tabbatar a asibiti',
          ),
        'diagnostic_range' => _contract(
            'reasons',
            'diagnostic_range',
            'Blood sugar, HbA1c, or OGTT in the diabetes range — please confirm at a clinic',
            'Sukarin jini, HbA1c, ko OGTT yana cikin matakin cutar siga — don Allah ku tabbatar a asibiti',
          ),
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
  String get hypoTitle => _contract(
        'alerts',
        'hypoglycemia_title',
        'Low blood sugar — treat and recheck.',
        'Ƙarancin sukarin jini — sha abin zaƙi ka sake gwada.',
      );
  String get hypoBody => _contract(
        'alerts',
        'hypoglycemia_body',
        'Your blood sugar is low (54 to 69 mg/dL / 3.0 to 3.8 mmol/L). Take 3 to 4 glucose tablets, half a glass of sweet juice, or 1 tablespoon of honey, then recheck in 15 minutes.',
        "Sukarin jinin ku ya yi ƙasa (54 zuwa 69 mg/dL / 3.0 zuwa 3.8 mmol/L). Ku sha kwayoyin glucose 3 zuwa 4, rabin kofi na ruwan 'ya'yan itace mai zaƙi, ko cokali 1 na zuma, sannan ku sake gwada bayan mintuna 15.",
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

  // --- Enhanced Auth (Username + Password+OTP 2FA), Gender, PIN, & Remaining UI ---
  String get authModeOtp => _pick('Email code (OTP)', 'Lambar imel (OTP)');
  String get authModePassword2fa => _pick('Password + OTP (2FA)', 'Kalmar sirri + OTP (2FA)');
  String get identifierLabel => _pick('Email address or username', 'Adireshin imel ko sunan mai amfani');
  String get identifierHint => _pick('amina@example.com or amina_yusuf', 'amina@example.com ko amina_yusuf');
  String get passwordLabel => _pick('Password', 'Kalmar sirri');
  String get passwordHint => _pick('Enter your password', 'Shigar da kalmar sirrin ku');
  String get continue2faCta => _pick('Continue — send email OTP', 'Ci gaba — tura lambar imel (OTP)');
  String verifyCodePrompt(String target) => _pick(
        'Enter the 6-digit code sent to $target.',
        'Shigar da lambar tabbatarwa mai lambobi 6 da aka tura zuwa $target.',
      );
  String get errInvalidIdentifier => _pick(
        'Enter a valid email address or username (3 to 40 characters).',
        'Shigar da ingantaccen adireshin imel ko sunan mai amfani.',
      );
  String get errEnterPassword => _pick('Enter your password.', 'Shigar da kalmar sirrin ku.');
  String get errEnter6Digit => _pick(
        'Enter the 6-digit verification code sent to your email.',
        'Shigar da lambar tabbatarwa mai lambobi 6 da aka tura zuwa imel ɗin ku.',
      );

  // --- Profile: Name, Username, Gender, Password 2FA, Device PIN ---
  String get accountHeading => _pick('Account', 'Asusu');
  String get signedInFallback => _pick('Signed in', 'An shiga');
  String consentPolicyVersion(String v) => _pick('Consent policy version: $v', 'Sigar amincewar sirri: $v');
  String get personalDetailsTitle => _pick('Personal details', 'Bayanan kanka');
  String get fullNameLabel => _pick('Full name', 'Cikakken suna');
  String get fullNameHint => _pick('e.g. Amina Yusuf', 'misali Amina Yusuf');
  String get usernameLabel => _pick('Username (optional)', 'Sunan mai amfani (ba dole ba)');
  String get usernameHelper => _pick(
        'Lets you sign in with your username instead of typing your full email.',
        'Yana ba ku damar shiga da sunan mai amfani a maimakon rubuta cikakken imel.',
      );
  String get usernameHint => _pick('e.g. amina_yusuf', 'misali amina_yusuf');
  String get genderLabel => _pick('Gender', 'Jinsi');
  String get genderNote => _pick(
        'Choosing Male automatically skips pregnancy questions during screening and OGTT.',
        'Zaɓar Namiji yana cire tambayoyin ciki kai tsaye a lokacin tantancewa da OGTT.',
      );
  String get savePersonalCta => _pick('Save personal details', 'Adana bayanan kanka');
  String get personalSavedMsg => _pick('Personal details saved.', 'An adana bayanan kanka.');
  String get locationSavedMsg => _pick('Location saved.', 'An adana wuri.');
  String get selectStateHint => _pick('Select state (36 states + FCT)', 'Zaɓi jiha (jihohi 36 + FCT)');
  String get selectLgaHint => _pick('Select local government area', 'Zaɓi ƙaramar hukuma');
  String get privacyDataRightsTitle => _pick('Privacy and data rights (NDPR)', 'Sirri da haƙƙin bayanai (NDPR)');
  String get exportSheetTitle => _pick('Your Dreama data export', 'Bayanan ku na Dreama');
  String get copyExportCta => _pick('Copy export JSON', 'Kwafi bayanan JSON');
  String get exportCopiedMsg => _pick('Data export copied to clipboard.', 'An kwafi bayanan.');
  String get deleteDialogTitle => _pick('Delete account and health data?', 'A goge asusu da bayanan lafiya?');
  String get deleteDialogBody => _pick(
        'This permanently deletes your email account, consent records, screenings, OGTT records, and blood sugar logs under NDPR. This cannot be undone.',
        'Wannan zai goge asusun imel ɗin ku, amincewa, tantancewa, OGTT, da sukarin jini har abada a ƙarƙashin NDPR.',
      );
  String get cancelCta => _pick('Cancel', 'Soke');
  String get deletePermanentlyCta => _pick('Delete permanently', 'Goge har abada');

  // --- Password 2FA setup ---
  String get password2faTitle => _pick('Password & 2FA sign-in', 'Kalmar sirri da tsaron 2FA');
  String get password2faBody => _pick(
        'Set a password so you can sign in using BOTH your password and a 6-digit email OTP code.',
        'Saita kalmar sirri domin ku riƙa shiga da kalmar sirri da lambar OTP ta imel tare.',
      );
  String get password2faEnabled => _pick('Password + Email OTP 2FA enabled', 'Kalmar sirri + OTP ta imel tana aiki');
  String get currentPasswordLabel => _pick('Current password', 'Kalmar sirri ta yanzu');
  String get newPasswordLabel => _pick('New password (at least 8 characters)', 'Sabuwar kalmar sirri (aƙalla haruffa 8)');
  String get savePasswordCta => _pick('Save password', 'Adana kalmar sirri');
  String get passwordSavedMsg => _pick('Password saved for 2FA sign-in.', 'An adana kalmar sirri don shiga ta 2FA.');

  // --- Device Quick Re-Login PIN ---
  String get pinUnlockTitle => _pick('Unlock Dreama', 'Buɗe Dreama');
  String pinWelcomeBack(String name) => _pick('Welcome back, $name', 'Barka da dawowa, $name');
  String get pinUnlockSubtitle => _pick(
        'Enter your 4-digit quick re-login PIN to continue on this device.',
        'Shigar da lambar PIN mai lambobi 4 don ci gaba a wannan naʼura.',
      );
  String get pinUseEmailInstead => _pick('Sign in with email instead', 'Shiga da imel a maimakon haka');
  String pinWrongAttempts(int remaining) => _pick(
        'Incorrect PIN. $remaining attempt(s) left before full sign-in is required.',
        'Lambar PIN ba daidai ba ce. Saura yunƙuri $remaining kafin a buƙaci cikakken shiga.',
      );
  String get pinSectionTitle => _pick('Quick re-login PIN', 'Lambar PIN ta saurin shiga');
  String get pinSectionDesc => _pick(
        'Unlock Dreama quickly on this device with a 4-digit PIN when you are already signed in.',
        'Buɗe Dreama da sauri a wannan naʼura da lambar PIN mai lambobi 4 idan kun riga kun shiga.',
      );
  String get pinActiveStatus => _pick('Device PIN is active on this phone.', 'Lambar PIN tana aiki a wannan wayar.');
  String get pinNotSetStatus => _pick('No device PIN set yet.', 'Ba a saita lambar PIN tukuna ba.');
  String get newPinLabel => _pick('4-digit PIN', 'Lambar PIN mai lambobi 4');
  String get confirmPinLabel => _pick('Confirm 4-digit PIN', 'Tabbatar da lambar PIN');
  String get savePinCta => _pick('Save device PIN', 'Adana lambar PIN');
  String get lockNowCta => _pick('Lock app now', 'Kulle app yanzu');
  String get removePinCta => _pick('Remove PIN', 'Cire lambar PIN');
  String get pinSavedMsg => _pick('Device quick re-login PIN saved.', 'An adana lambar PIN ta saurin shiga.');
  String get pinRemovedMsg => _pick('Device PIN removed.', 'An cire lambar PIN.');
  String get errPinFormat => _pick('Enter a 4 to 6 digit numeric PIN.', 'Shigar da lambar PIN mai lambobi 4 zuwa 6.');
  String get errPinMismatch => _pick('PIN confirmation does not match.', 'Lambobin PIN ba su yi daidai ba.');

  // --- Remaining Questionnaire, Home, Monitoring & OGTT Translations ---
  String stepOf(int cur, int total) => _pick('Step $cur of $total', 'Mataki na $cur cikin $total');
  String get ageRequirementTitle => _pick('Age requirement', 'Sharuɗɗan shekaru');
  String get checkAgeEntryCta => _pick('Check age entry', 'Duba shekaru');
  String get adultsAgeHelper => _pick('Adults aged 18 to 120', 'Manya masu shekara 18 zuwa 120');
  String get g1YesSub => _pick('Switch to blood sugar monitoring mode', 'Koma yanayin bibiyar sukarin jini');
  String usingProfileGender(String label) => _pick('Using saved profile gender: $label', 'Ana amfani da jinsin da aka adana: $label');
  String get changeCta => _pick('Change', 'Canza');
  String calculatedBmi(String bmi) => _pick('Calculated BMI: $bmi', 'Ƙimar BMI: $bmi');
  String waistInchesPrompt(String raw, String cm) => _pick(
        'Did you measure waist in inches? $raw in = $cm cm',
        'Shin da inci kuka auna kugu? Inci $raw = $cm cm',
      );
  String get switchWaistInches => _pick('Switch to inches', 'Canza zuwa inci');
  String ambiguousGlucosePrompt(String raw) => _pick('Is this $raw mg/dL or $raw mmol/L?', 'Shin $raw mg/dL ne ko $raw mmol/L?');
  String get errSelectYesNo => _pick('Select Yes or No to continue.', "Zaɓi Eh ko A'a domin ci gaba.");
  String get errTickG2 => _pick(
        'Tick any symptoms you have right now, or select "None of these".',
        'Zaɓi duk alamomin da kuke da su yanzu, ko zaɓi "Babu ko ɗaya daga cikinsu".',
      );
  String get errAgeWhole => _pick('Enter your age as a whole number.', 'Shigar da shekarunku a matsayin cikakkiyar lamba.');
  String get errAgeRange => _pick('Enter an age between 18 and 120.', 'Shigar da shekaru tsakanin 18 da 120.');
  String get errSelectSex => _pick('Select Male or Female.', 'Zaɓi Namiji ko Mace.');
  String get errAnswerPregnant => _pick('Answer whether you are pregnant now.', 'Amsa ko kina da ciki a yanzu.');
  String get errHeightRange => _pick('Enter a height between 80 cm and 260 cm, or leave blank.', 'Shigar da tsawo tsakanin 80 cm da 260 cm, ko bar shi fanko.');
  String get errWeightRange => _pick('Enter a weight between 25 kg and 350 kg, or leave blank.', 'Shigar da nauyi tsakanin 25 kg da 350 kg, ko bar shi fanko.');
  String get errWaistRange => _pick('Enter a waist measurement between 40 cm and 220 cm (or switch to inches), or leave blank.', 'Shigar da kugu tsakanin 40 cm da 220 cm (ko canza zuwa inci), ko bar shi fanko.');
  String get errSysRange => _pick('Enter a systolic pressure between 60 and 280 mmHg, or leave blank.', 'Shigar da hawan jini na sama tsakanin 60 da 280 mmHg.');
  String get errDiaRange => _pick('Enter a diastolic pressure between 30 and 180 mmHg, or leave blank.', 'Shigar da hawan jini na ƙasa tsakanin 30 da 180 mmHg.');
  String get errGlucoseCheck => _pick('Check your blood sugar number and try again.', 'Duba lambar sukarin jininku ku sake gwadawa.');
  String errGlucoseUnit(String raw) => _pick('Select whether $raw is in mg/dL or mmol/L.', 'Zaɓi ko $raw yana cikin mg/dL ko mmol/L.');
  String get errGlucosePlausible => _pick(
        'Check your blood sugar reading: after unit conversion it must be between 20 and 600 mg/dL (1.2 to 33.3 mmol/L).',
        'Duba sakamakon sukarin jini: dole ne ya kasance tsakanin 20 da 600 mg/dL (1.2 zuwa 33.3 mmol/L).',
      );
  String get errHba1cRange => _pick('Enter an HbA1c percentage between 3 and 18, or leave blank.', 'Shigar da HbA1c tsakanin 3 da 18, ko bar shi fanko.');
  String get errLabDateFmt => _pick('Enter the lab date in YYYY-MM-DD format.', 'Shigar da kwanan wata a tsarin YYYY-MM-DD.');
  String get errLabDateFuture => _pick('The lab test date cannot be in the future.', 'Kwanan watan gwaji ba zai iya zama na gaba ba.');

  String get viewFullResultCta => _pick('View full result', 'Duba cikakken sakamako');
  String scoreOf100(int score) => _pick('Score $score of 100', 'Maki $score cikin 100');
  String pendingSyncBanner(int n) => _pick('$n offline record(s) waiting to sync.', 'Bayanai $n suna jiran haɗawa da uwar garke.');
  String get syncingLabel => _pick('Syncing…', 'Ana haɗawa…');
  String get dismissCta => _pick('Dismiss', 'Rufe');
  String activeOgttDue(String wallTime) => _pick(
        'Active 2-hour OGTT in progress. Second reading due at $wallTime.',
        'Gwajin OGTT yana gudana. Lokacin gwaji na biyu: $wallTime.',
      );
  String get bloodSugarReadingLabel => _pick('Blood sugar reading', 'Gwajin sukarin jini');
  String get bloodSugarUnitHelper => _pick(
        'Unit (mmol/L or mg/dL) is detected automatically from the number',
        'Ana gane maʼauni (mmol/L ko mg/dL) kai tsaye daga lambar',
      );
  String get whenReadingTaken => _pick('When was this reading taken?', 'Yaushe aka ɗauki wannan gwajin?');

  // --- OGTT UI strings ---
  String get ogttBeforeBegin => _pick('Before you begin (O1 & O2)', 'Kafin ku fara (O1 & O2)');
  String get ogttPermNotice => _pick(
        'When you start the 2-hour timer, Dreama asks permission for notifications and exact alarms so we can alert you when your second reading is due.',
        'Idan kun fara lokacin saʼoʼi 2, Dreama za ta nemi izinin sanarwa domin tunatar da ku lokacin gwaji na biyu.',
      );
  String get ogttQPregnant => _pick('Are you pregnant now?', 'Shin kina da ciki a yanzu?');
  String get ogttQDiagnosed => _pick('Has a doctor already told you that you have diabetes?', 'Shin likita ya riga ya gaya muku kuna da cutar siga?');
  String get ogttQUnwell => _pick('Are you feeling unwell today (fever, vomiting, or acute illness)?', 'Shin ba ku jin daɗi a yau (zazzaɓi, amai, ko rashin lafiya)?');
  String get ogttPrepTitle => _pick('Preparation checklist', 'Jerin shiri');
  String get ogttPrepDrink => _pick('75 g glucose drink is ready', 'Ruwan sukari na gram 75 yana shirye');
  String get ogttPrepRest => _pick('I can rest quietly for 2 hours without eating or smoking', 'Zan iya hutawa a natsu na saʼoʼi 2 ba tare da cin abinci ko shan taba ba');
  String get ogttStartBtn => _pick('Start OGTT', 'Fara OGTT');
  String get ogttErrEligMissing => _pick('Answer all eligibility questions before starting.', 'Amsa dukkan tambayoyin cancanta kafin farawa.');
  String get ogttErrEligBlocked => _pick('OGTT cannot be started right now. Speak with a nurse or doctor first.', 'Ba za a iya fara OGTT yanzu ba. Ku fara tuntuɓar maʼaikaciyar jinya ko likita.');
  String get ogttErrPrep => _pick('Confirm all three preparation steps (8 to 14 hours fasting, glucose drink ready, and 2 hours rest).', 'Tabbatar da dukkan matakan shiri guda uku.');
  String get ogttR1Title => _pick('Reading 1: Fasting blood sugar (0 min)', 'Gwaji na 1: Sukarin jini kafin cin abinci (minti 0)');
  String get ogttR1Help => _pick(
        'Take this reading BEFORE drinking the glucose solution. Very low or very high baseline readings will stop the test safely before the drink.',
        'Yi wannan gwajin KAFIN shan ruwan sukari. Sukarin jini mai tsanani zai dakatar da gwajin lafiya.',
      );
  String get ogttR1Label => _pick('Fasting blood sugar value', 'Lambar sukarin jini kafin cin abinci');
  String get ogttSaveR1 => _pick('Save Reading 1', 'Adana Gwaji na 1');
  String get ogttStopTest => _pick('Stop test', 'Dakatar da gwaji');
  String get ogttDrinkTitle => _pick('Take your 75 g glucose drink', 'Ku sha ruwan sukari na gram 75');
  String get ogttR1Recorded => _pick('Reading 1 recorded', 'An adana Gwaji na 1');
  String get ogttDrinkBody => _pick(
        'Finish the glucose drink within 5 minutes, then tap Start 2-hour timer right away. Rest quietly and avoid food, juice, or smoking during the 2-hour wait.',
        'Ku shanye ruwan sukari cikin mintuna 5, sannan ku danna Fara lokacin saʼoʼi 2 nan take. Ku huta a natsu.',
      );
  String get ogttStartTimerBtn => _pick('Start 2-hour timer', 'Fara lokacin saʼoʼi 2');
  String get ogttTimerTitle => _pick('2-hour wait timer', 'Lokacin jiran saʼoʼi 2');
  String get ogttDueNow => _pick('Second reading is due now', 'Lokacin gwaji na biyu ya yi yanzu');
  String get ogttTimeRemaining => _pick('Time remaining', 'Lokacin da ya rage');
  String ogttDueAtLine(String wallTime, int elapsedMin) => _pick(
        'Second reading due at $wallTime (elapsed: $elapsedMin min)',
        'Lokacin gwaji na biyu: $wallTime (mintuna da suka wuce: $elapsedMin)',
      );
  String get ogttTimerPersistNote => _pick(
        'This timer uses a saved timestamp, so closing the app or restarting your phone will not lose your progress.',
        'Wannan lokacin yana amfani da lokacin da aka adana, saboda haka rufe app ko kashe waya ba zai ɓata shi ba.',
      );
  String get ogttEnterR2Btn => _pick('Enter Reading 2 (2-hour)', 'Shigar da Gwaji na 2 (bayan saʼoʼi 2)');
  String get ogttR2Title => _pick('Reading 2: 2-hour blood sugar', 'Gwaji na 2: Sukarin jini bayan saʼoʼi 2');
  String ogttElapsedMinutes(int min) => _pick('Elapsed time since glucose drink: $min minutes.', 'Lokacin da ya wuce tun shan ruwan sukari: mintuna $min.');
  String get ogttR2Label => _pick('2-hour blood sugar value', 'Lambar sukarin jini bayan saʼoʼi 2');
  String get ogttCompleteBtn => _pick('Complete OGTT and view result', 'Kammala OGTT ku duba sakamako');
  String get ogttBackToTimer => _pick('Back to timer', 'Koma lokacin jira');
  String get ogttResultTitle => _pick('Your OGTT result', 'Sakamakon OGTT ɗin ku');
  String get ogttFastingRow => _pick('Fasting (0 min)', 'Kafin cin abinci (minti 0)');
  String get ogttTwoHourRow => _pick('2-hour (120 min)', 'Bayan saʼoʼi 2 (minti 120)');
  String get ogttAbandonTitle => _pick('Why are you stopping this OGTT?', 'Me ya sa kuke dakatar da wannan OGTT?');
  List<(String, String)> get ogttAbandonReasons => [
        ('ate_or_drank', _pick('Ate food or drank something other than water', 'Na ci abinci ko na sha wani abu banda ruwa')),
        ('vomited', _pick('Vomited after the glucose drink', 'Na yi amai bayan shan ruwan sukari')),
        ('unwell', _pick('Felt unwell during the wait', 'Ban ji daɗi ba a lokacin jiran')),
        ('ran_out_of_time', _pick('Ran out of time for the 2-hour reading', 'Lokaci ya wuce kafin gwajin saʼoʼi 2')),
        ('other', _pick('Other reason', 'Wani dalili daban')),
      ];

  // ---------- Change Check-in, Patterns & Share with Doctor (EN + HA) ----------
  String get myChangesTitle => _pick('My changes', 'Canje-canje na');
  String get myChangesSub => _pick('Readings and life events over time', 'Gwaje-gwaje da abubuwan da suka faru a rayuwa');
  String get somethingChangedCta => _pick('Something changed?', 'Wani abu ya canza?');
  String get patternsTitle => _pick('Patterns', 'Alamu');
  String get patternsHeading => _pick('What was happening when your readings changed', 'Abin da ke faruwa lokacin da gwaje-gwajenku suka canza');
  String get patternsEmpty => _pick(
        'Not enough answered check-ins yet. Patterns appear after at least 3 similar rises or falls.',
        'Babu isassun amsoshi tukuna. Alamu suna bayyana bayan aƙalla tashi ko faɗuwa iri ɗaya guda 3.',
      );
  String get patternsDisclaimer => _pick(
        'This shows what was happening at the same time. It does not prove a cause.',
        'Wannan yana nuna abin da ke faruwa a lokaci guda. Ba ya tabbatar da dalili ba.',
      );
  String get saveMyReportCta => _pick('Save my report', 'Adana rahotona');
  String get pendingCheckinTitle => _pick('We noticed a change in your records.', 'Mun lura da canji a bayanan ku.');
  String get pendingCheckinBody => _pick(
        'Want to tell us what has been different? It is optional and takes about a minute.',
        'Kuna son gaya mana abin da ya banbanta? Ba dole ba ne kuma yana ɗaukar kusan minti ɗaya.',
      );
  String get pendingYesCta => _pick('Yes', 'Eh');
  String get pendingNotNowCta => _pick('Not now', 'Ba yanzu ba');
  String get pendingTurnOffCta => _pick("Don't ask me about changes", 'Kar a sake tambayata game da canje-canje');
  String get contextConsentTitle => _pick('Optional context log consent', 'Amincewa ta zaɓi don tambayoyin canji');
  String get contextConsentBody => _pick(
        'Your answers can mention health or medicines. They are encrypted, optional, never change your risk score, and never give medicine advice.',
        'Amsoshinku na iya ambaton lafiya ko magunguna. Suna da rufaffiyar tsaro, ba dole ba ne, kuma ba sa canza makin haɗarinku.',
      );
  String get contextConsentAccept => _pick('I agree to optional check-ins', 'Na amince da tambayoyin canji');
  String get contextConsentWithdraw => _pick('Withdraw context consent', 'Janye amincewar canji');
  String get readingChipsLabel => _pick('Optional context for this reading', 'Yanayin wannan gwajin (ba dole ba)');
  String chipLabel(String key) => switch (key) {
        'new_meter' => _pick('New meter', 'Sabon naʼurar gwaji'),
        'not_fasted' => _pick('Not fasted', 'Ban yi azumi ba'),
        'ill_today' => _pick('Ill today', 'Ba ni da lafiya yau'),
        'stressed' => _pick('Stressed', 'Damuwa / gajiya'),
        'travelled' => _pick('Travelled', 'Na yi tafiya'),
        _ => key.replaceAll('_', ' '),
      };
  String changeLabelText(String label) => switch (label) {
        'improved' => _pick('Improved', 'Ya gyaru'),
        'needs_attention' => _pick('Needs attention', 'Yana buƙatar kulawa'),
        _ => _pick('Neutral', 'Daidai'),
      };
  String surveyStepOf(int step, int total) => _pick('Step $step of $total', 'Mataki $step cikin $total');
  String surveyQuestionTitle(String key) => switch (key) {
        'when_started' => _pick('About when did this start?', 'Kusan yaushe wannan ya fara?'),
        'expected' => _pick('Was this change expected or planned?', 'Shin an yi tsammanin ko shirin wannan canjin?'),
        'measurement' => _pick('Did anything change about how you measured?', 'Shin wani abu ya canza game da yadda kuka auna?'),
        'medication' => _pick('Any change in medicines?', 'Akwai canji a magunguna?'),
        'food_drink' => _pick('Any change in food or drink?', 'Akwai canji a abinci ko abin sha?'),
        'activity' => _pick('Any change in activity?', 'Akwai canji a motsa jiki?'),
        'weight_intent' => _pick('Was the weight change on purpose?', 'Shin canjin nauyin da gangan aka yi shi?'),
        'health_stress' => _pick('Anything going on with your health or stress?', 'Akwai wani abu game da lafiyarku ko damuwa?'),
        'environment' => _pick('Any change around you?', 'Akwai wani canji a kewaye da ku?'),
        'habits' => _pick('Any change in habits?', 'Akwai canji a ɗabiʼu?'),
        'feeling' => _pick('How have you been feeling?', 'Yaya kuke jin jikinku?'),
        _ => _pick('Anything else? (optional)', 'Wani abu daban? (ba dole ba)'),
      };
  String get surveyMedSubtitle => _pick('We only record this. We do not give medicine advice.', 'Muna rubutawa ne kawai. Ba ma bayar da shawarar magani.');
  String surveyOptionLabel(String key) => switch (key) {
        'this_week' => _pick('This week', 'Wannan makon'),
        'one_to_four_weeks' => _pick('1 to 4 weeks ago', 'Makonni 1 zuwa 4 da suka wuce'),
        'over_a_month' => _pick('Over a month ago', 'Fiye da wata ɗaya da ya wuce'),
        'yes' => yes,
        'no' => no,
        'not_sure' => notSure,
        'new_device' => _pick('New meter or device', 'Sabon naʼurar gwaji'),
        'different_lab_or_clinic' => _pick('Different lab or clinic', 'Wani dakin gwaji ko asibiti daban'),
        'not_fasted' => _pick('Did not fast 8 hours', 'Ban yi azumin awanni 8 ba'),
        'different_time_of_day' => _pick('Different time of day', 'Lokacin rana daban'),
        'unsure_if_measured_correctly' => _pick('Unsure if measured correctly', 'Ban tabbata ko an auna daidai ba'),
        'nothing_changed' => _pick('Nothing changed', 'Babu abin da ya canza'),
        'started_new' => _pick('Started a new medicine', 'Na fara sabon magani'),
        'stopped' => _pick('Stopped a medicine', 'Na daina shan magani'),
        'changed_dose' => _pick('Changed dose', 'An canza yawan magani'),
        'missed_doses' => _pick('Missed doses', 'Na tsallake shan magani'),
        'steroids' => _pick('Steroids', 'Magungunan steroids'),
        'herbal_or_traditional' => _pick('Herbal or traditional remedy', 'Maganin gargajiya ko na tsirrai'),
        'more_sugary_drinks' => _pick('More sugary drinks', 'Ƙarin abin sha mai sukari'),
        'more_sugary_food' => _pick('More sugary food', 'Ƙarin abinci mai sukari'),
        'less_sugar' => _pick('Less sugar', 'Rage sukari'),
        'new_diet_plan' => _pick('New diet plan', 'Sabon tsarin abinci'),
        'changed_meal_times' => _pick('Changed meal times', 'Canza lokutan cin abinci'),
        'fasting_ramadan' => _pick('Ramadan fasting', 'Azumin Ramadan'),
        'fasting_other' => _pick('Other fasting', 'Wani azumi daban'),
        'less_food_available' => _pick('Less food available', 'Ƙarancin abinci'),
        'more_exercise' => _pick('More exercise', 'Ƙarin motsa jiki'),
        'less_exercise' => _pick('Less exercise', 'Rage motsa jiki'),
        'routine_or_job_change' => _pick('Routine or job change', 'Canjin aiki ko yau da kullum'),
        'on_purpose' => _pick('On purpose', 'Da gangan aka yi'),
        'not_on_purpose' => _pick('Not on purpose', 'Ba da gangan ba'),
        'recent_illness_or_infection' => _pick('Recent illness or infection', 'Rashin lafiya ko kamuwa da cuta'),
        'injury_or_surgery' => _pick('Injury or surgery', 'Rauni ko tiyata'),
        'hospital_stay' => _pick('Hospital stay', 'Kwanciya a asibiti'),
        'poor_sleep' => _pick('Poor sleep', 'Rashin barci mai kyau'),
        'high_stress_or_loss' => _pick('High stress or loss', 'Yawan damuwa ko rashi'),
        'new_pregnancy' => _pick('New pregnancy', 'Sabon ciki'),
        'moved_home_or_city' => _pick('Moved home or city', 'Ƙaura zuwa sabon gida ko gari'),
        'travelled' => _pick('Travelled', 'Tafiya'),
        'very_hot_weather' => _pick('Very hot weather', 'Zafin rana mai tsanani'),
        'harmattan_or_cold_dry_weather' => _pick('Harmattan or cold dry weather', 'Hunturu ko yanayin sanyi'),
        'changed_drinking_water_or_less_water' => _pick('Changed drinking water', 'Canjin ruwan sha'),
        'new_work_schedule' => _pick('New work schedule', 'Sabon lokacin aiki'),
        'started_smoking' => _pick('Started smoking', 'Fara shan taba'),
        'quit_smoking' => _pick('Quit smoking', 'Daina shan taba'),
        'other_habit_changed' => _pick('Other habit changed', 'Wata ɗabiʼa ta canza'),
        'better' => _pick('Better', 'Mafi kyau'),
        'same' => _pick('Same', 'Haka nan'),
        'worse' => _pick('Worse', 'Mafi muni'),
        'none' => _pick('None of these', 'Babu ko ɗaya daga cikinsu'),
        _ => key.replaceAll('_', ' '),
      };
  String surveyClosingMessage(String key) => switch (key) {
        'rise_feeling_worse' => _pick('Consider repeating your test and see a doctor soon.', 'Ku yi laʼakari da sake gwajinku kuma ku ga likita nan ba da jimawa ba.'),
        'glucose_low_attention' => _pick('Low readings need attention. Please speak to a doctor.', 'Ƙananan gwaje-gwaje suna buƙatar kulawa. Don Allah ku yi magana da likita.'),
        'medication_change_reported' => _pick('Tell your doctor about this change. Do not change your medicines without their advice.', 'Ku gaya wa likitanku game da wannan canjin. Kar ku canza magungunanku ba tare da shawararsu ba.'),
        'measurement_issue_reported' => _pick('Your reading may not be reliable. Repeat the test under the right conditions.', 'Wataƙila gwajinku ba abin dogaro ba ne. Ku sake gwajin a ƙarƙashin ingantattun sharuɗɗa.'),
        'improvement_progress' => _pick('Good progress. Keep it up and re-test as planned.', 'Kyakkyawan ci gaba. Ku ci gaba kuma ku sake gwaji kamar yadda aka tsara.'),
        _ => _pick('Thank you. We have added this to your history.', 'Mun gode. Mun ƙara wannan a tarihinku.'),
      };
  String get shareDoctorTitle => _pick('Share with my doctor', 'Raba tare da likitana');
  String get shareDoctorSub => _pick('Choose what your doctor can see. You can stop sharing at any time.', 'Zaɓi abin da likitanku zai iya gani. Za ku iya dakatar da rabawa kowane lokaci.');
  String get shareWhatToShare => _pick('What to share', 'Abin da za a raba');
  String get shareHowLong => _pick('How long', 'Tsawon lokaci');
  String get shareAllowDownload => _pick('Doctor may download a copy', 'Likita na iya sauke kwafi');
  String get shareNotifyChanges => _pick('Tell my doctor about big changes', 'Sanar da likitana game da manyan canje-canje');
  String get shareCreateCodeCta => _pick('Create share code', 'Ƙirƙiri lambar rabawa');
  String get shareCodeReady => _pick('Share code ready', 'Lambar rabawa ta shirya');
  String get shareCopyLink => _pick('Copy link', 'Kwafi mahada');
  String get shareStopSharing => _pick('Stop sharing', 'Dakatar da rabawa');
  String get shareActivityLog => _pick('Access log', 'Tarihin shiga');
  String get checkinsSettingTitle => _pick('Change check-ins & context consent', 'Tambayoyin canji da amincewa');
  String get skipCta => _pick('Skip', 'Tsallake');
  String get continueCta => _pick('Next', 'Gaba');
  String get readingSourceQ => _pick('Reading source', 'Inda aka yi gwaji');
  String get sourceMeter => _pick('Blood sugar meter', 'Naʼurar gwajin gida');
  String get sourceLab => _pick('Laboratory', 'Dakin gwaji (Lab)');

  // ---------- Biometrics & 5-minute Inactivity Lock (EN + HA) ----------
  String get biometricTitle => _pick('Face ID / Fingerprint unlock', 'Buɗewa da Fuska ko Yatsa');
  String get biometricDesc => _pick(
        'Unlock Dreama quickly using your phone’s Face ID or Fingerprint when hardware is available and set up.',
        'Buɗe Dreama cikin sauri ta amfani da Face ID ko sawun yatsan wayarku idan naʼurar tana da shi kuma an saita.',
      );
  String get biometricUnavailable => _pick(
        'Biometric unlock is unavailable or not set up in your phone settings.',
        'Buɗewa da fuska ko yatsa ba ta samu ba ko ba a saita ta a wayar ba.',
      );
  String biometricUnlockCta({required bool hasFace, required bool hasFingerprint}) {
    if (hasFace && !hasFingerprint) {
      return _pick('Unlock with Face ID', 'Buɗe da Face ID');
    }
    if (hasFingerprint && !hasFace) {
      return _pick('Unlock with Fingerprint', 'Buɗe da Sawun Yatsa');
    }
    return _pick('Unlock with Biometrics', 'Buɗe da Fuska / Yatsa');
  }

  String get biometricReason => _pick(
        'Confirm your identity to unlock your Dreama health records.',
        'Tabbatar da kanku don buɗe bayanan lafiyar Dreama.',
      );
  String get biometricFailed => _pick(
        'Biometric check was cancelled or did not match. Try again or use another method.',
        'Tabbatarwar fuska ko yatsa ba ta yi nasara ba. Sake gwadawa ko yi amfani da wata hanya.',
      );
  String get inactivityLockNotice => _pick(
        'Locked after 5 minutes of inactivity. Unlock with biometrics, PIN, password, or email OTP.',
        'An kulle bayan mintuna 5 ba tare da aiki ba. Ku buɗe da fuska/yatsa, PIN, kalmar sirri, ko lambar imel (OTP).',
      );
  String get inactivityPolicyNote => _pick(
        'For your privacy, Dreama automatically locks after 5 minutes of inactivity.',
        'Don kare sirrinku, Dreama tana kulle kanta bayan mintuna 5 ba tare da aiki ba.',
      );
  String get methodPinTab => _pick('PIN', 'PIN');
  String get methodBiometricTab => _pick('Biometric', 'Fuska/Yatsa');
  String get methodPasswordTab => _pick('Password', 'Kalmar sirri');
  String get methodOtpTab => _pick('Email OTP', 'Lambar imel');
  String get unlockWithPasswordCta => _pick('Continue with Password', 'Ci gaba da Kalmar sirri');
  String get verifyAndUnlockCta => _pick('Verify & Unlock', 'Tabbatar kuma buɗe');
  String get sendEmailOtpCta => _pick('Send 6-digit email code', 'Tura lambar tabbatarwa ta imel');
  String get otpSentToAccount => _pick('Code sent to your account email. Enter the 6 digits below.', 'An tura lambar zuwa imel ɗin asusun ku. Shigar da lambobi 6 a ƙasa.');

  // ---------- Full-Form Change Survey & Auto Pop-up + Checkup Schedule (EN + HA) ----------
  String get surveyFormTitle => _pick('Change check-in survey', 'Fom ɗin tambayoyin canji');
  String get surveyFormIntro => _pick(
        'Every section is optional. Select what has been different lately and submit at the bottom — it takes about a minute.',
        'Kowane sashe na zaɓi ne. Zaɓi abin da ya banbanta kwanan nan sannan ku tura a ƙasa — yana ɗaukar kusan minti ɗaya.',
      );
  String get surveySubmitFormCta => _pick('Submit check-in form', 'Aika fom ɗin canji');
  String get popupFillSurveyCta => _pick('Fill check-in survey', 'Cika fom ɗin canji');
  String get bookRetestReminderCta => _pick('Schedule a re-test reminder', 'Sanya lokacin tunatarwar sake gwaji');
  String get doneCta => _pick('Done', 'An gama');

  String get scheduleTitle => _pick('Checkup schedule', 'Tsarin lokacin duba lafiya');
  String get scheduleSubtitle => _pick(
        'Set automatic pop-up and notification reminders to check your diabetes risk or blood sugar on your preferred schedule.',
        'Saita tunatarwa ta atomatik don duba haɗarin cutar siga ko sukarin jini akan lokacin da kuka zaɓa.',
      );
  String get scheduleEnableLabel => _pick('Enable checkup reminders', 'Kunna tunatarwar duba lafiya');
  String get schedulePresetDaily => _pick('Daily', 'Kullum');
  String get schedulePresetWeekly => _pick('Weekly', 'Mako-mako');
  String get schedulePresetMonthly => _pick('Monthly', 'Wata-wata');
  String get schedulePresetCustom => _pick('Custom', 'Na musamman');
  String get scheduleNumberLabel => _pick('Repeat every (1 to 30)', 'Maimaita kowane (1 zuwa 30)');
  String get scheduleUnitLabel => _pick('Unit', 'Maʼauni');
  String get scheduleUnitDays => _pick('Days', 'Kwanaki');
  String get scheduleUnitWeeks => _pick('Weeks', 'Makonni');
  String get scheduleUnitMonths => _pick('Months', 'Watanni');
  String get scheduleTimeLabel => _pick('Reminder time', 'Lokacin tunatarwa');
  String get scheduleSaveCta => _pick('Save checkup schedule', 'Adana tsarin duba lafiya');
  String get scheduleEditCta => _pick('Edit schedule', 'Gyara tsarin lokaci');
  String get scheduleSetCta => _pick('Set checkup schedule', 'Saita tsarin duba lafiya');
  String get scheduleOffLabel => _pick('No checkup schedule set yet.', 'Ba a saita lokacin duba lafiya tukuna ba.');
  String get scheduleSavedMsg => _pick('Checkup schedule and reminder saved.', 'An adana tsarin duba lafiya da tunatarwa.');
  String get scheduleDisabledMsg => _pick('Checkup reminders turned off.', 'An kashe tunatarwar duba lafiya.');
  String get scheduleDueTitle => _pick('Time for your scheduled checkup', 'Lokacin duba lafiyar ku ya yi');
  String get scheduleDueBody => _pick(
        'Stay on top of your health with a quick diabetes risk screening or blood sugar reading.',
        'Kula da lafiyar ku ta hanyar yin tantancewar cutar siga ko auna sukarin jini yanzu.',
      );
  String get scheduleLogSugarCta => _pick('Log blood sugar', 'Rubuta sukarin jini');
  String get scheduleSnooze1DayCta => _pick('Remind me tomorrow', 'Tuna mini gobe');
  String get scheduleMarkDoneCta => _pick('Mark done (set next)', 'An yi (saita na gaba)');
  String get adaCutoffNotice => _contract(
        'app',
        'ada_cutoff_notice',
        'Dreama uses ADA glucose thresholds (fasting prediabetes from 100 mg/dL / 5.6 mmol/L; diabetes range from 126 mg/dL / 7.0 mmol/L). A single reading is not a diagnosis — confirm at a clinic.',
        'Dreama tana amfani da ƙaʼidar ADA (kusa da cutar siga daga 100 mg/dL / 5.6 mmol/L; matakin cutar siga daga 126 mg/dL / 7.0 mmol/L). Gwaji ɗaya ba ya tabbatar da cutar siga — ku tabbatar a asibiti.',
      );
  String get severeHypoTitle => _contract(
        'alerts',
        'severe_hypoglycemia_title',
        'Severe low blood sugar — seek care now.',
        'Ƙarancin sukarin jini mai tsanani — nemi taimakon likita yanzu.',
      );
  String get severeHypoBody => _contract(
        'alerts',
        'severe_hypoglycemia_body',
        'Your blood sugar is dangerously low (below 54 mg/dL / 3.0 mmol/L). If awake and able to swallow, take fast sugar immediately and seek urgent medical care now. Call 112 or go to the nearest hospital.',
        'Sukarin jinin ku ya yi ƙasa sosai (ƙasa da 54 mg/dL / 3.0 mmol/L). Idan kuna cikin hayyaci, ku sha abin zaƙi nan take kuma ku nemi taimakon gaggawa yanzu. Kira 112 ko tafi asibiti mafi kusa.',
      );
  String get ogttHistoryTitle => _pick('OGTT history', 'Tarihin OGTT');
  String get ogttHistorySubtitle => _pick(
        'Saved 2-hour Oral Glucose Tolerance Test records (fasting 0 min and 2-hour 120 min readings).',
        'Tarihin gwaje-gwajen OGTT na saʼoʼi 2 (gwajin farko kafin cin abinci da na bayan saʼoʼi 2).',
      );
  String get ogttHistoryActiveTitle => _pick('Active 2-hour OGTT in progress', 'Gwajin OGTT na saʼoʼi 2 yana gudana');
  String get ogttHistoryEmptyTitle => _pick('No OGTT records saved yet', 'Babu tarihin OGTT tukuna');
  String get ogttHistoryEmptyBody => _pick(
        'When you complete a 2-hour glucose drink test, both fasting and 2-hour readings are saved here for your clinic visits.',
        'Idan kun yi gwajin OGTT na saʼoʼi 2, duka gwaje-gwajen biyu za su adanu a nan domin ziyarar asibiti.',
      );
  String ogttStatusLabel(String status) => switch (status) {
        'completed' => _pick('Completed', 'An kammala'),
        'waiting' => _pick('2-hour timer running', 'Lokacin jira yana aiki'),
        'baseline_logged' => _pick('Baseline logged', 'An rubuta gwajin farko'),
        'stopped' => _pick('Stopped (safety alert)', 'An dakatar (gargaɗin tsaro)'),
        'abandoned' => _pick('Not completed', 'Ba a kammala ba'),
        _ => _pick('In progress', 'Yana gudana'),
      };
  String get scheduleQuick2Weeks => _pick('2 weeks', 'Makonni 2');
  String get scheduleQuick4Weeks => _pick('4 weeks', 'Makonni 4');

  String scheduleSummaryLabel(int value, String unitName) {
    if (isHausa) {
      final u = switch (unitName) {
        'days' => value == 1 ? 'kwana 1' : 'kwanaki $value',
        'weeks' => value == 1 ? 'mako 1' : 'makonni $value',
        _ => value == 1 ? 'wata 1' : 'watanni $value',
      };
      return 'Kowane $u';
    }
    if (value == 1) {
      return switch (unitName) {
        'days' => 'Daily (every 1 day)',
        'weeks' => 'Weekly (every 1 week)',
        _ => 'Monthly (every 1 month)',
      };
    }
    final u = switch (unitName) {
      'days' => 'days',
      'weeks' => 'weeks',
      _ => 'months',
    };
    return 'Every $value $u';
  }
}
