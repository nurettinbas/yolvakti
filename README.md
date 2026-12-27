<p align="center">
  <img src="Yolvakti/Assets.xcassets/AppIcon.appiconset/256.png" width="128" alt="Yolvakti simgesi">
</p>

<h1 align="center">Yolvakti</h1>

<p align="center">Yol kısalınca haber veren Mac menü çubuğu uygulaması.</p>

<p align="center">
  <img src="docs/panel.png" width="324" alt="Yolvakti paneli: süre, izleme düğmesi ve uyarı eşiği">
  <img src="docs/ayarlar.png" width="324" alt="Yolvakti ayarları: güzergâh, günler ve saatler">
</p>

Nereye gideceğinizi ve kaç dakikanın altında yola çıkmak istediğinizi seçin. Yolvakti trafiği sizin yerinize izler, süre eşiğin altına inince bildirim gönderir.

> **English:** Yolvakti is a macOS menu bar app and widget that watches the driving time to a destination and notifies you when it drops below your threshold. It uses Apple MapKit, so no API key or server is needed. The interface follows your Mac’s language: English, Turkish, German or Spanish. MIT licensed.

## Özellikler

- Menü çubuğunda güncel yol süresi
- Bulunduğunuz konumdan ya da seçtiğiniz başka bir yerden ölçüm
- İzleme günleri, saatleri ve ölçüm sıklığı (3-15 dakika)
- Küçük ve orta boy masaüstü widget'ı
- Liquid Glass arayüz
- Türkçe, İngilizce, Almanca ve İspanyolca; Mac'inizin diline göre seçilir, diğer dillerde İngilizce açılır

Bildirim, süre **art arda iki ölçümde** eşiğin altında kalınca ve izleme aralığı başına **bir kez** gelir. Mac uykudayken ölçüm yapılmaz.

## Gereksinimler

- macOS 26 veya üzeri
- Derlemek için Xcode 26 veya üzeri

## Kurulum

Hazır paket yoktur; uygulamayı kaynaktan derlersiniz. Proje klasöründe:

```bash
xcodebuild -project Yolvakti.xcodeproj -scheme Yolvakti -configuration Release -derivedDataPath build build
```

Ardından `build/Build/Products/Release/Yolvakti.app` dosyasını Uygulamalar klasörüne taşıyıp açın.

### Kendi imzanızla derlemek

Varsayılan ayar, geliştirici hesabı gerektirmeyen yerel imzadır. Bu imzayla uygulama çalışır, **widget ise veri göstermez**; macOS ikisinin veri paylaşması için ekip imzası ister. Widget'ı kullanmak için proje klasöründe `Signing.local.xcconfig` adında bir dosya oluşturun:

```
CODE_SIGN_IDENTITY = Apple Development
DEVELOPMENT_TEAM = EKIP_KIMLIGINIZ
YOLVAKTI_BUNDLE_ID = com.ornek.yolvakti
YOLVAKTI_GROUP_ID = $(DEVELOPMENT_TEAM).$(YOLVAKTI_BUNDLE_ID)
YOLVAKTI_ENTITLEMENTS = -Group
```

Bu dosya `.gitignore` kapsamındadır, depoya girmez.

## Gizlilik

- Konumunuz sürekli izlenmez; yalnız ölçüm anında alınır ve kaydedilmez.
- Süre hesabı için başlangıç ve hedef Apple Haritalar servisine gönderilir. Başka bir sunucu, analiz ya da reklam aracı yoktur.
- Seçtiğiniz yerler, ayarlar ve son ölçüm yalnız Mac'inizde saklanır.
- Uygulama App Sandbox içinde çalışır; istediği izinler ağ, konum ve bildirimdir.

## Proje yapısı

| Klasör | İçerik |
|---|---|
| `Yolvakti/` | Menü çubuğu uygulaması |
| `YolvaktiWidget/` | Widget; ağa çıkmaz, son ölçümü gösterir |
| `YolvaktiCore/` | Ölçüm, zamanlama ve uyarı kuralı |
| `Config/` | Info.plist ve izin dosyaları |
| `Tools/` | Logo ve simge üretici: `swift Tools/MakeIcons.swift` |
| `docs/logo/` | iOS simgesi (1024 px) ve GitHub önizleme görseli |

`YolvaktiCore` içinde Google Routes desteği de bulunur, ama uygulamada kapalıdır. Açacaksanız API anahtarını koda ya da uygulama paketine koymayın.

## Dil eklemek

Metinler `Yolvakti/` ve `YolvaktiWidget/` içindeki `.lproj` klasörlerindedir. Yeni bir dil için `en.lproj` klasörünü iki yerde de kopyalayıp çevirin, dil kodunu projenin `knownRegions` listesine ekleyin.

## Testler

```bash
cd YolvaktiCore && swift test
```

`YOLVAKTI_LIVE=1` ortam değişkeniyle Apple'dan gerçek bir süre de alınır.

## Katkı

Hata bildirimi ve önerileriniz için issue, değişiklikleriniz için pull request açabilirsiniz. Ekran görüntüsü paylaşırken ev ya da iş adresinizin görünmediğinden emin olun. Güvenlik açıklarını herkese açık issue yerine deponun **Security** sekmesinden özel olarak bildirin.

## Lisans

[MIT](LICENSE)
