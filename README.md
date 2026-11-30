# MealRoutine

Personal iOS meal planner. The week, already planned.

TR-first UI. Local-first Swift, SwiftUI, and SwiftData. Minimum iOS 18. V1 has no backend or login. The week, grocery list, and cooking stay on device. Opening a remote recipe photo is the only network call, and only when that photo is not already cached. Bundled catalog photos load from the app bundle and do not use the network.

Recipe data: UniTools — theunitools.com (CC BY-SA 4.0)

## Open in Xcode

1. On a Mac, clone this repo and open `MealRoutine.xcodeproj` (Xcode 16 or newer).
2. Select the **MealRoutine** scheme and an iOS 18+ simulator.
3. If you run on a device, pick your Development Team under Signing & Capabilities. The simulator can use Sign to Run Locally.
4. Run. The first launch imports `MealRoutine/Recipes/recipes.v1.json` into SwiftData.

## UI tests

The **MealRoutine** scheme Test action already includes `MealRoutineUITests` (bundle id `com.berkaydursun.mealroutine.app.uitests`, team `L99MZR5MXZ`, host `MealRoutine`). `SmokeUITests` launches with `-uitest`: in-memory SwiftData, a fixed Istanbul clock, no household or product network, and a seeded week, pantry, and market card. On a Mac, with an iPhone 17 Pro simulator installed:

```bash
xcodebuild test -scheme MealRoutine -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:MealRoutineUITests
```

The same command is `Tools/run_ui_tests.sh`. `-only-testing:MealRoutineUITests` runs every test in that target, including `HouseholdFlowUITests`.

## V3 Personal Recipe Collection

On branch `v3.0-import` (or a PR into that branch), a shared link is only a source. MealRoutine does not download or reconstruct the recipe.

Share to MealRoutine, tap **Deneyeceğim**, and the discovery lands in Tarifler → **Denenecek** with its title, URL, platform, and image when the system provides them. No ingredients are required yet. **Tarifi tamamla** or Tarifler → **+** → **Yeni tarif** opens the same editor. A recipe becomes **Pişirmeye hazır** only after a name, at least one ingredient with a quantity, at least one step, and servings. Only those recipes enter the week, the grocery list, and Meal Memory. Favorites stay the existing Sevdiklerim heart.

The share sheet target is `MealRoutineShare` (`group.com.mealroutine.app`). It writes a capture file before it closes, and the app copies that into SwiftData on the next launch. On the simulator, **Yeni tarif** works without the extension. The share sheet needs the App Group signed. Duplicate detection compares a normalized source URL and never overwrites a saved recipe.

`project.yml` is an optional [XcodeGen](https://github.com/yonaskolb/XcodeGen) spec. You do not need it to open the checked-in project. Running `xcodegen generate` rewrites `MealRoutine.xcodeproj`.

## V5 Smart Pantry

Profil → Evdekiler. Ortak pantry sunucudadır (`0012_pantry`). Kişisel pantry, kullanıcı aktar veya kopyala demeden eve karışmaz. Market eksik miktarı pantry’den hesaplayabilir, stoktan düşebilir veya alınanı pantry’ye ekleyebilir. “Bitti” miktarı sıfırlar ve silmeden önce üç seçenek sorar. Ayrıntı: `docs/v5-smart-pantry.md`. Sürüm `5.0.0`.

## V4.1 API

Shared household data is server-authoritative. The database is Postgres on your Mac, not a hosted service. Schema files are `server/db/migrations/`. Setup commands are in `server/db/README.md`. The **MealRoutine Local** scheme still uses test mode (`FakeHouseholdBackend`) and, when test mode is off, calls `http://localhost:8080`. That local Info.plist allows cleartext only on the local network so the simulator can reach the API.

## V4 Household

Optional Sign in with Apple and CloudKit. Without a household, This Week stays the personal plan. With one, two people share the week, reactions, a this-week veto (not Never Again), the grocery checks, and a short decision history. Personal meal memory is not copied. See `docs/v4-household.md`.

No paid Apple Developer account: open the **MealRoutine Local** scheme (`Debug-Local`, no Sign in with Apple / iCloud / Push entitlements), run on a simulator, then Profil → Birlikte planla → **Test modu**. That path is one device and a fake partner. It does not prove CloudKit sync or real push.

## V1 scope

- Onboarding: welcome, then four steps (household, dislikes, up to 8 taste ratings, summary). The week is created only from “Haftamı oluştur” on the summary. Household size is 1–8, evenings are 1–7, max cook time is 30 / 45 / 60 / 90 minutes (default 60). Egg and eggs share one “Yumurta” dislike chip.
- Tabs: **Bu Hafta**, **Tarifler**, **Market**, **Profil**.
- This week is filled by a deterministic recommender: cook time, disliked ingredients, and Never-again are hard filters; the curated score and Loved still boost; meals cooked or planned in the last 21 days rank lower; the same week avoids repeating cuisine, course, protein, and tags. No LLM.
- Grocery list merges UniTools ingredient `id`s. Equivalent unit spellings sum together, and grams convert with kilograms (millilitres with litres). Incompatible units stay on separate rows and are flagged. Each evening scales from the recipe base to that meal’s servings (1–8). The default is the household size. Recipe detail shows the same scaled amounts. **Porsiyonu kaydet** on Profile locks the household onto every evening; on a planned meal it locks that evening only.
- UniTools summaries and cooking steps are Turkish localizations of the UniTools text. English source strings stay on those rows for CC BY-SA attribution. MealRoutine original dinners are separate bilingual text and do not use that license. Names and the rest of the UI are Turkish.
- No ads, paywall, or LLM calls. When a catalog row has a bundled photo (`photo.bundle`) or an HTTPS `photo` URL, recipe detail shows it under the title and the week and recipe lists show a fixed thumbnail. Bundled photos are 16:9 JPEGs in `MealRoutine/Recipes/Photos/` and are credited `Görsel: MealRoutine`. Remote photos still show `Fotoğraf: author · license` and are cached on disk after the first successful fetch. A fork-and-knife placeholder is used when the recipe has no photo, or when a remote image is not cached and cannot be fetched. Planning, the grocery list, and cooking do not wait on the network.

## Recipe data

Bundled catalog: `MealRoutine/Recipes/recipes.v1.json` (325 dinners: 124 UniTools + 201 MealRoutine originals, as UniTools rows are independently rewritten).

Turkish ingredient alias reference: `MealRoutine/Recipes/ingredient-aliases.tr.json`.

UniTools rows stay UniTools World Recipes, CC BY-SA 4.0. Do not scrape commercial recipe sites into those rows. Dataset derivatives of the UniTools rows stay CC BY-SA 4.0. App code may stay under its own license. UniTools photo files stay on UniTools URLs with the catalog's own author and license; they are not replaced with other images.

The original Turkish evening pack, and rewritten former UniTools rows, are MealRoutine text. Those rows use `source.provider` `mealroutine` and license `MealRoutine original`, not CC BY-SA. Recipe detail shows that credit, and a separate photo line when a photo is on screen. Rewritten originals use a bundled AI photo (`photo.bundle`, credit `Görsel: MealRoutine`). Remaining un-rewritten originals, and some UniTools rows that had no picture, may still use an HTTPS `upload.wikimedia.org` file under CC0, CC BY, or CC BY-SA. The fork-and-knife placeholder covers a row that still has no photo. UniTools photo URLs on rows that have not been rewritten are unchanged. Adding recipes or photos changes the catalog file bytes, so the import fingerprint (`schemaVersion` plus FNV-1a) changes and the next launch re-imports. `schemaVersion` stays 1.

`Recipe.photoURL`, `photoAuthor`, and `photoLicense` are already on the SwiftData model. Seed copies a bundled `photo.bundle` as `bundle:{filename}` with author `MealRoutine`, or copies `photo.url`, `photo.author`, and `photo.license`, or empty strings when `photo` is null. The catalog file bytes are the import fingerprint, and showing photos does not add model fields, so no SwiftData migration is required.

Recipe data: UniTools — theunitools.com (CC BY-SA 4.0)

---

# MealRoutine

Kişisel iOS yemek planlayıcı. Haftan, önceden planlı.

Arayüz önce Türkçe. Swift, SwiftUI ve SwiftData; veri cihazda. En düşük sürüm iOS 18. V1'de hesap ve sunucu yok. Hafta, market ve pişirme cihazda kalır. Tarif fotoğrafı, yalnızca önbellekte yoksa ağ ister.

Recipe data: UniTools — theunitools.com (CC BY-SA 4.0)

## Xcode'da açmak

1. Repoyu Mac'te klonla ve `MealRoutine.xcodeproj` dosyasını aç (Xcode 16 veya daha yeni).
2. **MealRoutine** şemasını ve iOS 18+ bir simülatör seç.
3. Gerçek cihazda çalıştıracaksan Signing & Capabilities altından Development Team seç. Simülatör için Sign to Run Locally yeter.
4. Çalıştır. İlk açılışta `MealRoutine/Recipes/recipes.v1.json` SwiftData'ya alınır.

## Arayüz testleri

**MealRoutine** şemasının Test eylemi `MealRoutineUITests` hedefini içerir (bundle id `com.berkaydursun.mealroutine.app.uitests`, takım `L99MZR5MXZ`, host `MealRoutine`). `SmokeUITests`, `-uitest` ile açılır: bellek içi SwiftData, sabit İstanbul saati, kapalı household ve ürün ağı, hazır hafta, kiler ve market kartı. Mac’te iPhone 17 Pro simülatörü kuruluysa:

```bash
xcodebuild test -scheme MealRoutine -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:MealRoutineUITests
```

Aynı komut `Tools/run_ui_tests.sh` içindedir. `-only-testing:MealRoutineUITests` o hedefin bütün testlerini koşar; `HouseholdFlowUITests` de buna dahildir.

V3 kişisel tarif koleksiyonudur. Paylaşılan adres yalnızca kaynaktır; sayfa indirilmez ve tarif metni uydurulmaz. **Deneyeceğim** tarifi Denenecek listesine koyar. **Tarifi tamamla** ve **Yeni tarif** aynı formu kullanır. Haftaya, markete ve yemek hafızasına yalnız pişirmeye hazır tarifler girer.

`project.yml`, isteğe bağlı bir XcodeGen tarifidir. Projeyi açmak için gerekmez. `xcodegen generate` mevcut `MealRoutine.xcodeproj` dosyasını yeniden yazar.

## V1 kapsamı

- Kurulum: karşılama, sonra dört adım (ev, sevmediğin malzemeler, en fazla 8 tat puanı, özet). Hafta yalnızca özetteki “Haftamı oluştur” ile kurulur. Ev halkı 1–8, akşam 1–7, en fazla pişirme 30 / 45 / 60 / 90 dk (varsayılan 60). Yumurta chip’i `egg` ve `eggs` kimliklerini birlikte saklar.
- Sekmeler: **Bu Hafta**, **Tarifler**, **Market**, **Profil**.
- Hafta, deterministik bir öneri motoruyla dolar: süre, sevmediğin malzeme ve “bir daha asla” elenir; kürasyon skoru ve Sevdim hâlâ yükseltir; son 21 günde pişen veya planlanan tarif geride kalır; aynı hafta mutfak, tür, protein ve etiketi tekrarlamamaya çalışır. LLM yok.
- Market listesi, UniTools malzeme `id` değerlerini toplar. Eş anlamlı birimler birleşir; gram ile kilogram ve mililitre ile litre çevrilir. Uyumsuz birimler ayrı satırda kalır ve işaretlenir. Her akşam, tarif tabanından o akşamın porsiyonuna ölçeklenir (1–8). Varsayılan ev halkıdır. Tarif detayı aynı ölçekli miktarı gösterir. Profil’de **Porsiyonu kaydet** ev halkını bütün akşamlara yazar; planlı bir akşamda yalnız o akşamı kilitler.
- UniTools satırlarında özet ve pişirme adımları, kaynak metnin Türkçe yerelleştirmesidir. İngilizce kaynak CC BY-SA atfı için o satırlarda durur. MealRoutine özgün akşam tarifleri ayrı iki dilli metindir ve bu lisansı taşımaz. İsimler ve arayüzün geri kalanı Türkçe.
- Reklam, ödeme duvarı ve LLM yok. Katalog satırında paket içi fotoğraf (`photo.bundle`) veya HTTPS `photo` adresi varsa tarif detayında başlığın altında, hafta ve tarif listesinde sabit bir küçük görsel olarak gösterilir. Paket içi görseller `MealRoutine/Recipes/Photos/` altındaki 16:9 JPEG’lerdir; kredi satırı `Görsel: MealRoutine` olur. Uzak fotoğraflar `Fotoğraf: yazar · lisans` gösterir ve ilk başarılı indirmede önbelleğe yazılır. Fotoğraf yoksa veya uzak görsel önbellekte olmayıp indirilemiyorsa çatal-bıçak yer tutucusu kalır. Hafta, market ve pişirme ağı beklemez.

## Tarif verisi

Paket: `MealRoutine/Recipes/recipes.v1.json` (325 akşam yemeği: 124 UniTools + 201 MealRoutine özgün; UniTools satırları bağımsız olarak yeniden yazılıyor).

Türkçe malzeme eşanlamlıları: `MealRoutine/Recipes/ingredient-aliases.tr.json`.

UniTools satırları UniTools World Recipes, CC BY-SA 4.0 olarak durur. Bu satırlara ticari tarif sitesi kazınmaz. UniTools türevleri CC BY-SA 4.0 kalır. Uygulama kodu kendi lisansında durabilir. UniTools fotoğrafları kendi adresinde kalır; yazar ve lisans katalogdaki `photo` alanıdır.

Özgün Türkçe akşam paketi ve yeniden yazılan eski UniTools satırları MealRoutine metnidir. `source.provider` değeri `mealroutine`, lisans `MealRoutine original` olur; CC BY-SA taşımaz. Tarif detayı bu krediyi gösterir. Fotoğraf varsa altında ayrı bir kredi satırı durur. Yeniden yazılan özgün satırlar paket içi yapay zekâ görseli kullanır (`photo.bundle`, kredi `Görsel: MealRoutine`). Henüz yeniden yazılmamış özgün satırlar ve fotoğrafı olmayan bazı UniTools satırları `upload.wikimedia.org` üzerinde CC0, CC BY veya CC BY-SA bir dosya kullanmaya devam edebilir. Eşleşen açık lisanslı kare yoksa çatal-bıçak yer tutucusu kalır. Yeniden yazılmamış UniTools satırlarındaki fotoğraf adresleri değişmedi. Eklenen tarif veya fotoğraf dosya baytını değiştirdiği için içe aktarma parmak izi (`schemaVersion` + FNV-1a) değişir ve sonraki açılış kataloğu yeniden alır. `schemaVersion` 1 olarak kalır.

`Recipe.photoURL`, `photoAuthor` ve `photoLicense` SwiftData modelinde zaten var. Seed, paket içi `photo.bundle` değerini `bundle:{dosyaadı}` olarak ve yazarını `MealRoutine` olarak yazar; yoksa `photo.url`, `photo.author` ve `photo.license` değerlerini yazar; `photo` yoksa boş metin kalır. İçe aktarma parmak izi katalog dosyasının baytlarıdır. Fotoğraf göstermek modele yeni alan eklemez, SwiftData göçü gerekmez.

Recipe data: UniTools — theunitools.com (CC BY-SA 4.0)
