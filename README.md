# EclipseReforged Lite (Chocapic13' Shaders edit)

Paket shader Minecraft Java untuk Iris, berdasarkan EclipseReforged v1 dan Eclipse MobileGL V5.1 Voxy karya ikyXGod. Target versi mengikuti paket asal, yaitu Minecraft Java 1.21.11 di Zalith / MobileGL. Voxy dan Distant Horizons bersifat opsional.

**[Unduh EclipseReforged-Lite.zip](https://raw.githubusercontent.com/ikyxgod03-design/voxy-Gpu-mali/eclipsereforged-lite/EclipseReforged-Lite.zip)** · 3,91 MiB

Gunakan tautan ZIP di atas untuk memasang shader. Folder [shaders](shaders/) memuat kode sumber dan tekstur yang sama dengan isi paket.

## Pemasangan

1. Salin **EclipseReforged-Lite.zip** utuh ke folder `shaderpacks` di profil Minecraft yang aktif.
2. Buka **Video Settings → Shader Packs**, pilih **EclipseReforged-Lite** lalu tekan **Apply**.
3. Buka pengaturan shader untuk memilih profil. Gunakan **Mobile Ringan** untuk beban terendah atau biarkan **Reforged Seimbang** untuk mempertahankan detail awan dan bayangan.

## Profil kualitas

| Profil | Resolusi dunia per sisi | Lapisan awan | Sampel awan | Resolusi dan jarak bayangan |
| --- | --- | --- | --- | --- |
| Mobile Ringan | 65% + FSR cepat | 1 | 6 | 768, 48 blok |
| Reforged Seimbang (bawaan) | 75% + FSR cepat | 2 | 8 | 1024, 64 blok |
| Mobile Tajam | 100% | 2 | 8 | 1024, 64 blok |
| Native Plus | 100% | 3 | 10 | 1536, 96 blok |

Profil **Mobile Ringan** juga memakai pencahayaan sudut bawaan Minecraft. Jika garis tipis atau dedaunan terasa kurang tajam, coba **Reforged Seimbang** atau naikkan **Skala render** satu tingkat.

## Awan dan cahaya

- Shader menggabungkan sampel awan dari beberapa frame, menyaring detail yang terlalu kecil di kejauhan, dan menghaluskan peralihan ke cakrawala. Pertahankan TAA agar gambar lebih stabil.
- Pada profil bawaan, coba naikkan **Kabut & Godrays → Skala volumetrik** dari **0.5** ke **0.625** jika awan masih terasa terlalu lembut. Ini menambah beban GPU.
- Untuk melihat berkas cahaya, amati celah di antara pohon saat matahari rendah. Di **Kabut & Godrays**, **Kekuatan godrays** dimulai dari **2.0** dan **Kecerahan cahaya volumetrik** dari **1.25**. Turunkan kecerahan ke **1.0** jika terlalu terang. Pengaturan ini tidak mengubah ketebalan kabut.
- Parallax, POM, Natural PBR dan LabPBR sudah dihapus dari semua profil. Efek riak air, pantulan kaca dan genangan, cahaya blok serta aurora tetap tersedia.

## FSR & Ketajaman

Aktifkan **Penskalaan render** dan **FSR 1**. TAA menstabilkan gambar pada resolusi internal sebelum pembesaran.

- **FSR cepat** menggabungkan pembesaran EASU dan penajaman adaptif berbasis RCAS. Keduanya berbagi hingga delapan sampel. Area hampir polos cukup memakai empat sampel. Saat kamera bergerak cepat, TAA cukup membaca satu sampel riwayat per piksel. Matikan **FSR cepat** untuk memakai EASU 12 sampel dan RCAS terpisah jika garis tipis terlihat bergetar.
- **Skala render** 0.75 memakai resolusi internal 960 × 540 untuk layar 1280 × 720. Coba 0.80 atau 0.85 jika dedaunan tampak terlalu lembut.
- **Ketajaman FSR** dimulai dari **0.75**. Coba **0.55** untuk memperhalus tepi. Nilai **0.0** mematikan penajaman FSR.
- Jika FSR dimatikan saat penskalaan masih aktif, TAA menangani pembesaran. Matikan **Penskalaan render** untuk resolusi asli.

## Malam & Aurora

Tambahan cahaya langit memudar saat matahari terbit. Medan terbuka mendapat lebih banyak cahaya daripada tempat tertutup. **Cahaya malam** dimulai dari **1.0**. Coba **1.25** bila malam masih gelap atau **0.5** untuk suasana lebih redup.

Aurora muncul pada malam hari di semua bioma Overworld. Warna berubah dari hijau zamrud ke cyan, ungu, dan merah muda. **Kecepatan warna 1.0** memberi satu siklus per menit. Pilih satu warna tetap pada **Warna aurora** atau batasi ke bioma bersalju melalui **Lokasi aurora**. Hujan meredupkan aurora dan awan tebal dapat menutupinya.

Untuk mencoba di dunia yang mengizinkan perintah, gunakan `/weather clear` dan `/time set midnight`. Lihat ke atas cakrawala dari tempat terbuka.

## Pengujian

Keempat profil lolos uji kompilasi dan penautan GLSL di Mesa llvmpipe dengan simulasi variabel Iris. Pengujian juga mencakup konfigurasi Voxy dan Distant Horizons secara terpisah. Render uji memakai kamera, geometri dan bayangan sintetis untuk memeriksa kestabilan awan dan sebaran cahaya.

Paket ini belum diuji langsung di Minecraft pada Zalith, MobileGL atau GPU ponsel. FPS perangkat belum diukur.

## Kredit

Kredit untuk Chocapic13, Xonk / Bliss, tim Eclipse, ikyXGod, dan para kontributor tercantum di CREDITS.txt. Pemberitahuan asli disertakan di LICENSE.md, BLISS-LICENSE.md dan README-ORIGINAL.md. README-Eclipse-V5.1.md memuat catatan versi dasar, termasuk pengaturan Voxy.

Implementasi EASU dan RCAS mengadaptasi [AMD FidelityFX Super Resolution 1](https://github.com/GPUOpen-Effects/FidelityFX-FSR/blob/master/ffx-fsr/ffx_fsr1.h) untuk GLSL 3.30. Lisensinya disertakan di FSR-LICENSE.txt.

## Lisensi Chocapic13

[Chocapic13’ Shaders](https://www.curseforge.com/minecraft/customization/chocapic13-shaders) · [Daftar kontributor](CREDITS.txt)

```text
License, as stated by Chocapic13:
Sharing a modified version of my shaders:

    You are not allowed to claim any of the code included in "Chocapic13' shaders" as your own

    You can share a modified version of my shaders if you respect the following title scheme : " -Name of the shaderpack- (Chocapic13' Shaders edit) "

    You cannot use any monetizing links (for example adfoc.us ; adf.ly)

    The rules of modification and sharing have to be same as the one here (copy paste all these rules in your post and change depending if you allow modification or not), you cannot make your own rules, you can only choose if you allow redistribution.

    I have to be clearly credited

    You cannot use any version older than "Chocapic13' Shaders V4" as a base, however you can modify older versions for personal use

Common sense : if you want a feature from another shaderpack or want to use a piece of code found on the web, make sure the code is open source. In doubt ask the creator.

Common sense #2 : share your modification only if you think it adds something really useful to the shaderpack(not only 2-3 constants changed)
Special level of permission; with written permission from Chocapic13, on request if you think your shaderpack is an huge modification from the original:

    Allows to use monetizing links

    Allows to create your own sharing rules

    Shaderpack name can be chosen

    Listed on Chocapic13' shaders official thread

    Chocapic13 still have to be clearly credited

Using this shaderpack in a video or a picture:

    You are allowed to use this shaderpack for screenshots and videos if you give the shaderpack name in the description/message

    You are allowed to use this shaderpack in monetized videos if you respect the rule above.

Minecraft websites:

    The download link must redirect to the download link given in the shaderpack's official thread

    There has to be a link to the shaderpack's official thread

    You are not allowed to add any monetizing link to the shaderpack download

If you are not sure about what you are allowed to do or not, PM Chocapic13 on http://www.minecraftforum.net/.

Not respecting these rules can and will result in a request of thread/download shutdown to the host/administrator, with or without warning. Intellectual property stealing is punished by law.
```
