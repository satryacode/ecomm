# Desain: Skin Baru, Tata Letak Tablet, dan Foto Menu (Kantin POS)

**Tanggal:** 18 November 2026
**Status:** menunggu persetujuan pemilik proyek
**Mengubah:** `docs/superpowers/specs/2026-11-14-kantin-pos-design.md` (spek induk). Dokumen ini hanya menjelaskan yang **berubah**. Apa pun yang tidak disebut di sini tetap berlaku seperti di spek induk.

---

## 1. Maksud dan alasannya

Aplikasi ini berjalan dan sudah benar, tapi tampilannya adalah Material default berwarna teal — pemilik proyek menyebutnya "jelek sekali". Karena ini bahan ajar, tampilannya bukan hal sepele: mahasiswa meniru apa yang mereka lihat. Aplikasi contoh yang terlihat seperti latihan tutorial mengajarkan bahwa hasil seperti itu sudah memadai.

Ada alasan kedua yang lebih dalam. Aplikasi sekarang tersebar di tiga layar terpisah — katalog, keranjang, pembayaran — karena awalnya dirancang untuk ponsel. Perangkat yang sebenarnya dipakai adalah **tablet dalam posisi landscape**. Di layar selebar itu, memaksa kasir berpindah layar hanya untuk melihat isi keranjang adalah pemborosan ruang dan waktu. Kasir kantin bekerja di bawah tekanan antrean istirahat; setiap perpindahan layar adalah satu detik yang hilang dan satu kesempatan salah tekan.

Alasan ketiga: katalog tanpa foto memaksa kasir membaca. Membaca dua puluh dua nama lebih lambat daripada mengenali gambar, dan kasir kantin sekolah sering bukan juru ketik terlatih.

Referensi tampilan yang dipilih pemilik proyek adalah dasbor POS **Brightpos**: aksen hijau limau, kartu putih bersudut membulat, bayangan lembut, sidebar kiri, panel tagihan di kanan, grid menu yang dipimpin foto.

---

## 2. Goals

1. Satu layar kerja untuk kasir: sidebar, katalog, dan pesanan terlihat bersamaan di tablet landscape.
2. Katalog dipimpin foto, bukan teks.
3. Palet dan bentuk visual yang konsisten di seluruh aplikasi, menggantikan Material default.
4. Halaman QRIS yang fokus, dengan hitung mundur yang membebaskan kasir dari keharusan menekan tombol setiap transaksi.
5. Foto yang lisensinya jelas dan dapat dipertanggungjawabkan kalau repo ini dipublikasikan.
6. Semua perilaku bisnis yang sudah ada tetap utuh dan tetap terbukti oleh tes.

## 3. Non-goals

1. Tidak ada perubahan pada aturan bisnis mana pun kecuali satu yang disebut di §6.3 (kedaluwarsa QRIS).
2. Tidak ada endpoint baru. `/cancel` dan `/transactions` sudah cukup, sama seperti waktu fitur Ubah pesanan dibangun.
3. Tidak ada tata letak khusus ponsel potret. Lihat §7.4.
4. Tidak ada unggah foto dari aplikasi. Foto adalah data seed, bukan fitur.
5. Tidak ada mode gelap.
6. Tidak ada animasi transisi antar layar di luar yang sudah disediakan Flutter.
7. Tidak ada penanganan untuk jendela sempit ketika jam mencapai nol tepat saat sebuah permintaan sedang terbang. Ditunda sadar untuk MVP — lihat §6.5.
8. Tidak ada kolom nama salinan di `transaction_items`. Struk lama boleh ikut berubah ketika nama menu berubah — lihat §5.3.

## 4. Anti-goals

Hal-hal yang membuat pekerjaan ini gagal walaupun secara teknis jalan:

1. **Tampilan cantik yang menyembunyikan keadaan.** Stok habis, galat jaringan, sesi kedaluwarsa, dan keranjang kosong harus tetap sejelas sekarang. Kartu putih yang rapi tidak boleh membuat "Stok 0" jadi samar.
2. **Foto yang salah barang.** Katalog kantin yang menampilkan foto orang asing pada item "Risoles" lebih buruk daripada katalog tanpa foto sama sekali. Lihat §5.2.
3. **Menambah dependensi.** Spek induk mengunci empat dependensi. Skin ini tidak boleh memperkenalkan paket ikon, paket tema, paket QR, atau paket gambar.
4. **Aplikasi yang hanya indah di satu ukuran jendela.** Kalau jendela diperkecil dan tata letaknya pecah dengan `RenderFlex overflowed`, itu cacat — bukan konsekuensi wajar.
5. **Mengorbankan pelajaran demi kemudahan.** Foto harus datang dari API sebagai URL, bukan ditempel sebagai aset di dalam aplikasi Flutter. Menempelkannya akan menghapus pelajaran tentang bagaimana aplikasi mengambil berkas dari server.

## 5. Foto menu

### 5.1 Sumber dan lisensi

Semua foto diambil dari **Wikimedia Commons**, dan hanya berkas berlisensi Creative Commons atau domain publik. Alasannya dua: lisensinya tegas dan dapat dilacak, dan cakupan makanan Indonesianya jauh lebih baik daripada Unsplash atau Pexels — Batagor, Risoles, Siomay, dan Tahu Isi praktis tidak ada di sana.

Konsekuensinya setiap foto memerlukan atribusi. Itu diterima sebagai harga yang wajar.

**Berkas atribusi:** `backend/database/seeders/FOTO-SUMBER.md`, satu baris per foto, memuat nama item, judul berkas di Commons, pembuat, lisensi, dan URL halaman berkasnya. Berkas ini ikut di-commit.

### 5.2 Foto dipilih tangan, bukan hasil teratas

Ini bukan kehati-hatian berlebihan. Pengecekan nyata terhadap dua belas item makanan lewat API Commons menemukan dua kesalahan pada hasil teratas:

- **Risoles** → `File:Felipe Crespo y Nancy Risol en 2019.jpg`, foto dua orang.
- **Nasi Goreng** → `File:Nasi goreng pattaya 20231028 120535.jpg`, nasi goreng berbungkus telur dadar, bukan nasi goreng kantin biasa.

Dua dari dua belas. Untuk minuman hasilnya lebih buruk lagi: "Es jeruk" memunculkan foto jeruk utuh, "Milk carton" memunculkan foto grup musik bernama The Milk Carton Kids, "Bottled mineral water" memunculkan pabrik pembotolan.

**Aturannya:** setiap foto dilihat dengan mata sebelum dipakai. Hasil teratas pencarian tidak boleh dipercaya begitu saja. Kalau tidak ada foto yang layak untuk satu item, item itu diseed tanpa foto dan kartunya memakai bentuk tanpa-foto (§7.2) — itu lebih baik daripada foto yang salah.

### 5.3 Tiga item diganti jadi generik

Bukan karena lisensi foto, tapi karena merek dagang. Ini bahan ajar yang mungkin diunggah ke GitHub, dan katalog kantin fiktif tidak perlu menyebut merek asli.

| Sekarang | Jadi | Alasan |
|---|---|---|
| Yakult | **Minuman Yogurt** | Yakult adalah merek dagang; namanya sendiri ada di seeder. |
| Air Mineral | Air Mineral (nama tetap) | Namanya sudah generik, tapi fotonya harus botol/gelas tanpa merek — bukan Aqua. |
| Susu Kotak | Susu Kotak (nama tetap) | Namanya sudah generik, tapi fotonya harus kemasan polos — bukan Ultra Milk atau Indomilk. |

Harga, kategori, dan stok ketiganya tidak berubah. Ini mengubah §7 spek induk pada satu baris: `Yakult` menjadi `Minuman Yogurt`.

**Penggantian nama ini menulis ulang struk lama.** `transaction_items` menyimpan `price` sebagai salinan saat pembelian — komentarnya di migrasi menyebut alasannya: "supaya struk lama tidak berubah ketika harga menu berubah". Tapi **nama tidak ikut disalin**; nama diambil lewat relasi ke `menu_items`. Jadi setiap transaksi lama yang berisi Yakult akan menampilkan "Minuman Yogurt" setelah penggantian nama.

Rancangan aslinya melindungi harga tapi tidak melindungi nama. Itu ketimpangan yang nyata, dan kebetulan pekerjaan inilah yang pertama kali menyentuhnya.

**Keputusan pemilik proyek: dibiarkan.** Struk lama boleh ikut berubah. Menambah kolom nama di `transaction_items` adalah pekerjaan di luar lingkup ini, dan untuk data demo akibatnya tidak penting. Dicatat supaya tidak ditemukan ulang sebagai kejutan.

### 5.4 Penyimpanan dan penyajian

- Berkas foto diunduh dan disimpan di **`backend/public/images/menu/`**, ikut di-commit.
- Basis data menyimpan **nama berkasnya saja**, bukan URL penuh. Kolom baru `menu_items.image`, `string`, **nullable** — null berarti item itu tidak punya foto.
- API mengembalikan **URL penuh**, dirakit dari nama berkas saat respons dibuat. Nama fieldnya `image_url`, dan nilainya `null` kalau kolomnya null.
- Flutter hanya menerima URL dan menampilkannya. Aplikasi tidak pernah merakit URL sendiri.

**Dari mana host URL-nya diambil (keputusan saya).** Host dirakit dari **permintaan yang masuk**, bukan dari `APP_URL` atau `ASSET_URL`. Alasannya: `backend/.env` saat ini berisi `APP_URL=http://localhost` tanpa porta, jadi apa pun yang dibangun dengan `asset()` akan menghasilkan `http://localhost/images/menu/x.jpg` — salah ketika server dijalankan di porta 8000, dan dari tablet fisik justru menunjuk ke tablet itu sendiri. API tetap menjawab dengan benar sementara semua foto gagal diam-diam. Spek induk §8.3 menyebut alamat server sebagai sumber frustrasi nomor satu mahasiswa dan sengaja memusatkannya di satu tempat; mengambil host dari permintaan menjaga `mobile/lib/config.dart` tetap satu-satunya alamat yang perlu disunting siapa pun.

**CORS harus diperlebar, dan ini wajib.** `backend/config/cors.php` sekarang berisi `'paths' => ['api/*']`, jadi berkas di `/images/menu/*` tidak mendapat header CORS sama sekali. Aplikasi Flutter disajikan dari porta 5173 sementara backend di 8000 — beda origin. Flutter web mengambil bita gambar lewat permintaan HTTP, jadi **setiap foto akan gagal dimuat di Chrome** padahal API-nya menjawab dengan benar. Chrome adalah jalur verifikasi utama proyek ini (spek induk §12), jadi tanpa perbaikan ini pekerjaannya tidak bisa dibuktikan sama sekali. `images/*` ditambahkan ke daftar `paths`.

Alasan pembagian ini adalah pelajarannya: basis data menyimpan identitas berkas, server tahu di mana berkas itu tinggal, dan klien hanya tahu URL. Kalau nanti foto dipindah ke CDN, hanya satu lapisan yang berubah.

**Ukuran berkas.** Foto diturunkan ukurannya sebelum di-commit. Kartu katalog hanya selebar sekitar 175 piksel logis pada lebar acuan 1280, jadi lebar 400 piksel sudah lebih dari cukup bahkan untuk layar ber-DPI tinggi. Repo bahan ajar tidak boleh membengkak oleh dua puluh dua foto resolusi penuh.

### 5.5 Bagaimana data foto sampai ke dua basis data yang berbeda

Ada dua jalan masuk yang harus dilayani sekaligus, dan keduanya tidak bisa dilayani oleh satu mekanisme.

**Klon baru (jalur mahasiswa)** hanya mendapat data dari seeder. Jadi nama berkas foto ditulis langsung di `MenuItemSeeder`, berikut nama `Minuman Yogurt` yang sudah generik.

**Basis data `ecomm` milik pemilik proyek** tidak boleh di-seed ulang. `MenuItemSeeder` memakai `MenuItem::create()` di dalam perulangan, jadi menjalankannya ulang akan menggandakan kedua puluh dua baris — dan di dalamnya ada catatan transaksi dari uji jalan yang tidak tergantikan.

**Keputusan pemilik proyek: pakai satu migrasi data.** Migrasi itu mengisi kolom foto berdasarkan nama item dan mengganti `Yakult` menjadi `Minuman Yogurt` pada basis data yang sudah ada. Syaratnya:

- Migrasi hanya menyentuh tabel `menu_items`. `transactions` dan `transaction_items` tidak disentuh sama sekali.
- Urutannya penting: isi dulu kolom foto untuk baris bernama `Yakult`, baru ganti namanya. Terbalik, barisnya tidak akan ketemu.
- Migrasi harus aman dijalankan pada basis data yang barisnya belum ada (klon baru yang bermigrasi sebelum di-seed). Tidak ada baris yang cocok berarti tidak ada yang berubah, bukan galat.
- `down()` mengembalikan nama lama dan mengosongkan kolom foto.
- Dijalankan dengan `php artisan migrate`. **Tidak pernah `migrate:fresh`.**

---

## 6. Halaman QRIS

### 6.1 Bentuknya

Halaman **fokus** dan penuh, bukan panel di dalam layar utama. Katalog tidak terlihat sama sekali.

Keputusan ini menutup satu jebakan. Pesanan terkunci selama transaksi menunggu pembayaran — itu sebabnya Ubah pesanan harus membatalkan transaksi lebih dulu. Kalau katalog tetap terpampang dan bisa ditekan di sebelah QRIS, kasir bisa menyentuh satu kartu dan diam-diam mengubah keranjang yang sedang terkunci. Halaman fokus membuat jebakan itu tidak mungkin terjadi.

Keputusan ini juga berarti **navigasi yang sudah ada tetap utuh**: `push` ke layar pembayaran, `pop` kembali untuk Ubah pesanan. Pekerjaan 14–16 November tidak ada yang dibongkar.

Susunannya memanfaatkan tablet landscape: QR besar di kiri menghadap siswa, rincian pesanan dan tombol di kanan untuk kasir. Tablet tidak perlu diputar bolak-balik.

### 6.2 Hitung mundur

Enam puluh detik, dimulai saat transaksi berhasil diklaim.

Tampilannya: angka besar `MM:SS`, label, dan bilah kemajuan di bawahnya. Di bawah 15 detik, angka dan bilah berubah dari hijau limau ke jingga — supaya kasir sempat menekan Selesai kalau siswa sudah membayar.

> **Catatan untuk pembaca di masa depan.** Angka 60 detik sempat saya pertanyakan: memindai QRIS, membuka aplikasi bank, mengetik PIN, dan menunggu konfirmasi sering memakan empat puluh sampai enam puluh detik untuk orang yang lancar, dan QRIS sungguhan biasanya berlaku beberapa menit. Risikonya adalah banyak transaksi kedaluwarsa karena siswa mengetik PIN agak lama, yang berarti banyak baris `gagal` dan banyak pengulangan. Pemilik proyek sudah mendengar keberatan ini dan tetap memilih 60 detik. Itu keputusannya, dicatat di sini supaya tidak perlu diperdebatkan ulang.

### 6.3 Waktu habis = dibatalkan, keranjang tetap utuh

Ini satu-satunya aturan bisnis yang berubah di seluruh dokumen ini.

Kalau hitung mundur mencapai nol tanpa ada tombol ditekan, transaksi **dibatalkan** — sama seperti QRIS sungguhan yang kedaluwarsa, bukan dianggap lunas.

Arahnya dipilih sadar. Salah mencatat "batal" biayanya dua puluh detik untuk mengulang pesanan. Salah mencatat "lunas" biayanya uang yang hilang tanpa jejak sampai kas ditutup. Dua kesalahan itu tidak setara, jadi defaultnya dipasang ke arah yang murah.

Yang terjadi tepatnya **sama persis dengan menekan Ubah pesanan**, hanya dipicu oleh waktu:

1. Transaksi pending dibatalkan (tercatat sebagai `gagal`).
2. Kasir kembali ke layar pesanan.
3. **Isi keranjang tetap utuh.**
4. Stok diperiksa ulang.
5. Muncul pesan yang menjelaskan kenapa: "Waktu pembayaran habis. Pesanan masih tersimpan."
6. Tekan Bayar lagi akan mengklaim trxId **baru**.

Keranjang sengaja dipertahankan. Waktu habis biasanya bukan keputusan kasir untuk membatalkan jualan — biasanya kasir lengah sebentar sementara siswanya masih berdiri di depan dengan uang di tangan. Mengosongkan keranjang akan memaksa kasir mengetik ulang lima item untuk kesalahan yang bukan kesalahannya.

**Konsekuensi yang harus diterima:** sekarang ada **tiga** hal yang melahirkan baris `gagal` — Batal, Ubah pesanan, dan waktu habis. Tabel transaksi akan berisi lebih banyak baris gagal daripada sebelumnya. Itu konsekuensi sadar, bukan cacat, dan §6.4 spek induk sudah menyatakan prinsip ini untuk dua pemicu yang pertama.

**Kalau pembatalan dari jam itu sendiri gagal (keputusan saya).** Jam mencapai nol, aplikasi memanggil `/cancel`, dan server mati atau permintaannya kehabisan waktu. Ini kasus yang tidak punya padanan di Ubah pesanan: di sana kasir tinggal menekan tombolnya lagi, sedangkan kedaluwarsa tidak punya tombol untuk ditekan ulang.

Aplikasi **tetap di halaman pembayaran**, menampilkan jam pada 00:00, dan memunculkan tombol **"Coba lagi"** yang mengulang pembatalan. Kasir tidak dikembalikan ke layar pesanan, karena pembatalannya belum tentu terjadi dan mengatakan "dibatalkan" akan jadi bohong. Tombol Selesai dinonaktifkan selama keadaan ini.

Intinya: masalahnya adalah "tidak ada tombol untuk ditekan ulang", jadi obatnya adalah menyediakan tombol itu. Yang tidak boleh terjadi adalah jalan buntu — halaman tanpa gerakan mundur (`PopScope canPop: false`), jam mati, dan tidak ada satu pun tindakan yang tersisa.

### 6.4 Tombol

Ketiga tombol dan perilakunya tidak berubah dari yang sudah dibangun dan diuji. Yang berubah hanya penempatan dan bentuknya: **Selesai** besar dan berwarna hijau limau, **Ubah pesanan** dan **Batal** lebih kecil berdampingan di bawahnya.

### 6.5 Jam berhenti pada tindakan pertama kasir (keputusan saya)

Hitung mundur berhenti pada **tindakan pertama kasir di halaman ini, dan tidak pernah jalan lagi** — bukan hanya ketika kasir meninggalkan halaman.

Aturan ini menutup dua jebakan yang tidak kelihatan sampai ditelusuri ke kodenya.

**Jebakan pertama: lomba antara Selesai dan jam.** Kasir menekan Selesai di detik 00:59. Permintaannya sampai ke server di detik 01:00,2 dan berhasil — uangnya masuk, stok berkurang. Kalau jam tetap jalan, jam itu lalu membatalkan transaksi yang sudah lunas, menerima 409 dari server, dan kode yang ada sekarang melaporkan 409 itu sebagai hasil penjualan. Kasir diberi tahu pembayaran gagal padahal uangnya sudah masuk. Itu persis jenis kesalahan mahal yang kita hindari waktu memutuskan arah kedaluwarsa di §6.3.

**Jebakan kedua: jam memakan hak pilih kasir.** Spek induk §6.4 sengaja membiarkan transaksi tetap pending ketika pemeriksaan stok gagal, supaya kasir yang memilih antara Batal dan Ubah pesanan. Kalau jam tetap jalan selagi dialog itu terbuka, enam puluh detik diam-diam mencabut pilihan yang sengaja diberikan. Kasir yang sedang membaca dialog sudah terlibat; dia tidak butuh dibebaskan oleh jam.

Keduanya hilang dengan satu aturan: jam membebaskan kasir yang **belum** bertindak, dan diam begitu kasir bertindak.

**Lingkup untuk MVP (keputusan pemilik proyek).** Aturan di atas berhenti sampai di situ: jam dimatikan pada penekanan tombol. Itu satu baris, dan tanpanya bukan ada *risiko* kasir diberi tahu hal yang keliru — melainkan kepastian, setiap kali permintaan Selesai menyeberangi detik keenam puluh.

Yang **tidak** ditangani di MVP ini adalah jendela sempit yang tersisa: jam mencapai nol pada saat yang sama ketika sebuah permintaan sedang terbang. `PaymentViewModel` punya satu penjaga `_isSubmitting` yang membuat permintaan kedua gagal diam-diam dengan pesan `null`, jadi pembatalan dari jam yang jatuh tepat di jendela itu akan hilang tanpa jejak — kasir tertinggal di layar berjam 00:00 dengan transaksi yang masih pending di server.

Pemilik proyek sudah mendengar ini dan memutuskan menundanya. Itu keputusan yang bisa dipertahankan: jendelanya selebar satu perjalanan jaringan, kasirnya masih bisa menekan Batal atau Ubah pesanan untuk keluar, dan tidak ada uang yang salah catat — yang terjadi hanya jam yang terlihat mati. Dicatat di sini supaya yang menemukannya nanti tahu ini lubang yang diketahui, bukan yang terlewat.

---

## 7. Tata letak dan palet

### 7.1 Kerangka tiga kolom

Lebar acuan 1280×800, tablet landscape.

| Kolom | Lebar | Isi |
|---|---|---|
| Sidebar | 200 px | Merek, Katalog, Riwayat, nama kasir, Keluar |
| Konten | sisa | Katalog atau Riwayat |
| Panel kanan | 320 px | Pesanan (di Katalog) atau detail transaksi (di Riwayat) |

Sidebar dan panel kanan adalah kerangka yang sama di kedua layar; yang berganti hanya isinya.

Semua isi AppBar lama menemukan tempat barunya: judul jadi judul kolom konten, Riwayat dan Keluar pindah ke sidebar, Muat ulang jadi ikon di sebelah pemilih kategori, dan tab Makanan/Minuman jadi *segmented control*.

**Layar Keranjang hilang.** Panel kanan *adalah* keranjangnya dan selalu terlihat, jadi `CartView` beserta rutenya dihapus. Ini mengubah §6.2 spek induk.

### 7.2 Kartu katalog

Grid **digerakkan oleh lebar, bukan jumlah kolom tetap** — empat kolom pada lebar acuan 1280, dan lebih sedikit pada jendela yang lebih sempit. Kode yang ada sekarang sudah bekerja begitu (`SliverGridDelegateWithMaxCrossAxisExtent`), dan itu dipertahankan.

Ini mengoreksi cacat di draf pertama dokumen ini. "Empat kolom" kalau diambil harfiah bertabrakan dengan lantai 1024 piksel di §7.4: pada 1024, dikurangi sidebar 200 dan panel 320, hanya tersisa 504 piksel — empat kartu berarti sekitar 120 piksel per kartu, terlalu sempit untuk foto, nama yang membungkus seperti "Nasi Ayam Geprek", harga, dan baris stok sekaligus. Hasilnya `RenderFlex overflowed`, yang menurut §11.7 adalah kegagalan. Grid yang digerakkan lebar menyelesaikan keduanya tanpa kompromi.

Setiap kartu: foto di atas, nama, harga tebal, dan sisa stok. Kartu yang sudah masuk keranjang mendapat lencana jumlah di pojok foto, supaya kasir melihatnya tanpa menoleh ke panel kanan.

Item tanpa foto memakai bentuk pengganti yang jelas-jelas bukan foto — bukan kotak kosong yang terlihat seperti gambar gagal dimuat.

Stok menipis ditandai dengan warna, dan stok nol harus tetap sejelas sekarang.

### 7.3 Palet

Nilai-nilai ini berasal dari mockup yang sudah disetujui. Builder boleh merapikan, tidak boleh mengganti arahnya.

| Peran | Nilai |
|---|---|
| Aksen utama | `#C6F24E` (hijau limau) |
| Teks di atas aksen | `#16200C` |
| Sidebar | `#0F1511` |
| Latar halaman | `#EEF1EC` |
| Permukaan kartu | `#FFFFFF` |
| Teks utama | `#121712` |
| Teks sekunder | `#6B7A66` |
| Peringatan | `#B8701C` |
| Bahaya / batal | `#A4544F` |

Sudut membulat 12–14 px untuk kartu, 10 px untuk kontrol. Bayangan lembut dan tipis, bukan tebal.

### 7.4 Ukuran jendela minimum

Target perangkatnya tablet landscape, dan tiga kolom tidak muat di layar sempit.

**Keputusan saya, bukan keputusan pemilik proyek:** lebar minimum yang didukung adalah **1024 piksel logis**. Di bawah itu aplikasi menampilkan satu pesan yang meminta pengguna memperbesar jendela atau memutar perangkat, bukan mencoba menyusun ulang tata letaknya.

Alasannya: membangun tata letak sempit yang benar berarti membangun aplikasi kedua, dan tidak ada yang akan memakainya. Yang penting adalah tidak pecah — aplikasi yang menampilkan pesan jujur lebih baik daripada aplikasi yang melempar `RenderFlex overflowed` dan membuat mahasiswa mengira itu normal. Silakan dibantah kalau demo di kelas memerlukan jendela yang lebih kecil.

### 7.5 Layar Masuk

Satu kartu di tengah layar kosong, dengan palet dan merek yang sama. Tidak ada keputusan yang perlu diambil di sini; dicatat sebagai keputusan saya.

### 7.6 Riwayat

Kerangka yang sama. Pemilih tanggal di kanan atas, dua kotak ringkasan (Total Pemasukan, Jumlah Transaksi), daftar transaksi di kolom konten, dan **detail transaksi di panel kanan** menggantikan *bottom sheet*.

Alasannya ergonomis: di tablet, *bottom sheet* menutupi daftar yang baru saja ditekan kasir. Panel kanan membiarkan keduanya terlihat, dan kasir bisa membandingkan dua transaksi dengan satu sentuhan.

---

## 8. Batasan

Semua batasan spek induk tetap berlaku. Yang paling mudah dilanggar oleh pekerjaan ini:

1. **Tepat empat dependensi Flutter**: `flutter`, `material_ui`, `provider`, `http`. Tidak ada tambahan.
2. **`package:material_ui/material_ui.dart`**, bukan `package:flutter/material.dart`.
3. **`dart:io` tidak boleh muncul di mana pun** — itu merusak `flutter build web`.
4. Hanya `http.ClientException` dan `TimeoutException` yang ditangkap.
5. Semua teks yang dilihat pengguna berbahasa Indonesia.
6. Uang adalah rupiah bulat, tidak pernah desimal.
7. PHP yang dipakai adalah XAMPP di `C:/xampp/php/php.exe`.
8. **Basis data `ecomm` tidak boleh di-seed ulang tanpa izin** — isinya data seed terverifikasi plus catatan transaksi dari uji jalan. Migrasi baru dijalankan sebagai migrasi, bukan `migrate:fresh`. `ecomm_test` bebas.

---

## 9. Yang berubah di spek induk

Dokumen ini mengubah `2026-11-14-kantin-pos-design.md` pada empat tempat. Perubahannya ditulis langsung di spek induk sebagai bagian dari pekerjaan ini, dengan catatan revisi bertanggal:

1. **§6.2** — layar Keranjang terpisah dihapus; panel pesanan selalu terlihat.
2. **§6.4** — ditambah aturan kedaluwarsa 60 detik dan akibatnya.
3. **§6.5** — detail transaksi pindah dari *bottom sheet* ke panel kanan.
4. **§7** — `Yakult` menjadi `Minuman Yogurt`.

---

## 10. Yang diserahkan ke builder

Hal-hal berikut sengaja tidak diputuskan di sini:

- Bagaimana kerangka tiga kolom disusun sebagai widget, dan di mana batas antara kerangka dan isinya.
- Bagaimana tema dirakit sehingga nilai palet di §7.3 hidup di satu tempat, bukan tersebar.
- Bagaimana hitung mundur diwujudkan di dalam view model, dan bagaimana ia dibersihkan ketika layar ditinggalkan. Satu syarat: penghitung yang tertinggal hidup setelah layar hilang adalah cacat, dan harus ada tes yang membuktikan ia berhenti.
- Bagaimana gambar jaringan menangani keadaan memuat dan gagal muat. Syaratnya: kegagalan memuat foto tidak boleh membuat kartu kosong atau tata letak bergeser.
- Pilihan foto per item, selama aturan §5.2 dipatuhi.
- Urutan pengerjaan dan pemecahan tugas.

---

## 11. Selesai itu artinya apa

1. `flutter analyze` bersih, `flutter test` hijau seluruhnya, `flutter build web` berhasil.
2. `php artisan test` hijau seluruhnya terhadap `ecomm_test`.
3. Kedua puluh dua item punya foto yang benar barangnya, atau diseed tanpa foto secara sengaja — tidak ada foto yang salah barang.
4. `FOTO-SUMBER.md` memuat satu baris untuk setiap foto yang dipakai.
5. Tidak ada merek dagang di nama item maupun di foto.
6. Hitung mundur habis membatalkan transaksi, mempertahankan keranjang, dan dibuktikan oleh tes widget — bukan hanya tes view model. Di cabang ini sudah empat kali tes widget menangkap cacat yang secara struktural tidak mungkin ditangkap tes view model.
7. Tidak ada `RenderFlex overflowed` pada rentang lebar 1024 piksel ke atas.
8. Tidak ada dependensi baru, dan `dart:io` tetap tidak muncul di mana pun.
9. Basis data `ecomm` tidak di-seed ulang.
