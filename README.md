# IterationT SuperLite Bright

Shader untuk Minecraft Java berdasarkan IterationT SuperLite, dengan shader asli **iterationT 3.2.0** karya **Tahnass**. Edisi ini memperjelas area teduh, gua, dan malam hari sambil menjaga detail awan yang terang.

**[Unduh IterationT-SuperLite-Bright.zip](https://raw.githubusercontent.com/ikyxgod03-design/voxy-Gpu-mali/iterationt-superlite-bright/IterationT-SuperLite-Bright.zip)** · 21,7 MiB

## Cara pasang

1. Unduh ZIP shader dari tautan di atas.
2. Masukkan ZIP tanpa mengekstraknya ke folder `shaderpacks` pada instalasi Minecraft Java yang aktif. Di Zalith, gunakan folder instance yang kamu mainkan.
3. Pilih **IterationT-SuperLite-Bright** di menu shader.

## Profil

| Profil | Tampilan |
| --- | --- |
| **SuperLite Terang** (bawaan) | Awan 3D, bayangan berwarna, cahaya pantul, pantulan air, PBR, kabut volumetrik, TAA, dan bloom. |
| **Hemat** | Awan tipis dan pantulan air tetap aktif. Beban GPU lebih rendah. |
| **Detail** | Bayangan, kabut, dan pantulan lebih halus. Memerlukan lebih banyak daya GPU. |

Di **Pengaturan cepat**, gunakan **Koreksi pencahayaan** untuk mengubah kecerahan keseluruhan. Nilai bawaannya +0,33 EV. Untuk gua, sesuaikan **Cahaya minimum**. Untuk malam di luar ruangan, gunakan **Kecerahan malam**.

## Source dan pengujian

Folder [shaders](shaders) berisi source dan tekstur. Lihat [BACA.txt](BACA.txt) untuk rincian optimasi. Pengujian memakai OpenGL Mesa dan adegan sintetis. Performa di perangkat Android bergantung pada GPU, renderer, dan resolusi.

Untuk membuat ZIP dari commit yang sedang aktif, jalankan perintah ini dari direktori utama repo.

```sh
git archive --format=zip --output=../IterationT-Bright-build.zip HEAD BACA.txt shaders
```
