# أذكاري (Azkari)

تطبيق أندرويد بسيط بالعربي: أذكار الصباح والمساء، مواقيت الصلاة (الطريقة المصرية، بتتحسب على الموبايل)،
التاريخ الهجري والمناسبات الإسلامية، تذكيرات مرنة، وصفحة أذكاري (حصن المسلم) بعدّاد ومفضلة.

Flutter app, Android first, Arabic only.

- نصوص الأذكار: `assets/data/hisn.json` (حصن المسلم، من https://github.com/asellam/HisnElMuslim، رخصة MIT). تحتاج مراجعة بشرية قبل الاعتماد.
- مواقيت الصلاة: حزمة `adhan_dart` (MIT).
- التاريخ الهجري: حزمة `hijri` (أم القرى) مع تعديل ±١ يوم من الإعدادات.
- صوت الأذان: ["The Adhan - Muslim Call to Prayer - Aaqib Azeez"](https://commons.wikimedia.org/wiki/File:The_Adhan_-_Muslim_Call_to_Prayer_-_Aaqib_Azeez.mp3)
  من ويكيميديا كومنز، رخصة [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). الملف
  `android/app/src/main/res/raw/adhan.mp3` مقطوع لأول ٣٧ ثانية من التسجيل ومعدّل (mono، 96kbps، fade)،
  والتعديل ده تحت نفس الرخصة.
- البناء: GitHub Actions يبني الـ APK وينشره في Releases (`latest`).
- التوقيع: الـ APK بيتوقع بمفتاح محفوظ في GitHub Secrets (`ANDROID_KEYSTORE_BASE64`، `ANDROID_KEYSTORE_PASSWORD`،
  `ANDROID_KEY_ALIAS`، `ANDROID_KEY_PASSWORD`) والـ workflow بيكتبه وقت البناء؛ المفتاح نفسه مش في الريبو.
  نفس المفتاح لازم يفضل موجود عشان كل نسخة جديدة تتركب فوق اللي قبلها.
