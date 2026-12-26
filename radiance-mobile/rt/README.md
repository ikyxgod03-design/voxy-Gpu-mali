# Radiance Mobile RT · Minecraft Java 1.21.11

Mod Fabric tidak resmi untuk menelusuri sinar pada grid blok lokal. Tidak memerlukan unit ray tracing atau pustaka Vulkan Radiance. Shader OpenGL 3.3 menjalankan algoritme DDA pada GPU. Ini versi eksperimental untuk diuji di Zalith.

## Memasang

Gunakan profil Fabric Loader 0.18.0 atau lebih baru dan Java 21. Pastikan Minecraft 1.21.11 dapat membuka dunia dengan renderer Zalith yang mendukung OpenGL 3.3 dan GLSL 330. Keluarkan Radiance Windows, Android 1.21.4 dan Mobile Lite dari folder `mods`. Pasang hanya JAR RT. Lite dan RT memakai ID mod yang sama. Coba dahulu tanpa Iris atau shader lain.

Untuk Samsung A14 mulai dengan grafik Fast, resolusi 50%, dan 4 chunk. Ini saran awal. FPS, kompatibilitas driver dan suhu perangkat belum diuji. Masuk ke dunia dan cari `[RadianceRT] Voxel rays active` di log. Jika gambar bermasalah, keluarkan JAR dan mulai ulang.

## Melihat efek

- Siang hari di Overworld, berdiri dekat lantai batu dengan balok menggantung. Pindahkan balok saat ada sinar matahari dan perhatikan bayangannya.
- Malam hari, taruh obor atau lentera jiwa dekat dinding. Sisipkan blok penuh di antara sumber dan dinding.
- Buat dinding blok besi. Letakkan blok wol merah di belakang pemain dan lihat pantulannya di dinding. Pantulan memakai warna peta blok, tanpa detail tekstur.

Di `config/radiance-rt.properties`, mode bawaan `profile=low` menggunakan lebar hingga 192 piksel dan satu sumber cahaya blok per titik. `profile=balanced` memakai hingga 320 piksel dan dua sumber. Keduanya menelusuri sinar bayangan dan pantulan. Gunakan `profile=off` untuk mematikan efek. Mulai ulang setelah mengubah profil.

## Batas dan implementasi

Volume 20 × 16 × 20 blok diperbarui tiap 100–180 ms dan saat berpindah cukup jauh. Efek memudar setelah 6,5 blok dan berhenti pada 9 blok. Kamera menembakkan sinar ke voxel dan mencocokkan jarak benturan dengan depth buffer game. Titik benturan menghasilkan sinar tambahan menuju matahari dan sumber lokal dari empat kandidat. Blok logam tertentu, obsidian, es padat dan es biru dapat memantulkan satu sinar. Objek di luar layar dalam volume bisa menghalangi cahaya atau muncul dalam pantulan.

Model geometri menggunakan blok kubus padat. Entitas, daun transparan, air dan tangga tidak dimodelkan penuh. Cahaya tambahan dikomposisikan di atas pencahayaan Minecraft. Ini tidak mencakup path tracing global, renderer MCVR atau fitur RTX Radiance. Dapat terjadi tepi bergerigi, perubahan cahaya mendadak dan penurunan FPS.

## Build dan pengujian

Jalankan `python3 build.py` dengan JDK 21, Python 3.10+ dan curl. Hasil di `build/`. Secara bawaan kompilasi memakai deklarasi sementara yang diperiksa terhadap pemetaan intermediary, tanpa membundel kelas game. Untuk memakai klien game yang telah dipetakan, setel `MC_INTERMEDIARY_JAR` ke lokasi JAR intermediary 1.21.11. Pemetaan tidak membuktikan visibilitas anggota atau injeksi Mixin.

Di Linux x86-64 dengan EGL dan Mesa jalankan `python3 tests/check.py` setelah build. Uji memakai renderer Java dan shader JAR pada adegan sintetis. Belum diuji di Minecraft atau HP. Sumber dan tes juga ada di `META-INF/source` dalam JAR. Lisensi GPL-3.0-only.
