# سیاههٔ منابع برنامهٔ اپ ۲

همهٔ صفحه‌ها در ۲۰۲۶-۱۱-۲۴ باز شده‌اند. این فایل همراه [app2-map-live-match-plan.md](app2-map-live-match-plan.md) است.

سطح تأیید هر ردیف:

- **دیدم**: متن خام صفحهٔ اصلی را نویسندهٔ برنامه مستقیم خوانده است.
- **آزمودم**: با یک درخواست واقعی سنجیده شده.
- **گزارش**: یک تحقیق کمکی صفحه را باز کرده و نقل‌قول آورده؛ نویسنده دوباره نخوانده. ابزار آن تحقیق متن را از صفحه استخراج می‌کند، پس نقل‌قول‌ها «تقریباً عین متن»‌اند. پیش از تکیهٔ قراردادی، خودت صفحه را بخوان.

سرویس‌ها شرایطشان را عوض می‌کنند. هر ردیفی که تصمیمی به آن تکیه دارد، پیش از انتشار دوباره چک شود.

## سرور و میزبانی

| # | واقعیت | منبع | سطح |
|---|---|---|---|
| E1 | Durable Objects روی پلن رایگان فقط با SQLite. رایگان: ۱۰۰٬۰۰۰ درخواست در روز، ۱۳٬۰۰۰ GB-s در روز، ۱۰۰٬۰۰۰ ردیف نوشتن در روز. «a 20:1 ratio is applied to incoming WebSocket messages»؛ پیام خروجی و پینگ پروتکل رایگان. هر فراخوانی RPC یک درخواست. با رد شدن از سقف «further operations of that type will fail with an error»؛ بازنشانی ۰۰:۰۰ UTC | developers.cloudflare.com/durable-objects/platform/pricing/ | دیدم |
| E2 | «Durable Objects that are idle and eligible for hibernation are not billed for duration, even before the runtime has hibernated them.» خواب بعد از ۱۰ ثانیه بی‌کاری؛ شرط‌ها: بدون `setTimeout`/`setInterval`، بدون درخواست در حال پردازش. با خواب حافظه پاک می‌شود. `setWebSocketAutoResponse` هزینهٔ مدت ندارد | همان صفحه + developers.cloudflare.com/durable-objects/concepts/durable-object-lifecycle/ + …/best-practices/websockets/ | دیدم |
| E3 | Workers رایگان: ۱۰۰٬۰۰۰ درخواست در روز، ۱۰ میلی‌ثانیه CPU، خطای 1027 بعد از سقف، بازنشانی نیمه‌شب UTC | developers.cloudflare.com/workers/platform/limits/ | دیدم |
| E3b | «WebSocket messages routed through a Worker do not count as requests.» | developers.cloudflare.com/workers/platform/pricing/ | گزارش |
| E4 | «An individual Object has a soft limit of 1,000 requests per second.» ذخیره‌سازی حساب رایگان ۵ گیگابایت | developers.cloudflare.com/durable-objects/platform/limits/ | دیدم |
| E25 | GitHub Releases: «Each file included in a release must be under 2 GiB. There is no limit on the total size of a release, nor bandwidth usage.» | docs.github.com/en/repositories/releasing-projects-on-github/about-releases | دیدم |
| E25 | درخواست بازه‌ای روی فایل انتشار: پاسخ 302 و سپس `206 Partial Content` با `Accept-Ranges: bytes` | آزمون روی یک فایل انتشار `protomaps/go-pmtiles` | آزمودم |
| E25 | GitHub Actions: «Standard GitHub-hosted runners in public repositories» رایگان می‌ماند | docs.github.com/en/billing/concepts/product-billing/github-actions | دیدم |
| E25 | GitHub مجوز OFAC برای ارائهٔ سرویس به توسعه‌دهندگان ساکن ایران دارد | docs.github.com/en/site-policy/other-site-policies/github-and-trade-controls | گزارش |
| E31 | Supabase رایگان: ۲۰۰ اتصال هم‌زمان، ۲ میلیون پیام در ماه، توقف پروژه بعد از ۷ روز کم‌کاری | supabase.com/docs/guides/realtime/limits ، supabase.com/pricing | گزارش |
| E31 | Firebase Spark: ۱۰۰ اتصال هم‌زمان Realtime Database | firebase.google.com/docs/database/usage/limits | گزارش |
| E31 | HiveMQ Cloud Serverless در ۲۰۲۶-۱۲-۳۱ بازنشسته می‌شود | docs.hivemq.com/hivemq-cloud/serverless-end-of-life.html | گزارش |
| E31 | Deno Deploy در آوریل ۲۰۲۷ تعطیل می‌شود | deno.com/deploy/pricing | گزارش |
| E31 | Oracle Always Free و Koyeb کارت بانکی می‌خواهند؛ Fly.io رایگانِ دائمی ندارد؛ Render بعد از ۱۵ دقیقه بی‌کاری می‌خوابد | docs.oracle.com (Free Tier) ، koyeb.com/docs/faqs/pricing ، docs.fly.io/about/pricing ، render.com/docs/free | گزارش |
| E39 | Cloudflare: «may terminate certain services if it identifies users as coming from those countries»؛ و برای ایران «some free and paid services are authorized» (دو نوشتهٔ ۲۰۲۲) | blog.cloudflare.com/applying-human-rights-frameworks-to-our-approach-to-abuse/ ، blog.cloudflare.com/the-challenges-of-sanctioning-the-internet/ | گزارش |

## نقشه

| # | واقعیت | منبع | سطح |
|---|---|---|---|
| E21 | `tile.openstreetmap.org`: «Offline use is not permitted»؛ پیش‌دانلود ممنوع؛ بدون SLA؛ User-Agent مشخص الزامی | operations.osmfoundation.org/policies/tiles/ | دیدم |
| E22 | OpenFreeMap: «completely free service provided “as-is”»؛ دانلود آفلاین هر بار حداکثر ۳٬۰۰۰ tile و ۵۰ مگابایت با حداکثر ۴ درخواست موازی و User-Agent یکتا؛ «may discontinue it at any time without notice» | openfreemap.org/tos/ | دیدم |
| E22 | OpenFreeMap: بدون سقف درخواست، بدون کلید، استفادهٔ تجاری مجاز، انتساب الزامی؛ سبک‌های Positron، Bright، Liberty | openfreemap.org ، openfreemap.org/quick_start/ | گزارش |
| E23 | MapLibre Android: PMTiles از 11.7.0 با پیشوند `pmtiles://`؛ «PMTiles sources do not support offline pack downloads or caching.» | maplibre.org/maplibre-native/android/examples/data/PMTiles/ | دیدم |
| E23 | انتشارها: `android-v13.7.1` (۲۰۲۶-۱۰-۱۵)، `ios-v7.0.0` (۲۰۲۶-۱۰-۲۸) | api.github.com/repos/maplibre/maplibre-native/releases | دیدم |
| E23 | مجوز BSD دوبندی؛ `minSdk 23`؛ iOS از 6.10.0 PMTiles دارد؛ `pmtiles://asset://` در 13.7.1 | github.com/maplibre/maplibre-native (README، build.gradle.kts، CHANGELOG) | گزارش |
| E23 | شکل‌دهی حروف عربی در هستهٔ بومی هست (ICU: `u_shapeArabic`، `ubidi_setPara`). باگ باز #4513: با `font-faces` (HarfBuzz) برچسب‌های راست‌به‌چپ برعکس و جدا کشیده می‌شوند؛ مسیر پیش‌فرض glyph PBF درست است | github.com/maplibre/maplibre-native/issues/4513 ، `platform/default/src/mbgl/text/bidi.cpp` | گزارش |
| E24 | `pmtiles extract` از فایل محلی یا دوردست با `--region` یا `--maxzoom` | docs.protomaps.com/pmtiles/cli | دیدم |
| E24 | planetiler خروجی PMTiles می‌دهد و نمایهٔ OpenMapTiles دارد؛ انتساب «© OpenMapTiles © OpenStreetMap contributors» | github.com/onthegomap/planetiler (README) | دیدم |
| E26 | فایل ایران Geofabrik: ۲۱۹ مگابایت، به‌روزرسانی روزانه، ODbL | download.geofabrik.de/asia/iran.html | گزارش |
| E27 | انتساب OSM: نام «OpenStreetMap» و روشن بودن مجوز ODbL، در گوشهٔ نقشه | osmfoundation.org/wiki/Licence/Attribution_Guidelines | گزارش |

## مسیریابی، ناوبری، جست‌وجو

| # | واقعیت | منبع | سطح |
|---|---|---|---|
| E16 | valhalla-mobile: «builds valhalla as a static iOS or shared Android library»؛ `route` و `trace_route` و… «run entirely against the tiles on the device»؛ `route` می‌تواند قالب OSRM بدهد؛ نشان Valhalla 3.9.2؛ انتشار 0.6.6 در ۲۰۲۶-۱۱-۱۶؛ `minSdk 24`؛ tileها به‌صورت tar یا پوشه در پوشهٔ اپ | github.com/Rallista/valhalla-mobile (README، build.gradle.kts، API انتشارها، مستندات Dokka) | دیدم |
| E17 | Valhalla: پوشهٔ `locales` فایل `fa` ندارد | api.github.com/repos/valhalla/valhalla/contents/locales | دیدم |
| E17 | ساخت tile با تصویر `ghcr.io/valhalla/valhalla-scripted` و متغیر `tile_urls` | github.com/valhalla/valhalla (docker/README.md) | دیدم |
| E17 | Valhalla: مجوز MIT؛ مدل‌های هزینه شامل auto، bicycle، pedestrian، motor_scooter، motorcycle (بتا)؛ انتشار 3.9.3 در ۲۰۲۶-۱۱-۱۷ | valhalla.github.io/valhalla/api/route/api-reference/ ، README | گزارش |
| E17 | osrm-text-instructions هم ترجمهٔ `fa` ندارد | github.com/Project-OSRM/osrm-text-instructions (languages/translations) | گزارش |
| E18 | Ferrostar: «No funky strings; just BSD.»؛ «We consider Ferrostar ready for use in production iOS and Android apps» ولی «still labeling it **beta**»؛ انتشار 0.59.0 در ۲۰۲۶-۱۰-۲۲ | github.com/stadiamaps/ferrostar (guide/src/intro.md، API انتشارها) | دیدم |
| E18 | `CustomRouteProvider` برای «local route generation»؛ کمک‌تابع `createRouteFromOsrm` | guide/src/route-providers.md | دیدم |
| E18 | سرویس foreground خودکار در طول سفر با `foregroundServiceType="location"`؛ «you must call stop on Ferrostar core to stop the notification. It does not automatically close out when the user arrives» | guide/src/android-foreground-service.md | دیدم |
| E18 | `AndroidLocationProvider` برای «*any* Android phone, including ones without Google Play Services»؛ `AndroidTtsObserver` با موتور گفتار اندروید | guide/src/android-getting-started.md | دیدم |
| E18 | `minSdk 25`، `compileSdk 37`؛ نسخه‌های ساخت خودش: AGP 9.1.1، Kotlin 2.3.20، OkHttp 5.3.2، maplibre-compose 0.13.0 | android/core/build.gradle ، android/gradle/libs.versions.toml | دیدم |
| E19 | سرورهای مسیریابی FOSSGIS: «Maximum one request per second.»؛ «each service is backed by only a single server. We do not guarantee availability.»؛ «Commercial use is only permitted if the use of the services does not constitute a substantial part of an online offering.»؛ نشانی نباید در اپ سخت‌کد شود | fossgis.de/arbeitsgruppen/osm-server/nutzungsbedingungen/ | دیدم |
| E19 | openrouteservice: «an API key must not be used client-side in an application» | giscience.github.io/openrouteservice/frequently-asked-questions | گزارش |
| E19 | GraphHopper: «Offline routing is no longer officially supported» | github.com/graphhopper/graphhopper (README) | گزارش |
| E20 | Nominatim: حداکثر یک درخواست در ثانیه؛ تکمیل خودکار ممنوع؛ User-Agent مشخص؛ «Apps must make sure that they can switch the service at our request at any time» | operations.osmfoundation.org/policies/nominatim/ | دیدم |
| E20 | Photon: «search-as-you-type»؛ «Extensive usage will be throttled or completely banned. We do not give guarantees for availability»؛ Apache 2.0 | github.com/komoot/photon (README) | دیدم |
| E20 | یک آزمون تکی: Photon برای «تهران» نتیجه داد و `lang=fa` را رد کرد؛ Nominatim با `Accept-Language: fa` نام فارسی برگرداند. سیاست رسمی نیست | photon.komoot.io ، nominatim.openstreetmap.org | گزارش |

## اندروید، گوگل، اپل

| # | واقعیت | منبع | سطح |
|---|---|---|---|
| E5 | با سرویس foreground «Your app retains access when it's placed in the background, such as when the user presses the Home button … or turns their device's display off.» همان صفحه: «An app requires background location access if a feature within the app constantly shares location with other users» | developer.android.com/develop/sensors-and-location/location/permissions | دیدم |
| E6 | نوع `location`: «Long-running use cases that require location access, such as navigation and location sharing.» پیش‌شرط: موقعیت‌یاب روشن و مجوز COARSE یا FINE. «you cannot create a location foreground service while your app is in the background, unless you've been granted the ACCESS_BACKGROUND_LOCATION» | developer.android.com/develop/background-work/services/fgs/service-types | دیدم |
| E7 | شروع سرویس از پس‌زمینه: اندروید ۱۲+ استثنا، ۱۴+ `SecurityException`. محدودیت زمانی اندروید ۱۵ فقط `dataSync` و `mediaProcessing`. آخرین نسخهٔ پایدار اندروید ۱۷ (API 37). Google Play از ۲۰۲۶-۰۸-۳۱ هدف API 36 می‌خواهد | developer.android.com/develop/background-work/services/fgs/restrictions-bg-start ، …/fgs/timeout ، support.google.com/googleplay/android-developer/answer/11926878 | گزارش |
| E8 | «Apps don't need to request the POST_NOTIFICATIONS permission in order to launch a foreground service.» با رد اعلان، اعلان سرویس فقط در Task Manager دیده می‌شود | developer.android.com/develop/ui/views/notifications/notification-permission | گزارش |
| E9 | «Pass the largest possible value when using setIntervalMillis()… Reserve intervals of a few seconds for foreground use cases.» | developer.android.com/develop/sensors-and-location/location/battery | دیدم |
| E10 | Doze: «Suspends network access.» جدول دیگر برای سرویس foreground می‌گوید شبکه «No restrictions». هیچ صفحه‌ای نمی‌گوید کدام غالب است | developer.android.com/training/monitoring-device-state/doze-standby ، developer.android.com/topic/performance/power/power-details | گزارش |
| E11 | Google Play: اپ پایش فقط برای والدین یا سازمان؛ «These apps cannot be used to track anyone else (a spouse, for example) even with their knowledge and permission, regardless if persistent notification is displayed.» دربارهٔ اشتراک دوطرفهٔ خودخواسته چیزی نمی‌گوید | support.google.com/googleplay/android-developer/answer/9888380 | دیدم |
| E12 | افشا باید داخل خود اپ باشد و اقدام موافقت کاربر بخواهد؛ حذف حساب از داخل اپ؛ فرم Data safety | support.google.com/googleplay/android-developer/answer/10144311 | گزارش |
| E13 | فهرست کشورهای ثبت‌نام توسعه‌دهندهٔ Play: ایران نیست (ردیف‌های I: Iceland، India، Indonesia، Iraq، Ireland، Israel، Italy) | support.google.com/googleplay/android-developer/answer/9306917 | دیدم |
| E13 | هزینهٔ ثبت‌نام ۲۵ دلار یک‌باره؛ حساب شخصی تازه ۱۲ آزمایشگر به مدت ۱۴ روز | support.google.com/googleplay/android-developer/answer/6112435 ، …/answer/14151465 | گزارش |
| E14 | تأیید توسعه‌دهندهٔ اندروید: از ۲۰۲۶-۰۹-۳۰ فقط در فروشگاه‌های مشخص؛ «global rollout in 2027». «developers located in these regions won't be able to complete Android developer verification. However, the … checks won't run on certified Android devices physically located in comprehensively sanctioned countries.» نصب با adb بدون تأیید؛ «advanced flow» با یک روز انتظار برای نصب از توسعه‌دهندهٔ تأییدنشده | developer.android.com/developer-verification/guides/faq | دیدم |
| E15 | عضویت اپل ۹۹ دلار در سال؛ حساب رایگان تا ۳ دستگاه و ۷ روز. با مجوز «هنگام استفاده» و حالت پس‌زمینهٔ موقعیت، اپ در پس‌زمینه ادامه می‌دهد. حذف حساب در اپ الزامی (5.1.1(v)). «Farsi» در فهرست VoiceOver/Read & Speak | developer.apple.com/support/enrollment/ ، …/support/compare-memberships/ ، مستندات Core Location ، …/app-store/review/guidelines/ ، apple.com/ios/feature-availability/ | گزارش |
| E28 | Tink: نوع پیشنهادی `DHKEM_X25519_HKDF_SHA256_HKDF_SHA256_AES_256_GCM` (HPKE، RFC 9180) | developers.google.com/tink/hybrid | دیدم |
| E28 | `tink-java` نسخهٔ 1.24.0 (۲۰۲۶-۱۰-۱۶) | api.github.com/repos/tink-crypto/tink-java/releases/latest | دیدم |
| E29 | Kotlin 2.4.21 (۲۰۲۶-۱۰-۰۸)؛ AGP 9.5.2؛ Compose BOM 2026.11.01 | API انتشارهای GitHub ، dl.google.com/dl/android/maven2 (maven-metadata) | دیدم |
| E30 | `flutter_background_geolocation` و `react-native-background-geolocation`: «A license is required for RELEASE builds on both iOS and Android.» | github.com/transistorsoft/… | گزارش |
| E30 | Ferrostar برای Flutter بستهٔ رسمی ندارد؛ React Native «pre-alpha» در راهنما. بستهٔ جامعهٔ `ferrostar_flutter` 0.1.4 «has not been driven in a vehicle yet» | guide/src/intro.md (دیدم) ، pub.dev/packages/ferrostar_flutter (گزارش) | دیدم / گزارش |

## ایران

| # | واقعیت | منبع | سطح |
|---|---|---|---|
| E32 | نشان، شرایط استفاده، بند ۴-۱-۴: نباید «از سرویس برای ایجاد یا بهبود یک سرویس یا محصول رقیب استفاده کنید»؛ بند ۴-۱-۱۸: کش یا ذخیرهٔ غیرمجاز ممنوع | platform.neshan.org/Tos/ | دیدم |
| E32 | نشان پلن رایگان ندارد؛ سه ماه اول ماهانه ۲۰۰ هزار تومان اعتبار؛ مسیریابی ۴۰ هزار تومان برای هر هزار مقصد | platform.neshan.org/FAQ/ ، platform.neshan.org/Pricing/ | گزارش |
| E33 | Map.ir: «همیشه رایگان … تا سقف هزار درخواست در روز». بلد: سهمیهٔ ماهانهٔ رایگان (tile برداری ۲ میلیون؛ جست‌وجو ۱٬۰۰۰)، بدون API مسیریابی، کش و محصول رقیب ممنوع | corp.map.ir/map-services/plans/ ، services.balad.ir/pricing ، services.balad.ir/faq | گزارش |
| E34 | مایکت: «ثبت نام به عنوان توسعه‌دهنده در مایکت کاملا به صورت رایگان است و مبلغی جهت حق اشتراک سالیانه از توسعه‌دهنده گرفته نمی‌شود» | myket.ir/docs/publishing-guide/getting-started/developer-agreement | دیدم |
| E34 | مایکت: مجوز موقعیت فقط برای ویژگی مرتبط؛ اپ‌های مرتبط با اطلاعات حساس «نیازمند دریافت مجوز از سازمان رسانه‌های دیجیتال» (شمول اشتراک موقعیت نامعلوم) | myket.ir/docs/publishing-rules/… | گزارش |
| E35 | کافه‌بازار: «مبلغ ۴۰۰۰۰۰ ریال … به عنوان حق اشتراک سالیانه»؛ کد ملی، تصویر کارت ملی، و شماره‌ای که با کد ملی مالک سیم‌کارت بخواند. موقعیت دادهٔ «حساس» است و رضایت صریح می‌خواهد. (صفحه برای نویسنده بار نشد) | developers.cafebazaar.ir/fa/document/getting-started/contract/ ، …/sign-up/ ، …/rule/rules/privacy/ | گزارش |
| E36 | ابر آروان، بستهٔ پایهٔ رایگان: «۵ گیگابایت ذخیره‌سازی» | arvancloud.ir/fa/pricing/free | دیدم |
| E36 | ابر آروان: ۲۰ گیگابایت ترافیک؛ رایانش لبه ۱۰۰ هزار درخواست در ماه. لیارا: «تا زمان اتصال اینترنت بین‌الملل، هاست و دیتابیس رایگان ارائه نمی‌شود». همروش و چابکان: اعتبار آزمایشی. رانفلر: رایگانِ سه‌ماهه | arvancloud.ir/fa/pricing/free ، liara.ir/products/free-cloud-host/ ، hamravesh.com/pricing ، chabokan.net/pricing/ ، runflare.com | گزارش |
| E37 | اندازه‌گیری‌های OONI از ایران، ۲۰۲۶-۰۹-۰۱ تا ۲۰۲۶-۱۱-۲۴ (موفق / کل): `github.com` ۷۸۵/۸۴۱، `raw.githubusercontent.com` ۴۲۱/۴۲۷، `www.openstreetmap.org` ۴۴۱/۴۶۶، `fcm.googleapis.com` ۴۲۴/۴۳۳. برای `workers.dev`، `openfreemap.org`، `objects.githubusercontent.com`، `nominatim` و `tile.openstreetmap.org` صفر اندازه‌گیری. شاهد ضعیف: کاوشگرها کم‌اند و ممکن است پشت VPN باشند | api.ooni.org/api/v1/aggregation | گزارش |
| E38 | «Iranian citizens have experienced two national Internet shutdowns this year. The first began on January 8…»؛ دومی از ۲۸ فوریه، ترافیک «well under 1% of previous levels»؛ بازگشت جزئی «87 days after the second shutdown started»، تا ۴۰٪ اوج ۲۰۲۶ | blog.cloudflare.com/iran-internet-partially-restored-may-2026/ | دیدم |

## آنچه تأیید نشد

این‌ها در برنامه با `[تأییدنشده]` آمده‌اند و هر کدام یک آزمایش یا یک کار مالک دارند.

1. دسترسی از ایران بدون VPN به `*.workers.dev`، OpenFreeMap، فایل‌های انتشار GitHub (`objects.githubusercontent.com`)، Photon و Nominatim → آزمایش S1.
2. اینکه Cloudflare ثبت‌نام از ایران یا بدون کارت بانکی را می‌پذیرد → M0، کار مالک.
3. صدای فارسی در موتور گفتار اندروید (فهرست رسمی پیدا نشد) → S6.
4. حجم بستهٔ PMTiles ایران و حجم tileهای Valhalla ایران (هیچ‌جا مستند نیست) → S2 و S3.
5. شبکه در Doze با سرویس foreground، و رفتار بهینه‌ساز باتری سازنده‌ها → S4.
6. نام دقیق artifact اندرویدی Tink؛ پشتیبانی Ed25519 در Tink و در WebCrypto محیط Workers → M0.
7. پشتیبانی WebSocket در رایانش لبهٔ ابر آروان.
8. شمول «مجوز سازمان رسانه‌های دیجیتال» مایکت برای اپ اشتراک موقعیت؛ مبلغ فعلی حق اشتراک کافه‌بازار.
9. سازگاری خروجی planetiler با سبک‌های OpenFreeMap → S2.
10. امکان دادن مدیر سرویس foreground خودمان به Ferrostar → S5.
11. وضعیت امروزِ اتصال بین‌الملل ایران.
12. اینکه سقف روزانهٔ رایگان Durable Objects پیام‌های WebSocket را با همان نسبت ۲۰ به ۱ می‌شمارد (صفحه نسبت را «برای صورت‌حساب» تعریف کرده) → S7. کل برآورد ظرفیت برنامه به این بسته است.

## یادداشت

چند صفحهٔ مستندات Supabase متنی خطاب به ایجنت‌های هوش مصنوعی داشت که می‌خواست گزارش بازخورد ثبت شود. نادیده گرفته شد.
