# Eclipse MobileGL V5.1 Voxy by ikyXGod (Chocapic13' Shaders edit)

Paket ini melanjutkan Eclipse MobileGL V5 untuk Minecraft Java 1.21.11 dan Iris. Dukungan medan jauh mengacu pada Voxy standar 0.2.16-beta untuk 1.21.11. ZIP hanya berisi shader dan dokumentasi. Mod Voxy tetap dipasang terpisah.

## Pasang dan coba

1. Salin ZIP utuh ke folder `shaderpacks` di profil Minecraft yang aktif. Biarkan nama V5.1 agar pengaturan V5 tetap terpisah.
2. Aktifkan rendering di Voxy. Pilih Eclipse V5.1 di **Video Settings → Shader Packs** dan mulai dengan **Mobile Tajam** atau **Mobile Sharp**.
3. Lihat ke tepi pantai dari tempat tinggi di area yang pernah dijelajahi. Bandingkan medan dekat, air, dan bukit jauh sambil bergerak perlahan. Voxy perlu memiliki data medan di area tersebut.
4. Jika tepi masih terlalu biru, atur **Kabut & Godrays → Kabut batas render** ke **0.00**. Dalam bahasa Inggris, pilih **Fog & Godrays → Horizon fade**. Kabut volumetrik dan godrays tetap aktif.
5. Jika medan hilang juga saat shader dimatikan, periksa apakah Voxy dapat menampilkan medan di area yang sama. Shader hanya dapat menggambar data medan yang dikirim oleh mod. Saat Voxy dinonaktifkan, jangkauan medan mengikuti Minecraft.

Untuk melihat sinar matahari, berdirilah di bawah pohon dan lihat menyeberangi sungai dengan matahari agak menyamping di depan. Jika perintah aktif, coba `/weather clear` dan `/time set 2000`.

## Perbaikan air V5.1

Pada V5, pantulan langit di permukaan air Voxy memakai pengali 150 kali lebih besar daripada air dekat. Akibatnya, air yang jauh bisa terlihat putih terang dengan batas lurus. V5.1 menyamakan skala warna langit, pengaruh sudut pandang pada pantulan, dan respons cahaya saat menyelam. Riak, ombak, bayangan, dan kabut tetap aktif sesuai profil.

Shader juga meneruskan cahaya permukaan ke lapisan air di bawahnya. Jika Voxy mengirim permukaan air tanpa data dasar dan kamera melihat ke bawah, shader memperlakukannya sebagai air dalam. Dengan begitu warna langit tidak bocor dari bawah permukaan di batas jarak render. Air jauh tetap memakai pantulan langit sederhana untuk menghemat beban grafis. Detail pantulan objek dan riak bisa berbeda dengan air dekat.

Untuk mengecek perbaikan, lihat ke sungai dari tempat tinggi saat siang, lalu berjalan melintasi batas medan jauh. Biarkan pengaturan kecerahan dan kabut tetap sama saat membandingkan kedua versi. Perbaikan ini berlaku otomatis saat V5.1 dipilih.

## Fitur dari V5

- Iris bisa memakai data Voxy untuk tanah, air, dan permukaan transparan di Overworld, Nether, dan End. Medan Minecraft yang lebih dekat tetap diprioritaskan.
- Campuran warna langit di batas jarak render dibatasi hingga 10% secara bawaan. Untuk jarak render pendek, lapisan ini baru mulai muncul sekitar 79 blok. Kabut volumetrik dihitung terpisah dan bertambah lebih perlahan di kejauhan.
- TAA mengikuti skala masing-masing profil. Pencarian pantulan layar yang mahal dilewati pada tanah jauh. Bayangan dan air dekat tetap memakai jalur detail V4.
- Mobile Tajam memakai resolusi asli. Jika perangkat terasa berat, coba Mobile Seimbang yang merender dunia pada skala 85% per sisi.

Kabut siang bertambah seiring jarak. Saat kamera menghadap tanah yang dekat, udara sengaja terlihat jernih. Batang, dedaunan, dan bangunan menghalangi sinar. Berkas paling jelas saat cahaya menyusup lewat celah. Bentuk rumput tetap mengikuti Minecraft atau resource pack yang dipakai.

## Pengaturan awal

| Menu | Pengaturan | Nilai bawaan |
| --- | --- | --- |
| Kualitas | Kelembutan bayangan | 1.0 |
| Kualitas | Sampel bayangan | 4 |
| Kabut & Godrays | Kabut volumetrik dan Godrays | Aktif |
| Kabut & Godrays | Kabut siang | 1.0 |
| Kabut & Godrays | Kabut batas render | 0.10 |
| Kabut & Godrays | Kekuatan godrays | 1.25 |
| Kabut & Godrays | Skala volumetrik | 0.5 |

Jika tepi rumput terlalu lembut, coba **Kelembutan bayangan 0.8**. Untuk kabut lebih pekat di kejauhan, coba **Kabut siang 1.25**. Jika hanya sinar yang perlu diperjelas, coba **Kekuatan godrays 1.5**.

## Profil

| Profil | Lebar dan tinggi dunia | Skala awan dan kabut terhadap dunia | Peta bayangan | Jarak | Sampel bayangan |
| --- | --- | --- | --- | --- | --- |
| Mobile Tajam | 100% | 50% | 1024 | 64 blok | 4 |
| Mobile Seimbang | 85% | 50% | 1024 | 64 blok | 4 |
| Mobile Ringan | 80% | 50% | 768 | 48 blok | 3 |
| Native Plus | 100% | 75% | 1536 | 96 blok | 7 |

Mobile Tajam mempertahankan resolusi asli dari launcher, dua lapisan awan, SSAO, TAA, riak air, dan genangan. Mobile Seimbang memakai peningkatan resolusi TAA. Mobile Ringan juga mengurangi detail awan dan bayangan, menggunakan oklusi bawaan, dan mematikan salju shader.

## Fitur dari V4

- Filter bayangan memakai titik pusat tetap. Empat pembacaan dengan interpolasi perangkat keras menghasilkan tepi berbobot. Transisi di batas peta bayangan mengikuti cahaya langit. Piksel transparan pada tekstur tanaman tidak lagi menulis kedalaman bayangan.
- Daun dan tanaman yang bergerak memakai skala angin dan batas jarak yang konsisten dengan bayangannya. Rumput pendek dan tinggi tetap statis seperti pada V3.
- Kabut siang tetap terlihat di atas permukaan laut. Jika sinar melintasi ruang panjang di antara objek, shader memeriksa penghalang tambahan dengan memakai kembali hasil perhitungan kepadatan udara. Pada kaca, bagian kabut di depan permukaan dihitung satu kali.
- Profil bawaan melewati satu penulisan buffer layar penuh untuk bayangan. Perhitungan arah sampel SSAO, hamburan udara, dan panjang langkah cahaya di air juga disederhanakan. Jumlah sampel awan tetap sama.
- Riak gerakan dan hujan dari V3 ada di **Air & ombak** dan **Cuaca → Genangan**. Riak mengikuti paparan hujan dan jenis presipitasi bioma.

## Pengujian dan batas

Keempat profil lolos kompilasi dan penautan di Mesa dengan simulasi variabel Iris, dengan dan tanpa Voxy. Pengujian tambahan menggabungkan kode fragmen dari JAR Voxy 0.2.16-beta dengan kode V5.1 untuk medan padat dan transparan pada tiga dimensi dan empat profil.

Uji render terkontrol mencakup pemisahan langit, medan dekat, medan jauh sampai 1.024 blok dan air, serta tepi bayangan, cahaya terhalang, hujan, malam, gua, dan kaca. Dalam simulasi batas render 32 blok, pengaruh lapisan tepi pada jarak 32 blok turun dari 100% di V4 menjadi 0% di V5. Angka ini hanya mengukur campuran warna langit pada lapisan tepi.

Uji V5.1 membandingkan pantulan langit di air datar dengan sudut pandang dan pencahayaan yang sama saat cerah, berawan, malam, di tempat teduh, di gua, dan dari bawah air. Uji terpisah memeriksa gabungan pantulan, cahaya dasar, dan kabut pada 64 blok, lalu mencoba air dengan dan tanpa data dasar pada jarak 32, 80, 160, dan 512 blok.

Paket belum diuji langsung dalam Minecraft di Zalith, MobileGL, atau GPU Mali. FPS belum diukur. Kompatibilitas renderer dan mod pada perangkat tetap menentukan apakah Voxy dapat berjalan.

## Kredit

Kredit untuk Chocapic13, Xonk / Bliss, tim Eclipse, ikyXGod, dan para kontributor dalam CREDITS.txt. Riak berasal dari adaptasi BlissReforged V2 pada V3, termasuk algoritme tetesan Zavie / Ctrl-Alt-Test. Pemberitahuan dan aturan asli tersedia di LICENSE.md, BLISS-LICENSE.md, CREDITS.txt, dan README-ORIGINAL.md.
