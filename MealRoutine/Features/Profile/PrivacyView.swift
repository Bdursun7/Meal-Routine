import SwiftUI

/// About, catalog attribution, and a short local-only privacy explanation. Not a legal policy.
struct PrivacyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                section("Kaynak ve fotoğraf") {
                    Text(Attribution.mealRoutine)
                        .font(MealFont.text(.body, weight: .semibold))
                        .textSelection(.enabled)
                    Text("Paket içindeki 325 akşam yemeği MealRoutine özgün metnidir ve CC BY-SA taşımaz. Katalog fotoğrafları da MealRoutine özgün görselleridir; kredi satırı Görsel: MealRoutine olur. İçe aktardığın kişisel tariflerde kaynak ve fotoğraf kredisi tarifin kendi satırında durur.")
                    Text("Açılmış bir fotoğraf cihazda kalır. Fotoğraf yoksa veya henüz indirilmediyse çatal-bıçak görseli durur. Hafta, market ve pişirme fotoğrafsız da çalışır.")
                        .foregroundStyle(.secondary)
                }

                section("Gizlilik") {
                    Text("Kişisel plan, puanlar ve yemek hafızan bu telefonda durur. Ev halkına katılmazsan buluta çıkmaz.")
                    Text("Tek başına kullanırken haftan, tercihlerin, puanların, yemek hafızan, market listen ve kaydettiğin tarifler cihazdan çıkmaz. Ev halkı kurarsan ortak plan, tepkiler, market işaretleri, profil fotoğrafları ve planlama için gereken kısa sinyaller yalnızca o evin üyelerine gider. Kişisel hafıza kopyalanmaz. Konum istenmez.")
                        .foregroundStyle(.secondary)
                    Text("Tarif kataloğu uygulamayla birlikte gelir. Bir tarif fotoğrafı yalnızca önbellekte yoksa indirilir ve telefonda kalır.")
                        .foregroundStyle(.secondary)
                    Text("Kullanım olayları, örneğin planın oluşması, yalnızca bu cihazdaki günlüğe yazılır. Apple kimliği yalnızca ev halkı açıldığında saklanır ve reklam için kullanılmaz.")
                        .foregroundStyle(.secondary)
                    Text("Hesabınla giriş yaptığında adın, e-postan, kişisel tariflerin, profil fotoğrafın ve yemek hafızan sunucuda durur. Verilerimi indir kendi JSON kopyanı verir. Hesabımı sil kişisel veriyi, fotoğrafı, girişleri ve cihaz jetonlarını kaldırır. Ortak evde başka üyeler kalırsa ev onlara kalır. Son üye ev halkını da kapatır. Telefondaki plan, sunucu silinse de yerel sıfırlamaya kadar durur. Oturum jetonları yalnızca anahtar zincirinde tutulur.")
                        .foregroundStyle(.secondary)
                    Text("Profildeki ürün istatistikleri açıkken kurulum, plan, pişirme, hızlı kayıt, ev ve aktarım sayıları kendi sunucumuza gider. Tarif adı gitmez. Çökme raporları kapalı başlar. Açılırsa yalnızca sayı ve hata türü gider.")
                        .foregroundStyle(.secondary)
                    Text("Yerel veriyi sıfırla; tercihleri, haftalık planı, market listesini, pişirme geçmişini, puanları ve içe aktardığın tarifleri siler. Hazır katalog kalır.")
                        .foregroundStyle(.secondary)
                }

                Text("Sürüm \(appVersion)")
                    .font(MealFont.text(.footnote))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .background(Theme.canvas)
        .mrLeadingTitle("Hakkında ve Gizlilik")
    }

    @ViewBuilder
    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(MealFont.text(.title3, weight: .semibold))
            content()
                .font(MealFont.text(.body))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var appVersion: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "2"
        return "\(short) (\(build))"
    }
}
