# قواعد النشر (Release rules)

1. **كل Release يحتوي أكثر من نسخة APK**: `arm64-v8a` و`armeabi-v7a` و`x86_64` و`universal`.
2. لا يُنشَر إصدار بنسخة واحدة أبدًا.
3. البناء والنشر يتمان فقط عبر `.github/workflows/build-apk.yml` (`flutter build apk --release` ثم `--split-per-abi`).
4. **هذه القاعدة محمية آليًا**: `scripts/check_release_rules.sh` يعمل في CI ويفشل البناء إذا حُذف بناء النسخ المتعددة أو رفع الأصول أو شرط الوسوم.
5. لا force-push، ولا حذف إصدارات أو وسوم دون طلب صريح من المالك.
