# Semesta Ilmu (Godot 4)

Game eksplorasi 2D: pemain menjadi percikan cahaya yang menjelajahi galaksi berisi
394 cabang ilmu dalam 15 rumpun, menyalakan bintang, lalu menjaganya tetap terang
lewat ulangan berjarak (*spaced repetition*). Project Akhir mata kuliah
Pemrograman Game A (IF21A10), Universitas Jenderal Soedirman.

Port dari prototipe HTML5 Canvas + JavaScript ke **Godot 4.7** (GDScript, *renderer* Compatibility).

## Menjalankan
1. Buka Godot 4.7, pilih **Import**, arahkan ke berkas `project.godot`.
2. Tekan **F5** (adegan utama `scenes/main.tscn`).

Perintah pendukung:

    godot --headless --path . -- --selftest          # uji otomatis (52 pemeriksaan)
    godot --path . -- --demo=<folder>                # demo otomatis + tangkapan layar + benchmark
    godot --headless --path . --script res://scripts/tools/bake_assets.gd   # buat ulang aset

## Kontrol
| Aksi | Papan ketik | Tetikus | Gamepad |
|---|---|---|---|
| Terbang | WASD / panah | klik titik atau bintang tujuan | stik kiri / D-pad |
| Jelajahi / ulangi bintang | E, Spasi, Enter (tahan untuk menyalakan) | klik bintang | A |
| Pilih jawaban, tombol Gema | 1–4 | klik | |
| Atlas Ilmu | M | | Y |
| Napas tenang | B | | X |
| Jeda (statistik, pengaturan, kode progres) | Esc / P | | Start |
| Perbesaran | + / − | roda tetikus | LB / RB |
| Overlay performa | F3 | | |

## Fitur
- 394 bintang dari `data/ilmu.json`, disusun spiral sudut emas per rumpun; nebula per rumpun.
- Kurva lupa R = e^(−Δt/S); bintang meredup saat R < 0,5 dan perlu diulang.
- Ulangan pilihan ganda dengan kesulitan adaptif (target benar ±85%), *streak*, dan bintang emas.
- **Skor** (P12): XP dan level dengan skor dasar, bonus waktu, pengali *combo* (*streak*), skor pencapaian (rumpun lengkap, bintang dikuasai), dan penalti (Kabut Lupa). Statistik lengkap di menu jeda.
- **Kabut Lupa** (P10): musuh AI dengan FSM PATROL → ALERT → CHASE → ABSORB → RETURN, VisionArea, RayCast2D, Hitbox, dan dengung posisional (AudioStreamPlayer2D).
- **FSM keadaan game**: START, EXPLORE, DISCOVER, REVIEW, STORM, BREATH, ATLAS, PAUSED.
- **Badai Sinaps** setiap 4 penemuan: Gema (memori kerja) dan Kilat (kendali diri).
- **Fisika**: CharacterBody2D (pemain, musuh), StaticBody2D (asteroid besar), RigidBody2D (puing, tumbukan lenting), sumur gravitasi bintang emas (Area2D *gravity point*, dibaca dengan `get_gravity()`).
- **Animasi**: AnimatedSprite2D dari *sprite sheet* (Percikan: diam/terbang/menyalakan; Kabut Lupa: patroli/waspada/kejar/serap), AnimationPlayer (status bintang), Tween (Inti, *squash*, HUD), GPUParticles2D dan CPUParticles2D.
- **Audio** (P11): Audio Manager dengan BGM (*crossfade* per rumpun), SFX (*pool* 8 pemutar), suara UI, bus Musik/SFX/UI, dan pengatur volume. Suara berhenti saat jeda.
- Atlas Ilmu dengan pencarian, misi indra (+15 XP), napas tenang, peta mini, getar ponsel/gamepad, mode gerak dikurangi.
- Simpan otomatis per profil di `user://profil_<nama>.json`; kode progres SI2 (kompresi + base64).
- **Optimasi** (P13): aset dibuat sekali (bukan saat bermain), *culling* animasi di luar layar, *object pooling*, kompresi audio QOA, overlay performa F3.
- **Pengujian dan *bug*** (P14): lihat `docs/pengujian_dan_log_bug.md`.
- Semua aset visual dan audio dibuat sendiri secara prosedural (alat `bake_assets.gd`), tanpa aset pihak ketiga.

## Struktur
    assets/sprites/             sprite sheet PNG, SpriteFrames (.tres), tekstur cahaya
    assets/audio/               efek suara, suara UI, napas, dengung kabut, 6 loop musik (WAV)
    assets/anim/                AnimationLibrary bintang
    assets/ui/theme.tres        tema antarmuka
    data/ilmu.json              15 rumpun, 394 cabang ilmu, 21 misi indra
    scenes/                     main, percikan, star, kabut_lupa, asteroid, puing, inti
    scripts/autoload/           GameState, SaveManager, AudioManager
    scripts/ui/                 HUD, StormPanel, BreathPanel, AtlasPanel, PauseMenu, PerfOverlay, MiniMap, HoldRing
    scripts/tools/              bake_assets, sprite_factory, self_test, demo_runner
    docs/                       pengujian dan log bug
    default_bus_layout.tres     bus audio Master, Musik, SFX, UI

Collision layer: 1 World, 2 Player, 3 Enemy, 4 Star, 5 SafeZone, 6 Debris.
