# Lucid — lebih banyak pilihan warna wallpaper di Matugen

Mod kecil untuk desktop **Lucid** (Hyprland + Quickshell) yang membuat pilihan
warna Matugen di *Settings → Colours* jauh lebih banyak:

- **Swatch warna wallpaper jauh lebih bervariasi** (sebelumnya mentok 4).
  - 4 pertama tetap warna sumber asli Matugen (`--source-color-index 0..3`;
    Matugen 4.2 menolak indeks 4 ke atas).
  - 8 berikutnya diekstrak sendiri dari gambar oleh `wallpaper-colours.py`:
    piksel gambar dikecilkan ke thumbnail, dijumlahkan per sektor hue (24
    sektor, diberi bobot kevividan) plus beberapa tone netral, lalu warna yang
    terlalu dekat dengan warna Matugen atau satu sama lain dibuang. Jadi
    aksen kecil yang vivid pun ikut terambil, bukan cuma warna dominan.
  - Setelah itu, warna dominan utama diputar mengelilingi roda hue dalam 11
    langkah 30° (label `+30°`, `+60°`, …, `+330°`), sehingga wallpaper yang
    hanya punya satu hue atau bahkan monokrom tetap menawarkan palet yang
    benar-benar berbeda. Saturasi dinaikkan minimal 0.5 dan value dijaga di
    rentang 0.55–0.8 supaya hasilnya tetap terbaca sebagai aksen; bila warna
    dasar abu-abu, putaran dimulai dari biru netral.
  - Totalnya sekitar 18–22 swatch per gambar (tergantung banyak warna yang
    lolos ekstraksi), dibungkus otomatis beberapa baris di Settings.
  - Tiap kandidat dipratinjau sebagai `primary` dengan style dan contrast yang
    sedang aktif.
- **Style "Smart"** ditambahkan ke daftar Style (Matugen 4.2 punya 10 scheme,
  UI sebelumnya cuma menampilkan 9).
- **Memilih swatch ke-5 dan seterusnya benar-benar mengganti palet**: warna
  yang dipilih disimpan sebagai `matugenSourceHex`, lalu palet dibangun dengan
  `matugen color hex <warna>` (bukan `matugen image`), dan field `image` di
  JSON skema diisi gambar yang sedang dipakai supaya template `{{image}}` tetap
  jalan.
- **Perbaikan pendukung**: `set-wallpaper.sh` sebelumnya menganggap permintaan
  dengan gambar, mode, dan tema yang sama sebagai "tidak ada perubahan",
  sehingga ganti Style/Contrast/warna sumber tidak membangun ulang palet.
  Sekarang setelan generator (scheme, contrast, source index, source hex) ikut
  menjadi identitas permintaan.

## File yang diubah

| File | Perubahan |
| --- | --- |
| `~/.config/lucid/wallpaper-colours.py` | **baru** — ekstraktor warna tambahan + mode `--moods` untuk memutar hue |
| `~/.config/lucid/wallpaper-colours.sh` | gabungkan 4 warna Matugen + 8 warna ekstra + 11 putaran hue, cache, pratinjau paralel |
| `~/.config/lucid/matugen-options.sh` | whitelist `scheme-smart`, fungsi `matugen_source_hex()` |
| `~/.config/hypr/scripts/wallpaper/set-wallpaper.sh` | bangun palet dari hex pilihan, `palette_key` ikut hex, setelan generator masuk identitas permintaan |
| `~/.config/quickshell/Prefs.qml` | pref baru `matugenSourceHex` |
| `~/.config/quickshell/lucidprefs/WallpaperColours.qml` | `Row` → `Flow` (membungkus beberapa baris), label 1st–12th dan `+30°`-style untuk putaran hue, sinyal `chosen(index, hex)` |
| `~/.config/quickshell/lucidprefs/ColoursPage.qml` | chip **Smart**, simpan `matugenSourceHex`, teruskan `LUCID_MATUGEN_SOURCE_HEX`, deskripsi diperbarui |

## Pasang

Kebutuhan: desktop Lucid yang sudah ada (Quickshell, Matugen 4.2, `jq`,
`python3` + Pillow). Semua file di `files/` adalah salinan lengkap dari file
yang sudah dimodifikasi.

```bash
git clone https://github.com/nnwut/my-dotfile.git
cd my-dotfile/lucid/matugen-more-colours
./install.sh
```

`install.sh` mencadangkan file lama ke
`~/.cache/lucid-matugen-more-colours-backup-<waktu>/` sebelum menimpa, lalu
menyalin file ke `~/.config`. Quickshell memuat ulang QML secara otomatis;
kalau tidak, restart sesi Quickshell. Buka *Settings → Colours* untuk melihat
swatch tambahan.

> **Catatan**: file di `files/` berasal dari versi Lucid yang dipakai saat mod
> ini dibuat. Kalau Lucid-mu sudah diperbarui dan file aslinya berbeda,
> `install.sh` akan menimpa file tersebut; pulihkan dari folder cadangan bila
> perlu. Untuk menerapkan manual, ambil bagian yang relevan dari tiap file.

## Kembalikan seperti semula

Salin balik file dari folder cadangan:

```bash
BK=$(ls -dt ~/.cache/lucid-matugen-more-colours-backup-* | head -1)
cp -a "$BK/.config/." ~/.config/
```

Lalu hapus `~/.config/lucid/wallpaper-colours.py` bila sebelumnya tidak ada.

## Catatan perilaku

- Warna ekstra di-cache di `~/.cache/lucid/wallpaper-colours/` per gambar
  (path, ukuran, mtime), daftar warna yang dikecualikan, dan versi ekstraktor;
  cache lebih dari 90 hari dibersihkan otomatis.
- Gambar monokrom atau dengan sedikit hue tetap mendapat swatch ekstra
  seadanya dari gambar, lalu dilengkapi 11 putaran hue dari warna dominannya
  supaya pilihan palet tetap bervariasi. Swatch putaran hue ditandai label
  `+30°` dan seterusnya (bukan nomor urut).
- Semua proses berjalan lokal; tidak ada data yang dikirim ke mana pun.
