# تعليمات رفع المشروع وبناء ملف AirMouse.ipa عبر AntiGravity

## الخطوة 1: افتح مجلد `2_iOS_IPA_Project_AntiGravity` داخل AntiGravity
انسخ الأمر التالي كما هو وأرسله لـ **AntiGravity**:

> Upload all files in this folder (`AirMouse/`, `project.yml`, `.github/workflows/build-ipa.yml`, and `laptop_receiver/`) to a new GitHub repository named `AirMouse-iOS` on my GitHub account, keeping the exact folder structure including `.github/workflows/build-ipa.yml`. Push to `main`, wait for the GitHub Actions workflow "Build Unsigned AirMouse IPA" to finish, and give me the direct link to download the `AirMouse-IPA` artifact.

## الخطوة 2: تنزيل ملف `AirMouse.ipa` وتوقيعه
1. بعد ما ينتهي البناء (يستغرق دقيقتين تقريباً)، نزّل ملف **`AirMouse-IPA.zip`** من تبويب **Actions** في GitHub وفك ضغطه لتحصل على **`AirMouse.ipa`**.
2. وقّع ملف **`AirMouse.ipa`** وثبّته على آيفونك باستخدام تطبيق الشهادات عندك (**لا يحتاج JIT ويشتغل بأي شهادة عادية**).

## الخطوة 3: تشغيل الماوس الهوائي على اللابتوب
1. على اللابتوب، ادخل مجلد `laptop_receiver` واضغط ضغطتين على **`RUN_RECEIVER.bat`**.
2. افتح تطبيق **AirMouse** على آيفونك، اضغط **مسح QR**، وامسح الرمز الظاهر على شاشة اللابتوب.
3. اضغط **تشغيل الماوس الهوائي** وحرّك الآيفون كالريموت!
