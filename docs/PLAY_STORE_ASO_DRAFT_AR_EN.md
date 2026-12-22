# Google Play store listing draft — Aqim

Status: editorial proposal only. Do not publish this copy until the qada daily-plan feature and the release build pass the final regression gate, and the developer has reviewed every claim against the shipped app.

## Arabic listing

**App name (26/30 characters)**

Aqim أَقِم: الصلاة والقرآن

**Short description (72/80 characters)**

مواقيت الصلاة والأذان والقرآن والأذكار، مع متابعة العادات وقضاء الفوائت.

**Full description**

أَقِم رفيق عملي يساعدك على المحافظة على الصلوات الحاضرة وبناء عادة يومية متوازنة للقرآن والأذكار.

**مواقيت الصلاة والأذان**
- تابع مواقيت الصلوات الخمس وفق موقعك وإعدادات الحساب.
- خصّص تنبيهات ما قبل الصلاة والأذان والتذكيرات المتاحة.
- استخدم حساب المواقيت المحلي عند تعذر الاتصال بالإنترنت، مع توضيح الأوقات التقديرية عند الحاجة.

**القرآن الكريم**
- اقرأ المصحف بروايتي حفص وورش.
- استمع إلى تلاوات القراء المتاحين، واختر الرواية المناسبة.
- تابع القراءة والتنقل بين السور والآيات.

**الأذكار والقبلة**
- اقرأ واستمع إلى أذكار الصباح والمساء والأذكار اليومية.
- حدّد اتجاه القبلة باستخدام البوصلة.

**متابعة الصلاة وقضاء الفوائت**
- تابع انتظامك في الصلوات والعادات اليومية.
- خصّص تذكير «هل صليت؟» بعد وقت الصلاة، واختر التأخير أو أوقفه.
- عند تأكيد أن صلاة فاتتك، اختر إن كنت تريد إضافتها إلى رصيد القضاء أو تسجيل الفوات فقط.
- أدخل رصيدك السابق لكل فرض، وسجّل ما قضيته، وعدّل الأعداد أو تراجع عن آخر تسجيل.
- أنشئ تذكيراً يومياً اختيارياً للقضاء قرب الوقت الذي تختاره، دون صوت أو اهتزاز.
- اختر وتيرتك اليومية، وعدّل الخطة أو أوقفها مؤقتاً، وتابع المتبقي والمدة التقديرية.

أَقِم أداة تنظيم ومتابعة شخصية، ولا تحل محل الاستشارة الشرعية في المسائل التي تحتاج إلى حكم خاص.

ابدأ بالمحافظة على الصلاة الحاضرة، واجعل القرآن والذكر جزءاً من يومك، وتقدم في قضاء ما فاتك بالوتيرة التي تناسبك.

## English listing

**App name (26/30 characters)**

Aqim: Prayer Times & Quran

**Short description (70/80 characters)**

Prayer times, Adhan, Quran, adhkar, and flexible prayer habit tracking.

**Full description**

Aqim helps you maintain your daily prayers and build a steady routine for Quran reading and remembrance.

**Prayer times and Adhan**
- View the five daily prayer times based on your location and calculation settings.
- Customize available pre-prayer alerts, Adhan notifications, and reminders.
- Use local prayer-time calculation when an internet connection is unavailable, with estimated times clearly identified when needed.

**Quran**
- Read the Quran in the Hafs and Warsh readings.
- Listen to available reciters and choose the reading you follow.
- Continue reading and navigate between surahs and ayahs.

**Adhkar and Qibla**
- Read and listen to morning, evening, and daily adhkar.
- Find the Qibla direction with the compass.

**Prayer habits and missed-prayer tracking**
- Track consistency in your daily prayers and habits.
- Choose whether Aqim asks "Have you prayed?" after each prayer time, and set the delay or turn the check-in off.
- When you confirm a prayer was missed, choose whether to add it to the matching qada balance or record the missed status only.
- Enter your previous balance for each prayer, log completed qada, edit counts, or undo the latest entry.
- Opt in to one quiet daily qada reminder near a time you choose; it has no sound or vibration.
- Choose a manageable daily pace, edit or pause the plan, and follow the remaining balance and estimated finish time.

Aqim is a personal organization tool and is not a substitute for qualified religious guidance on individual rulings.

Keep today's prayers at the center of your routine, make room for Quran and remembrance, and work through your qada balance at a pace that suits you.

## Release and listing checks

- Confirm every advertised feature is present in the production build and has passed regression tests.
- Verify Arabic and English localized listings separately in Play Console.
- Confirm the Data safety form matches actual SDK and network behavior; do not infer it from the local-only qada tracker.
- Use screenshots captured from the exact release candidate. Lead with prayer times, Quran (Hafs/Warsh), and then qada tracking; do not show mock screens.
- Measure store listing visitors, acquisition clicks, and conversion after release. Change one listing variable per experiment where possible.
- Do not add repetitive keywords, unsupported claims, ranking claims, or promotional wording.

Google Play limits: app name 30 characters, short description 80 characters, full description 4,000 characters. These drafts are within the limits.
