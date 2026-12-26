# H-Chat — Android + Online Backend

واجهة مراسلة عربية RTL بتصميم مستوحى من iOS، مبنية بـ Flutter، مع خادم Node.js وSocket.IO وقاعدة PostgreSQL. لا يستخدم المشروع Firebase.

## محتويات المشروع
- `lib/main.dart`: تطبيق Flutter (تسجيل/إنشاء حساب، قائمة المستخدمين، محادثات).
- `backend/`: API وخادم Socket.IO ومخطط قاعدة البيانات.
- `backend/schema.sql`: جداول المستخدمين والرسائل.

## المتطلبات
- Flutter SDK حديث + Android Studio وAndroid SDK.
- Node.js 18 أو أحدث.
- PostgreSQL.

## تشغيل الخادم
1. أنشئ قاعدة بيانات باسم `hchat`.
2. نفّذ `backend/schema.sql` على قاعدة البيانات.
3. انسخ `backend/.env.example` إلى `backend/.env` وعدّل `DATABASE_URL` و`JWT_SECRET`.
4. من مجلد `backend` نفّذ:
   ```bash
   npm install
   npm start
   ```
5. اختبر `http://localhost:3000/health`.

## تشغيل تطبيق Android
من مجلد المشروع نفّذ أولاً لإنشاء ملفات منصة Android القياسية إذا لم تكن موجودة:
```bash
flutter create --platforms=android .
flutter pub get
flutter run --dart-define=API_URL=http://10.0.2.2:3000
```
`10.0.2.2` هو عنوان جهاز الكمبيوتر من محاكي Android. على هاتف حقيقي استخدم عنوان IP المحلي للكمبيوتر أثناء الاختبار، أو رابط HTTPS للخادم المنشور.

لبناء APK:
```bash
flutter build apk --release --dart-define=API_URL=https://YOUR_SERVER_DOMAIN
```
الناتج المعتاد: `build/app/outputs/flutter-apk/app-release.apk`.

## ملاحظات مهمة قبل النشر
- انشر الخادم على استضافة تدعم Node.js وWebSockets، وأنشئ PostgreSQL مُدارة أو مستضافة.
- استخدم HTTPS/WSS، وغيّر `JWT_SECRET` إلى قيمة عشوائية قوية.
- لا تترك CORS مفتوحاً في الإنتاج؛ قيّده بنطاقاتك.
- أضف سياسة خصوصية، آلية حظر/إبلاغ، استعادة كلمة المرور، وحدود معدل الطلبات قبل الإطلاق العام.
- هذا إصدار تأسيسي قابل للتشغيل والتطوير؛ لا يتضمن حالياً إرسال الصور أو الإشعارات أو المكالمات أو تشفيراً طرفياً.
