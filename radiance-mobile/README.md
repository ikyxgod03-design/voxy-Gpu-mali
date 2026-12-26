# Radiance Mobile Lite · Fabric 1.21.11

Adaptasi eksperimental sebagian efek Radiance untuk perangkat seperti Samsung Galaxy A14.
JAR ini menggunakan shader layar Minecraft. Tidak ada hardware ray tracing, mesin Vulkan MCVR, NRD, FSR, atau pelacakan objek di luar layar. Tidak resmi dan belum teruji di HP.

## Memasang di Zalith

1. Buat profil terpisah untuk Minecraft Java 1.21.11, Fabric Loader 0.18.0 atau lebih baru, Java 21. Pastikan profil ini bisa membuka dunia tanpa mod lebih dahulu.
2. Gunakan renderer Zalith yang sudah bisa menjalankan versi ini dengan OpenGL 3.3 dan GLSL 330. Mulai dengan skala resolusi 50–60%, grafis Fast, jarak render 4 chunk. Ini saran awal, bukan hasil pengukuran perangkat.
3. Salin hanya JAR Mobile Lite ke folder mods milik profil itu. Tidak perlu Fabric API. Jangan campur dengan Radiance Windows, Radiance Android 1.21.4, atau shader lain saat pengujian.
4. Buka dunia dan lihat perubahan warna di dekat obor saat malam. Periksa log untuk teks "[RadianceMobile] Rendered radiance_mobile:lite". Menu dan HUD tidak diproses.

Setelah membuka dunia, keluar dari game dan edit config/radiance-mobile.properties di folder profil jika ingin mengubah efek. Jalankan ulang Minecraft setelah menyimpan.

- profile=lite (bawaan) memberi warna lebih hangat pada sorotan, bayangan agak dingin, dan pendar cahaya.
- profile=balanced menambah estimasi bayangan dan pantulan warna dari data kedalaman di layar. Beban GPU lebih tinggi. Efek dapat berubah di tepi layar dan objek transparan.
- profile=off menonaktifkan pemrosesan.

Jika layar hitam, game tertutup, atau FPS terlalu rendah, hapus JAR dari mods lalu buka kembali. Simpan logs/latest.log profil tersebut serta versi Zalith dan renderer untuk pemeriksaan.

## Build dan batas validasi

Kode sumber lengkap tersedia di META-INF/source dalam JAR. Ekstrak folder itu, lalu jalankan `python3 build.py` dari dalamnya dengan JDK 21, Python 3.10+ dan curl. Keluaran ada di build/. Skrip memeriksa checksum dependensi dan 8 tanda tangan API terhadap pemetaan Fabric intermediary 1.21.11. Secara bawaan kompilasi memakai deklarasi API sementara yang tidak ikut dikemas. Untuk kompilasi terhadap klien game setel MC_INTERMEDIARY_JAR ke JAR klien 1.21.11 yang sudah dipetakan ke intermediary oleh Fabric. Pemetaan saja tidak memeriksa akses anggota atau membuktikan Mixin dapat berjalan.

Pengujian lokal memerlukan NumPy, ModernGL 5.12 dan EGL. Jalankan `python3 tests/check.py`. Pengujian ini menjalankan shader pada data sintetis, bukan Minecraft atau Zalith. Lihat resources/NOTICE.txt dan resources/LICENSE untuk atribusi dan GPL-3.0.
