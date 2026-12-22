# Pengujian, Optimasi, dan Log *Bug* — Semesta Ilmu (Godot 4.7)

Dokumen ini mencatat hasil pengujian dan perbaikan selama port prototipe HTML5 ke Godot.
Jenis *bug* mengikuti materi Pertemuan 14 (Bug pada Game). Parameter kinerja mengikuti
materi Pertemuan 13 (Game Optimization).

## 1. Uji otomatis

Perintah: `godot --headless --path . -- --selftest`

Hasil terakhir: **52 pemeriksaan lulus, 0 gagal** (dijalankan 3 kali berturut-turut). Cakupannya:

| Kelompok | Contoh pemeriksaan |
|---|---|
| Data dunia | 15 rumpun, 394 cabang ilmu, 394 bintang, 21 misi indra |
| Skor (P12) | XP level 8 = 1.093; faktor ulangan *k*; XP ulangan R = 0,37 dan *streak* 6 = 40; bonus waktu; titik setimbang 85% |
| *Collision layer* dan *mask* | Percikan 2/33, Kabut 3/1, RayCast 3, bintang 4/2, sumur 34, puing 6/35 |
| Fisika | *bounce* 0,5 dan *friction* 0,2 pada puing; rumus tumbukan lenting |
| Aset dan audio (P11) | SpriteFrames dimuat dari berkas; 5 animasi bintang; bus Musik/SFX/UI; *pool* SFX ≤ 8 suara; musik dan dengung berulang (*loop*) |
| FSM Kabut Lupa (P10) | PATROL → ALERT → CHASE → ABSORB → RETURN; kebal 2 detik; penalti *streak* |
| FSM keadaan game | PAUSED menghentikan pohon adegan; *resume* kembali ke EXPLORE |
| Alur bermain | menyalakan bintang; 40 soal selalu 4 pilihan unik; misi indra +15 XP sekali; Badai Sinaps (Gema, Kilat) |
| Simpan | kode progres SI2 dapat dimuat ulang; kode rusak ditolak |

## 2. Uji performa (Pertemuan 13)

Diukur pada laptop pengembang, jendela 1280×720, *renderer* Compatibility, V-Sync dimatikan saat *benchmark*.

| Parameter | Hasil |
|---|---|
| Waktu muat sampai layar mulai | 1,7–2,7 detik (termasuk *start-up* mesin Godot) |
| Waktu memunculkan Kabut Lupa | sebelum: ±254 ms (game tersendat); sesudah: 0,5–0,8 ms |
| FPS rata-rata dengan *culling* animasi bintang di luar layar (5 kali ukur) | 104–117 FPS, rata-rata 112 FPS |
| FPS rata-rata tanpa *culling* (5 kali ukur) | 91–104 FPS, rata-rata 100 FPS; *culling* menaikkan FPS rata-rata ±12% (rentang 5–26%) |
| Ukuran audio setelah impor (kompresi QOA) | 3,1 MB berkas WAV menjadi ±0,7 MB |
| Suara bersamaan | dibatasi 8 pemutar SFX (*pool*) |

Teknik optimasi yang dipakai:

- **Aset dibuat sekali, bukan saat bermain.** Sprite, suara, dan animasi dihasilkan alat `scripts/tools/bake_assets.gd` menjadi berkas PNG, WAV, dan .tres. Game hanya memuatnya.
- ***Culling*:** `VisibleOnScreenEnabler2D` menghentikan AnimationPlayer bintang yang berada di luar layar.
- ***Object pooling*:** 6 partikel ledakan cahaya dan 8 pemutar SFX dibuat sekali lalu dipakai ulang.
- **Mengurangi perulangan:** pembaruan retensi tiap detik hanya untuk bintang yang sudah ditemukan, bukan semua 394 bintang.
- **Fisika:** puing memakai `can_sleep`, sehingga puing yang diam tidak dihitung. Jumlah Kabut Lupa aktif dibatasi 3.
- **Audio:** berkas dikompresi QOA saat impor, jumlah suara bersamaan dibatasi, dan musik berupa *loop* pendek 8 detik.
- **Pemantauan:** overlay F3 menampilkan FPS, frame rata-rata dan terlama, *draw call*, jumlah node dan objek, *body* fisika aktif, memori, serta suara aktif.

## 3. Uji *build* dan tampilan

*Build* Windows (`SemestaIlmu.exe`, satu berkas) menjalankan uji otomatis yang sama dengan hasil 52/52 lulus, baik tanpa jendela maupun berjendela (OpenGL 3.3, GPU AMD Radeon). *Build* Web dijalankan di peramban (WebGL 2.0, *single-threaded*): layar mulai, pengisian nama, terbang dengan klik, dan Atlas berjalan tanpa *error* di konsol.

### Tampilan pada berbagai resolusi

Panel ulangan dan menu jeda diperiksa pada 1280×720 (16:9), 1024×768 (4:3), dan 600×900 (potret).
Setelah perbaikan B04, tidak ada panel yang terpotong. Tangkapan layar ada di folder `screenshots/` (25 dan 26).

## 4. Log *bug*

| ID | Jenis (P14) | Gejala | Penyebab | Perbaikan | Status dan bukti |
|---|---|---|---|---|---|
| B01 | *Performance bug* | Game tersendat ±254 ms saat Kabut Lupa pertama muncul | 24 *frame* sprite kabut 96×96 dengan *noise* dibuat dengan GDScript saat game berjalan | Sprite dibuat sekali oleh `bake_assets.gd` menjadi *sprite sheet* PNG dan SpriteFrames .tres | Selesai; 0,5–0,8 ms |
| B02 | *Memory bug* | Peringatan "ObjectDB instance leaked" saat game ditutup | *Playback* audio masih berjalan ketika game keluar | Fungsi `shutdown()`: simpan progres, hentikan semua audio, tunggu 2 *frame*, lalu keluar; penutupan jendela ditangani sendiri | Selesai; 0 kebocoran (run berjendela, `--verbose`) |
| B03 | *Audio bug* | Musik latar diam setelah 8 detik; dengung kabut hilang setelah 2 detik | `save_to_wav()` tidak menyimpan titik *loop*, dan impor "Detect from WAV" menganggapnya tidak berulang | Setelan impor `edit/loop_mode = Forward` untuk 7 berkas | Selesai; diuji otomatis |
| B04 | *UI bug* | Panel Badai Sinaps, Napas Tenang, dan Jeda terpotong di kiri atas | `set_anchors_preset()` dipanggil setelah panel masuk pohon adegan, sehingga posisi lama dipertahankan | `set_anchors_preset(PRESET_CENTER, true)` | Selesai; 3 resolusi |
| B05 | *UI bug* | Notifikasi XP, kartu naik level, dan panel bertumpuk dengan nama rumpun | Posisi berdekatan; *tween* nama rumpun mengembalikan transparansinya | Maksimal 4 notifikasi, nama rumpun digeser, *tween* dihentikan saat naik level atau saat panel dibuka | Selesai; tangkapan layar 03 dan 15 |
| B06 | *Logic bug* (input) | Menahan E yang membuka kartu langsung menyalakan bintang | Tombol yang sama masih tertahan dan dihitung sebagai "tahan" | Tahan baru dihitung setelah tombol dilepas sekali | Selesai |
| B07 | *Logic bug* | Kabut Lupa tertinggal di lokasi lama dan tidak muncul lagi di dekat pemain | Batas 3 kabut terisi kabut yang jauh | Kabut yang berjarak > 2.600 unit dari pemain memudar | Selesai |
| B08 | *UI/logic bug* | Klik bintang jauh hanya menerbangkan Percikan, kartunya tidak terbuka | *Autopilot* tidak menyimpan bintang tujuan | Sinyal `arrived_at_star` membuka kartu saat tiba | Selesai |
| B09 | Kualitas kode | Peringatan GDScript: variabel membayangi nama bawaan (`name`, `show`, `tr`, `wrap`), fungsi *static* dipanggil dari *instance*, pembagian bilangan bulat | Penamaan dan pemanggilan kurang tepat | Variabel diganti nama, fungsi dijadikan non-*static*, `floori()` | Selesai; 25 skrip diperiksa dengan peringatan sebagai *error*: 0 temuan |
| B10 | *Build* | Folder `screenshots/` ikut diimpor sebagai aset dan akan terbawa ke *build* | Folder berada di dalam proyek | Berkas `.gdignore` | Selesai |
| B12 | Uji tidak stabil (*flaky*) | Uji ABSORB → RETURN kadang gagal | Kabut uji diletakkan tepat 200 unit dari rumahnya, sama dengan radius "sudah tiba", sehingga kadang langsung kembali ke PATROL | Uji menaruh kabut 600 unit dari rumahnya | Selesai; 3 kali berturut-turut lulus |
| B13 | *UI bug* (Web) | Di *build* Web, ikon status Atlas (○ ● ◐ ★) dan tanda ✓ tampil sebagai kotak kosong | Font bawaan Godot tidak memuat simbol itu; versi desktop meminjam font sistem Windows, peramban tidak | Ikon dibuat sebagai gambar PNG oleh `bake_assets.gd`; tanda ✓ diganti teks | Selesai; diuji di peramban |
| B14 | *UI bug* | Esc tidak menutup Atlas atau menu jeda saat kotak teks sedang aktif | Kotak teks yang fokus menelan tombol Esc sebelum sampai ke `_unhandled_input` | Esc ditangkap di `_input` panel; tombol P tetap lewat `_unhandled_input` agar bisa diketik | Selesai; diuji di peramban |
| B11 | Alat ukur | Label "proses" di overlay terbaca sebagai rata-rata | `Performance.TIME_PROCESS` adalah *frame* terlama per detik | Label diganti: *frame* rata-rata (dari FPS) dan *frame* terlama | Selesai |

Catatan: pada mode *headless* (tanpa layar), Godot masih melaporkan *playback* audio tertinggal saat keluar.
Hal ini berasal dari *driver* audio *dummy* yang tidak memproses penghentian suara. Pada run berjendela dengan *driver* audio sungguhan tidak ada kebocoran.
