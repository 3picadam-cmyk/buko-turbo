# BUKO Turbo

[English](README.md) · Türkçe

Tek tuşla bilgisayarı oyuna hazırlar, tek tuşla her şeyi eski haline getirir.

![BUKO Turbo](assets/banner.png)

![Ana pencere](assets/screenshot.png)

## Kullanım

1. [Son sürümden](../../releases/latest) `BUKO-Turbo-Setup.exe` indir ve kur. Kurulum Windows diline göre
   açılır, masaüstüne kısayol koyar, uygulama kurulduğu dilde başlar. Yönetici izni yalnız kurulumda
   istenir; sonrasında FPS göstergesi onaysız açılır.
2. Kurmadan kullanmak istersen `BUKO-Turbo.zip` indir, klasöre çıkar, `BUKO Turbo.exe` çalıştır.
3. Ortadaki **HIZLANDIR** butonu ya da **F10** (iki kez). Geri almak için **ESKİ HALİNE DÖN** ya da **F11**.
4. **F12**: sağ üstte FPS göstergesi. Turbo kapalı ve açık ortalamaları yan yana çıkar.

Pencereyi kapatınca sağ alttaki simgede kalır; tam çıkış **Tamamen kapat**.

## Güncelleme

Yeni sürüm çıkınca sağ altta bildirim ve **GÜNCELLE** butonu gelir; tek tıkla indirir, doğrular,
sihirbazsız kurar (kurulu sürümde bir kez Windows onayı ister). Tepsi menüsünde "Güncellemeleri
denetle", "Windows ile başlat" ve "Tanı raporunu kopyala" var.

## Sekmeler

- **AYARLAR:** neyin kapanacağı; işlemci turbo planı, verimlilik modu, en yüksek Hz. "Oyun içinde izin penceresi çıkmasın" açıksa yönetici yardımcısı
  bir kez izin alır; oyun sırasında servis adımı izin penceresi açmadan çalışır.
- **EKRANLAR:** hangi monitörlerin kapanacağı; hızlandırmadan da kapatıp açabilirsin.
- **GÖSTERGE:** aç/kapat, köşe, ekran, boyut, saydamlık, satırlar, sadece FPS; istersen ping
  (varsayılan kapalı, açıkken 1.1.1.1 adresine ping atar).
- **KISAYOLLAR:** tuşları değiştirme.
- **Dişli:** dil, Windows ile başlat, güncelleme denetimi, oyun sonu özeti, tepsi, masaüstü kısayolu,
  geçici dosya temizliği (önce sorar), tanı raporu.

![Program ayarları](assets/screenshot-settings.png)

## İnternet hız testi

İndirme, yükleme, ping, titreme, paket kaybı ve **hat doluyken ping**; animasyonlu kadran, canlı grafik,
online oyun notu ve geçmiş (IP adresi kaydedilmez). Test Cloudflare ile yapılır; o sınır koyarsa OVH, Hetzner ve LibreSpeed sunucuları kullanılır (IP adresin
onlara görünür), hattı yaklaşık 25 saniye tam kullanır; hızlı hatta 1-2 GB veri harcayabilir. Sonuç
sunucuya bağlıdır, başka hız testlerinden farklı çıkabilir. Görüntüdeki değerler örnektir.

![Hız testi](assets/screenshot-speed.png)

## Sistemim

Windows, işlemci, ekran kartı, RAM, anakart, BIOS, monitörler, diskler, ağ ve ses aygıtları tek ekranda;
kopyala butonu var. Seri numarası, kullanıcı ve bilgisayar adı, ağ adresi yazılmaz.

![Sistemim](assets/screenshot-specs.png)

## PC analizi

İlk açılışta kendiliğinden, sonra alttaki **PC analizi** butonuyla çalışır; yalnız okur, bir şey
değiştirmez. Donanım, sürücü, ekran, disk, arka plan ve açılış programlarına bakar, puan ve öneri verir.
**HIZLANDIR** öncesinde de kısa bir bakış yapar. Görüntüdeki değerler örnektir.

![PC analizi](assets/screenshot-analysis.png)

## Anti-cheat

Oyuna kod sokmaz, oyun belleğini okumaz ve yazmaz, kendi sürücüsünü kurmaz. FPS, Intel'in imzalı
PresentMon aracıyla Windows olaylarından okunur. Bilinen anti-cheat'li oyunların süreç önceliği bile
değiştirilmez. Yine de hiçbir üçüncü parti araç bir anti-cheat firmasının davranışını garanti edemez.

## "Windows bilgisayarınızı korudu" uyarısı

EXE imzalı değil (sertifika paralı). Sürümler bu kaynaktan GitHub Actions ile herkese açık
derlenir; `SHA256.txt` ile karşılaştırabilir ya da `build.ps1` ile kendin derleyebilirsin.

## Sınırlar

- Sürücü kare üretimi (AFMF, Smooth Motion) ayrı "ekrandaki FPS" satırıyla görünür. Oyun içi DLSS/FSR
  kare üretimi gerçek/üretilmiş diye ayrılamaz (bunun için oyuna erişmek gerekir).
- AMD kartta saat/güç okuma ve GPU hız aşırtma yok; AMD donanımında test edilmedi.

- "Özel tam ekran" oyunda gösterge görünmez: çerçevesiz pencere kullan ya da göstergeyi ikinci ekrana al.
- Kapanan uygulamadaki kaydedilmemiş işler geri gelmez.
- Zaten temiz bir sistemde FPS farkı sıfıra yakın olur; program bunu olduğu gibi gösterir.
