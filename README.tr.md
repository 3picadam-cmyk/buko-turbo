# BUKO Turbo

[English](README.md) · Türkçe

Tek tuşla bilgisayarı oyuna hazırlar, tek tuşla her şeyi eski haline getirir.

![BUKO Turbo](assets/screenshot.png)

## Kullanım

1. [Son sürümden](../../releases/latest) `BUKO-Turbo.zip` indir, bir klasöre çıkar.
2. `BUKO Turbo.exe` çalıştır. Dil sağ üstten seçilir (6 dil).
3. Ortadaki **HIZLANDIR** butonu ya da **F10** (iki kez). Geri almak için **ESKİ HALİNE DÖN** ya da **F11**.
4. **F12**: sağ üstte FPS göstergesi. Turbo kapalı ve açık ortalamaları yan yana çıkar.

Pencereyi kapatınca sağ alttaki simgede kalır; tam çıkış **Tamamen kapat**.

## Sekmeler

- **AYARLAR:** neyin kapanacağı. "Oyun içinde izin penceresi çıkmasın" açıksa yönetici yardımcısı
  bir kez izin alır; oyun sırasında servis adımı izin penceresi açmadan çalışır.
- **EKRANLAR:** hangi monitörlerin kapanacağı ve göstergenin hangi ekranda duracağı.
- **KISAYOLLAR:** tuşları değiştirme.

## Anti-cheat

Oyuna kod sokmaz, oyun belleğini okumaz ve yazmaz, kendi sürücüsünü kurmaz. FPS, Intel'in imzalı
PresentMon aracıyla Windows olaylarından okunur. Bilinen anti-cheat'li oyunların süreç önceliği bile
değiştirilmez. Yine de hiçbir üçüncü parti araç bir anti-cheat firmasının davranışını garanti edemez.

## "Windows bilgisayarınızı korudu" uyarısı

EXE imzalı değil (sertifika paralı). Sürümler bu kaynaktan GitHub Actions ile herkese açık
derlenir; `SHA256.txt` ile karşılaştırabilir ya da `build.ps1` ile kendin derleyebilirsin.

## Sınırlar

- "Özel tam ekran" oyunda gösterge görünmez: çerçevesiz pencere kullan ya da göstergeyi ikinci ekrana al.
- Kapanan uygulamadaki kaydedilmemiş işler geri gelmez.
- Zaten temiz bir sistemde FPS farkı sıfıra yakın olur; program bunu olduğu gibi gösterir.
