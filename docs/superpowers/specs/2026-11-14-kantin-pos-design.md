# Desain: Aplikasi POS Kantin Sekolah (Proyek Ajar Flutter + Laravel)

Tanggal: 2026-11-14
Status: desain, menunggu persetujuan

---

## 1. Maksud dan alasannya

Ini **aplikasi kasir (POS) kantin sekolah**, bukan aplikasi untuk siswa.
Satu orang kasir memegang tablet di meja kantin. Siswa datang, menyebut
pesanannya secara lisan, kasir yang menginput ke aplikasi.

Tapi tujuan sebenarnya bukan menjalankan kantin. **Ini proyek belajar
untuk mahasiswa** — bahan ajar yang menunjukkan arsitektur Flutter MVVM
dan Laravel MVC, dan terutama **cara keduanya berintegrasi**.

Yang paling sering membuat mahasiswa tersandung adalah integrasi
frontend–backend: bagaimana tap di layar Flutter berubah menjadi
request HTTP, sampai ke controller Laravel, jadi baris di MySQL, lalu
kembali lagi sebagai JSON dan muncul di layar. Proyek ini harus membuat
jalur itu bisa ditelusuri baris demi baris oleh mahasiswa tanpa tersesat.

Konsekuensinya: **kejelasan kode lebih penting daripada kelengkapan
fitur.** Setiap keputusan di dokumen ini tunduk pada itu.

---

## 2. Goals

1. Satu alur transaksi utuh yang jalan: login → pilih menu → keranjang →
   bayar (QR) → selesai → stok terpotong → tercatat di riwayat.
2. Lapisan MVVM di Flutter kelihatan jelas dan konsisten, dengan nama
   folder dan kelas yang menyebut perannya sendiri.
3. Lapisan MVC di Laravel standar, tidak dimodifikasi, sesuai bawaan
   framework — supaya cocok dengan dokumentasi resmi yang dibaca
   mahasiswa.
4. Satu request bisa ditelusuri dari tap sampai MySQL dan kembali, dan
   penelusuran itu didokumentasikan di README lengkap dengan diagram alur.
5. Mahasiswa bisa menjalankan proyek ini dari nol di XAMPP dengan
   langkah-langkah di README tanpa menebak.

## 3. Non-goals (di luar lingkup MVP ini)

- **CMS pengelolaan menu.** Diakui perlu, tapi ditunda. Katalog dan stok
  masuk lewat seeder Laravel. Mengisi ulang stok = jalankan ulang seeder
  atau ubah database langsung.
- **Aplikasi/akun untuk siswa.** Siswa tidak memegang aplikasi apa pun.
- **Integrasi QRIS sungguhan.** Tidak ada payment gateway, tidak ada
  callback, tidak ada nominal yang ditanam di QR.
- **Multi-kasir, multi-peran, laporan per-kasir, shift.** Satu akun,
  dipakai bersama.
- **Laporan selain total harian.** Tidak ada grafik, tidak ada ekspor,
  tidak ada menu terlaris.
- **Mode offline / sinkronisasi.** Aplikasi butuh server hidup.
- **Deployment, CI, Docker.** Jalan di localhost XAMPP saja.

## 4. Anti-goals (bikin gagal walaupun fiturnya jalan)

- **Abstraksi rumit.** Ini anti-goal nomor satu, disebut langsung oleh
  pemilik proyek: kalau kodenya pakai abstraksi berlapis, mahasiswa malah
  bingung dan proyeknya gagal sebagai bahan ajar. Hindari interface/
  abstract class yang cuma punya satu implementasi, generic berlapis,
  dependency injection container, code generator, dan pola yang tidak
  bisa dijelaskan dalam satu paragraf.
- **Sihir yang menyembunyikan jalur data.** Apa pun yang membuat
  mahasiswa tidak bisa menjawab "habis ini kodenya ke mana?" dengan
  Ctrl+klik.
- **Fitur menumpuk sampai alur intinya tenggelam.** Kalau sebuah fitur
  tidak mengajarkan sesuatu tentang integrasi FE–BE, dia tidak masuk.
- **Setup yang ribet.** Kalau mahasiswa gagal menjalankannya di jam
  pertama, materinya tidak tersampaikan.

---

## 5. Batasan

- **Backend:** Laravel (MVC standar), MySQL via XAMPP. Sudah terpasang di
  mesin pemilik proyek.
- **Frontend:** Flutter, pola MVVM, `provider` + `ChangeNotifier` untuk
  state, paket `http` biasa untuk jaringan. Dipilih secara sadar karena
  paling sedikit sihirnya sehingga alur datanya terbaca. Bukan Riverpod,
  bukan Bloc, bukan Dio, bukan Retrofit/code-gen.
- **Perangkat sasaran:** tablet.
- **Uang:** Rupiah, bilangan bulat, tanpa sen.
- **Bahasa UI:** Indonesia. Nama kode/variabel: Inggris (konvensi
  framework).

---

## 6. Alur kerja kasir (perilaku yang sudah diputuskan)

### 6.1 Login

Layar login dengan dua kolom dan satu tombol. Satu akun kasir di-seed;
dipakai bersama, tidak ada registrasi, tidak ada lupa password, tidak ada
manajemen user. Login di sini **sekadar gerbang masuk** — bukan untuk
melacak siapa yang melayani transaksi mana.

Nilainya sebagai bahan ajar: inilah tempat mahasiswa pertama kali melihat
request bertemu respons, token disimpan, dan token itu dipakai lagi di
request berikutnya.

### 6.2 Katalog dan pesanan (layar utama)

> Catatan revisi (28 November 2026, mengikuti `2026-11-18-kantin-pos-skin-foto-design.md` §5
> dan §7): versi sebelumnya memilih grid selebar layar tanpa foto menu, bar
> keranjang yang menempel di bawah, dan **halaman keranjang tersendiri**.
> Halaman keranjang itu dihapus: panel pesanan selalu terlihat di samping
> katalog. Bar keranjang ikut hilang, dan kartu menu sekarang berfoto.

Satu layar tiga kolom untuk tablet landscape (acuan 1280×800):

- **Sidebar** (200 px): merek, Katalog, Riwayat, nama kasir, Keluar.
- **Katalog** (sisa lebar): pemilih **Makanan** / **Minuman** (*segmented
  control*), tombol muat ulang, dan grid kartu menu. Jumlah kolom mengikuti
  lebar jendela, empat pada lebar acuan.
- Tiap kartu menampilkan foto, nama, harga, dan **stok sisa**. Stok 5 atau
  kurang diberi warna peringatan. Kartu yang sudah dipesan diberi lencana
  jumlah. Item tanpa foto memakai gambar pengganti.
- **Panel pesanan** (320 px), selalu terlihat: rincian item, pengubah
  jumlah, total, dan tombol **Bayar**. Daftar yang panjang digulir di dalam
  panel; total dan Bayar tetap di tempat.

Selama permintaan Bayar masih berjalan, **pesanan terkunci**: tambah dan
kurang tidak berpengaruh, dan sidebar tidak berpindah ke Riwayat. Pesanan
yang sudah terkirim tidak memuat perubahan susulan, padahal Selesai
mengosongkan seluruh keranjang.

Di bawah lebar 1024 piksel logis, ketiga kolom diganti satu pesan yang
meminta jendela diperbesar. Isi keranjang tidak hilang.

### 6.3 Aturan stok

Stok membatasi secara keras:

- Menu dengan stok 0 **tidak bisa dipilih sama sekali** (kartu tampil
  nonaktif, ditandai "Habis").
- Jumlah di keranjang **tidak bisa melebihi stok tersedia**. Kalau nasi
  goreng sisa 2 dan siswa minta 3, kasir hanya bisa menginput 2. Tombol
  tambah berhenti di angka stok.
- Stok tidak boleh minus. Tidak ada penjualan melebihi stok.

### 6.4 Pembayaran

> Catatan revisi (28 November 2026, mengikuti `2026-11-18-kantin-pos-skin-foto-design.md` §6):
> ditambahkan **kedaluwarsa 60 detik** beserta akibatnya (di bawah), dan
> sebutan "halaman/layar keranjang" diganti menjadi panel pesanan di layar
> utama. Ketiga tombol tidak berubah perilakunya; Selesai kini berada di
> baris sendiri di atas Ubah pesanan dan Batal.

1. Kasir tekan **Bayar** di panel pesanan.
2. Transaksi dibuat di server dengan status **menunggu bayar**.
   **Stok belum dipotong pada tahap ini.**
3. Aplikasi menampilkan layar pembayaran: **gambar QR statis yang sama
   untuk semua transaksi** (dummy, bukan QRIS asli — nominalnya tidak
   ikut di dalam QR), ditemani total yang harus dibayar dalam angka besar
   supaya kasir bisa menyebutkannya ke siswa.
4. Siswa scan dan bayar dengan aplikasi e-wallet-nya sendiri, di luar
   aplikasi ini.
5. **Aplikasi tidak tahu apa pun soal uang yang masuk.** Konfirmasi
   sepenuhnya manual — kasir melihat siswa selesai bayar, lalu menekan
   salah satu dari tiga tombol:
   - **Selesai** → transaksi jadi **berhasil**, **stok tiap menu dipotong
     sesuai jumlah yang dibeli**, keranjang dikosongkan, kembali ke
     katalog.
   - **Ubah pesanan** → transaksi jadi **gagal** (sama seperti Batal, dan
     tetap tercatat), tapi **keranjang TIDAK dikosongkan** dan kasir
     dibawa kembali ke layar pesanan, dengan **stok disegarkan dari
     server** supaya jumlah yang diubah diuji terhadap stok yang benar.
     Menekan Bayar lagi membuat **transaksi baru dengan id baru**. Dipakai
     saat kasir salah input jumlah, atau siswa bilang mau tambah satu
     lagi setelah QR sudah tampil. Keputusan pemilik proyek: tanpa ini,
     satu salah ketik memaksa seluruh pesanan diinput ulang.
   - **Batal** → transaksi jadi **gagal**. **Stok tidak berubah.**
     Transaksi **tetap tercatat di database sebagai gagal** — tidak
     dihapus. Ini keputusan eksplisit pemilik proyek: jejaknya disimpan,
     misalnya untuk ditelusuri kalau ada selisih uang. Dipakai saat saldo
     e-wallet siswa kurang atau dia berubah pikiran. Keranjang
     dikosongkan — meninggalkan layar pembayaran lewat Batal berarti
     penjualan itu selesai.

   **Konsekuensi yang disadari dari Ubah pesanan:** tiap penekanannya
   melahirkan satu baris `gagal`. Kasir yang mengubah pesanan tiga kali
   meninggalkan tiga baris `gagal` dan satu `berhasil`. Jadi `gagal`
   tidak lagi hanya berarti "siswa batal bayar", tapi juga "kasir
   memperbaiki pesanan". Ini harus diingat saat menelusuri selisih uang.
   Keputusan pemilik proyek, diambil sadar: lebih baik jejaknya ramai
   daripada ada perubahan pesanan yang tidak tercatat sama sekali.

**Kedaluwarsa 60 detik.** Halaman pembayaran menampilkan hitung mundur
`MM:SS` dengan bilah kemajuan, mulai saat halaman itu terbuka. Di bawah 15
detik warnanya berubah jadi warna peringatan.

- **Tindakan pertama kasir** (Selesai, Ubah pesanan, atau Batal) mematikan
  jam untuk seterusnya, juga kalau permintaannya gagal. Tanpa ini jam bisa
  membatalkan transaksi yang baru saja dilunasi.
- Jam mencapai nol tanpa ada tombol ditekan: transaksi **dibatalkan**
  (`gagal`), kasir kembali ke layar pesanan dengan **keranjang utuh**, stok
  disegarkan, dan muncul pesan "Waktu pembayaran habis. Pesanan masih
  tersimpan." Bayar lagi membuat transaksi dengan id baru.
- Pembatalan oleh jam **gagal** (server mati, galat 500): aplikasi tetap di
  halaman pembayaran pada 00:00, tombol Selesai dinonaktifkan, dan muncul
  **Coba lagi** untuk mengulang pembatalan. Ubah pesanan dan Batal tetap
  bisa ditekan.
- Jawaban **401** mengakhiri sesi. Jawaban **409** atas pembatalan oleh jam
  atau oleh Coba lagi (transaksi sudah tidak `menunggu bayar`) diperlakukan
  sama seperti pada Ubah pesanan: penjualan ditutup, **keranjang
  dikosongkan**, dan pesan server ditampilkan. Ini termasuk kasus pembatalan
  sebelumnya sudah sampai ke server tapi jawabannya hilang di jalan. (409
  atas **Selesai** lain: muncul dialog dan kasir tetap di halaman
  pembayaran.)

**Akibatnya:** sekarang ada **tiga** hal yang melahirkan baris `gagal` —
Batal, Ubah pesanan, dan waktu habis. Itu harus diingat saat menelusuri
selisih uang.

Siklus status transaksi: `menunggu bayar` → `berhasil` **atau** `gagal`.
Stok hanya berubah pada transisi ke `berhasil`.

**Kalau pemeriksaan stok di server gagal saat "Selesai"** (stok di
database ternyata sudah kurang dari yang dipesan — misalnya ada yang
mengubah database langsung): server menolak, transaksi **tetap
`menunggu bayar`**, stok tidak disentuh. Kasir melihat dialog yang bisa
dibaca orang biasa yang menyebut menu dan stok sebenarnya, dan katalognya
disegarkan. Dari situ kasir bisa menekan **Batal**, atau **Ubah pesanan**
untuk kembali ke layar pesanan dan memperbaiki jumlah — itulah tombol yang
melayani jalur ini. Transaksi tidak pernah dipenuhi sebagian.
Keputusan saya. Dengan satu kasir tunggal jalur ini praktis tidak
terjadi, tapi aturannya harus ada supaya stok tidak mungkin minus — dan
nilai ajarnya bagus: aturan bisnis ditegakkan di backend, validasi di
Flutter cuma kenyamanan.

**Keluar dari layar pembayaran:** **tidak ada tombol kembali dan tidak ada
gestur kembali.** Halaman ini hanya tertutup lewat salah satu jalan ini:

- **Selesai**, **Ubah pesanan**, atau **Batal** yang berhasil di server.
- Pembatalan oleh **hitung mundur** yang habis, atau oleh **Coba lagi**
  sesudahnya, yang berhasil di server.
- Jawaban **401** atas permintaan mana pun dari halaman ini: sesi berakhir
  dan layar login tampil.
- Jawaban **409** atas Ubah pesanan, Batal, pembatalan oleh jam, atau Coba
  lagi: transaksi sudah tidak `menunggu bayar`, jadi penjualan ditutup.

Setiap jalan bertanya ke server lebih dulu, supaya tidak ada baris
`menunggu bayar` yang ditinggalkan tanpa sengaja. Pengecualiannya 401:
server menolak permintaannya, jadi barisnya bisa tertinggal. Layar pesanan
memang masih ada di bawah halaman ini, tapi gestur kembali tidak bisa
mencapainya.

> Catatan revisi: versi pertama spec ini menulis "Batal adalah
> satu-satunya jalan keluar" di paragraf ini, sementara paragraf tentang
> kegagalan stok di atas menulis kasir bisa "kembali ke keranjang untuk
> memperbaiki jumlah". Dua kalimat itu saling bertentangan. Pemilik
> proyek menyelesaikannya ke arah yang kedua, dengan menambah tombol
> **Ubah pesanan**.

Kalau aplikasi mati atau server restart saat layar ini terbuka, baris
`menunggu bayar` itu ditinggal begitu saja — tidak ada pembersihan
terjadwal, dan baris itu tidak tampil di layar mana pun. Keranjang tidak
dipulihkan; kasir mulai dari awal. Keputusan saya: pembersihan pending
adalah mesin yang mengajarkan nol soal integrasi FE–BE.

### 6.5 Riwayat

> Catatan revisi (28 November 2026, mengikuti `2026-11-18-kantin-pos-skin-foto-design.md` §7.6):
> detail transaksi pindah dari *bottom sheet* ke **panel kanan**, supaya
> daftar dan rinciannya terlihat bersamaan. Riwayat kini isi layar utama,
> bukan halaman terpisah.

Dipakai sore hari saat tutup kantin. Tata letak yang dipilih (dari dua
opsi, pemilik proyek memilih opsi A — "biar simpel"):

- Memakai kerangka tiga kolom yang sama dengan §6.2: sidebar tetap, daftar
  di tengah, rincian di panel kanan.
- **Satu tanggal saja**, bukan rentang. Pemilih tanggal di kanan atas dengan
  panah kiri/kanan untuk pindah hari. Setiap kali Riwayat dibuka, tanggalnya
  hari ini.
- **Ringkasan di atas**, dua kotak: total pemasukan hari itu dan jumlah
  transaksi.
- **Daftar transaksi** hari itu di bawah ringkasan.
- Ketuk satu baris → **rinciannya tampil di panel kanan** dan barisnya
  ditandai. Pindah tanggal mengosongkan pilihan.
- Tombol/gestur kembali di Riwayat membawa kasir ke Katalog.
- Daftar **hanya memuat transaksi berhasil.** Yang gagal tersimpan di
  database tapi tidak ditampilkan di layar ini, dan tidak dihitung di
  ringkasan — sehingga angka ringkasan selalu konsisten dengan daftar di
  bawahnya dan tidak bisa salah dibaca.

---

## 7. Data katalog yang di-seed

> Catatan revisi (28 November 2026, mengikuti `2026-11-18-kantin-pos-skin-foto-design.md` §5):
> `Yakult` menjadi **`Minuman Yogurt`** karena Yakult merek dagang. Harga,
> kategori, dan stoknya tetap. Struk lama yang memuatnya ikut menampilkan
> nama baru (diterima, §5.3 dokumen itu). Seeder juga mengisi nama berkas
> foto: 21 item berfoto, Susu Kotak sengaja tanpa foto.

Harga dalam rupiah, bilangan bulat. Daftar ini sudah disetujui sebagai
isi seeder; builder boleh menyesuaikan ejaan/stok kecil-kecilan tapi
jumlah dan sebarannya dipertahankan.

### Makanan

| Nama | Harga | Stok |
|---|---|---|
| Nasi Goreng | 10.000 | 15 |
| Nasi Ayam Geprek | 13.000 | 12 |
| Mie Ayam | 12.000 | 10 |
| Bakso Kuah | 12.000 | 10 |
| Soto Ayam | 11.000 | 8 |
| Batagor | 8.000 | 20 |
| Siomay | 8.000 | 20 |
| Risoles | 5.000 | 25 |
| Lumpia | 5.000 | 25 |
| Roti Bakar | 7.000 | 15 |
| Pisang Goreng | 5.000 | 30 |
| Tahu Isi | 4.000 | 30 |

### Minuman

| Nama | Harga | Stok |
|---|---|---|
| Es Teh Manis | 3.000 | 40 |
| Es Jeruk | 5.000 | 30 |
| Teh Hangat | 3.000 | 25 |
| Es Susu Coklat | 7.000 | 20 |
| Jus Alpukat | 10.000 | 12 |
| Jus Mangga | 10.000 | 12 |
| Air Mineral | 3.000 | 50 |
| Susu Kotak | 6.000 | 24 |
| Kopi Susu | 8.000 | 18 |
| Minuman Yogurt | 4.000 | 30 |

Total 22 menu — cukup untuk mengisi beberapa baris grid di tablet dan
untuk menunjukkan pemisahan tab, tanpa membuat seeder jadi tembok teks.

Selain katalog, seeder juga mengisi **satu akun kasir** (kredensialnya
dicantumkan di README) dan **beberapa transaksi contoh di beberapa
tanggal berbeda**, supaya halaman riwayat dan filter tanggalnya langsung
bisa dicoba tanpa mahasiswa harus menginput transaksi manual dulu.

---

## 8. Bentuk sistemnya

### 8.1 Tata letak repo

Dua proyek berdampingan di satu folder (keputusan saya):

```
ecomm/
  backend/     # proyek Laravel
  mobile/      # proyek Flutter
  README.md    # penjelas arsitektur + langkah setup + diagram alur
  docs/
```

### 8.2 Backend — Laravel MVC standar

Pakai struktur bawaan Laravel tanpa dimodifikasi: `routes/api.php`,
`app/Http/Controllers`, `app/Models`, `app/Http/Requests`,
`app/Http/Resources`, `database/migrations`, `database/seeders`.

Entitas:

- **User** — akun kasir (bawaan Laravel).
- **MenuItem** — nama, kategori (makanan/minuman), harga, stok.
- **Transaction** — status, total, waktu.
- **TransactionItem** — menu, jumlah, harga saat dibeli, subtotal.

Harga disimpan ulang di `TransactionItem` supaya riwayat lama tidak
berubah kalau harga menu diubah. Ini juga bahan ajar yang bagus soal
kenapa jangan selalu join ke tabel master.

Endpoint (bentuk akhirnya ditentukan builder, tapi cakupannya ini):
login, logout, daftar menu, buat transaksi, tandai berhasil, tandai
gagal, ringkasan + daftar transaksi per tanggal.

**Autentikasi: Laravel Sanctum dengan token** (keputusan saya — bawaan
Laravel, tidak perlu paket pihak ketiga, dan tokennya terlihat jelas di
header sehingga mahasiswa bisa melihat mekanismenya).

Pemotongan stok dan pengubahan status dilakukan di dalam satu transaksi
database, dengan stok diperiksa ulang di server saat transaksi ditandai
berhasil — validasi di sisi Flutter adalah kenyamanan, bukan jaminan.
Ini nilai ajar tersendiri: aturan bisnis ditegakkan di backend.

### 8.3 Frontend — Flutter MVVM

Lapisan yang dibuat eksplisit lewat nama folder, hanya empat, tanpa
lapisan tambahan:

- **Model** — kelas data + `fromJson`/`toJson`. Satu-satunya tempat
  bentuk JSON diterjemahkan ke objek Dart.
- **Service** — satu kelas yang bicara HTTP ke Laravel memakai paket
  `http`: menyusun URL, menempelkan token, mengurai respons.
- **ViewModel** — `ChangeNotifier`. Menyimpan state layar, memanggil
  service, menandai loading/error, memanggil `notifyListeners()`.
- **View** — widget. Membaca ViewModel lewat `provider`, menggambar, dan
  memanggil method ViewModel saat ditap. Tidak ada logika bisnis dan
  tidak ada kode HTTP di View.

Satu ViewModel per layar: login, katalog+keranjang, pembayaran, riwayat.

**Alamat server di satu tempat saja** (keputusan saya): satu file
konstanta dengan `baseUrl`, dan README menjelaskan nilai yang dipakai
untuk emulator Android (`10.0.2.2`) versus tablet fisik (IP komputer di
jaringan yang sama). Ini sumber frustrasi nomor satu mahasiswa saat
menyambungkan Flutter ke XAMPP, jadi harus tertulis dan tidak tersebar.

### 8.4 README dan diagram

README adalah bagian deliverable, bukan pelengkap. Isinya:

1. Langkah setup dari nol: XAMPP, buat database, `.env`, `migrate`,
   `db:seed`, `serve`, `flutter pub get`, `flutter run`, dan di mana
   mengubah `baseUrl`.
2. Kredensial akun kasir yang di-seed.
3. Penjelasan lapisan di kedua sisi, dengan peta folder.
4. **Diagram alur satu request utuh** — misalnya "tekan Bayar" —
   menelusuri View → ViewModel → Service → HTTP → route → Controller →
   Model → MySQL, lalu kembali sebagai JSON → Model → ViewModel →
   `notifyListeners()` → View menggambar ulang. Diagram ini jantung nilai
   ajar proyek, jadi dibuat dengan sungguh-sungguh, bukan sketsa
   tempelan.
5. Daftar endpoint beserta contoh request/respons.

---

## 9. Keputusan yang saya ambil sendiri (silakan dikoreksi)

Ini pilihan saya, bukan hal yang kamu setujui — ditandai supaya gampang
dibantah:

1. **Sanctum token** untuk autentikasi.
2. **Tata letak repo** `backend/` + `mobile/` berdampingan.
3. **`baseUrl` di satu file konstanta**, dijelaskan di README.
4. **Harga disalin ke `TransactionItem`** saat transaksi dibuat.
5. **Seeder juga mengisi transaksi contoh di beberapa tanggal**, supaya
   riwayat dan filter tanggalnya bisa langsung dicoba.
6. **Baris riwayat bisa ditap untuk melihat rincian item** transaksi itu.
   Murah dibuat, dan nilai ajarnya bagus: ini contoh JSON bersarang dan
   relasi satu-ke-banyak. Kalau menurutmu ini sudah kebanyakan untuk MVP,
   gampang dicabut.
7. **Katalog tidak punya pencarian.** 22 menu di grid tablet masih enak
   dipindai mata; kotak pencarian cuma menambah kode tanpa menambah
   pelajaran.

## 10. Yang diserahkan ke builder

- Penamaan tabel, kolom, rute, dan kelas selama tetap mengikuti konvensi
  Laravel dan Flutter.
- Bentuk persis payload JSON dan kode status HTTP.
- Pembagian file widget dan penataan tema/warna.
- Cakupan tes: proyek belajar, jadi tes secukupnya untuk menjaga alur
  inti tidak rusak, bukan cakupan penuh.
- Isi persis diagram, selama alurnya utuh dari tap sampai MySQL dan
  kembali.
- Penanganan error yang tampil ke kasir (server mati, koneksi gagal),
  selama pesannya bisa dibaca orang biasa dan tidak berupa stack trace.

---

## 11. Selesai itu artinya apa

> Catatan revisi (28 November 2026): halaman keranjang sudah dihapus
> (§6.2). "Keranjang" pada butir 2 dan 4 berarti pesanan di panel pesanan;
> pada butir 4, kasir kembali ke layar pesanan, bukan ke halaman keranjang.

1. Mahasiswa yang baru clone repo bisa menjalankan keduanya dengan
   mengikuti README, tanpa menebak.
2. Login, pilih menu, keranjang, QR, Selesai — stok di katalog berkurang
   sesuai yang dibeli, dan transaksinya muncul di riwayat hari itu.
3. Batal — transaksi tercatat gagal, stok tidak berubah, tidak muncul di
   daftar riwayat.
4. Ubah pesanan — transaksi lama tercatat gagal, kasir kembali ke
   keranjang dengan pesanan masih utuh, stok sudah disegarkan, dan Bayar
   lagi menghasilkan transaksi dengan id baru.
5. Menu habis tidak bisa dipilih; jumlah tidak bisa melewati stok.
6. Riwayat tanggal tertentu menampilkan total pemasukan dan jumlah
   transaksi yang cocok dengan daftarnya.
7. Diagram di README benar-benar cocok dengan nama file dan kelas di
   kode, sehingga bisa diikuti dengan Ctrl+klik.

---

## 12. Lingkungan mesin dan toolchain

Diperiksa langsung di mesin pemilik proyek pada 2026-11-14:

| Alat | Status |
|---|---|
| XAMPP | Terpasang di `C:\xampp` — PHP 8.2.12, MariaDB 10.4.32 |
| `php` di PATH | 8.4.27, **tanpa ekstensi openssl** — bukan PHP XAMPP |
| Composer | **Dipasang** 2026-11-14 → `C:\Users\53205\bin\composer.phar`, berjalan di atas PHP XAMPP 8.2.12 |
| Flutter / Dart | **Sedang dipasang** → `C:\src\flutter` (3.50.0 stable, Dart 3.14.0) |
| Java (JDK) | Belum ada — dibutuhkan untuk build Android |
| Android SDK / `adb` | Belum ada |
| Git | 2.56.0 |
| Node | 26.13.0 |
| Chrome | Ada |

**Perubahan yang sudah saya lakukan ke mesin:** `extension=zip`
diaktifkan di `C:\xampp\php\php.ini` (baris 962) karena Composer
membutuhkannya. Cadangan asli ada di
`C:\xampp\php\php.ini.bak-claude-20261114`.

**PHP yang dipakai proyek adalah PHP XAMPP (8.2.12), bukan yang di
PATH.** PHP di PATH tidak punya openssl sehingga Composer tidak bisa
jalan di atasnya. README harus menyebut ini terang-terangan — ini jenis
jebakan yang menghabiskan satu jam pertama mahasiswa.

**Laravel 12** (keputusan saya). PHP 8.2.12 memenuhi syaratnya (^8.2).
Konsekuensi yang harus ditulis di README: di Laravel 11/12
`routes/api.php` **belum ada** sampai `php artisan install:api`
dijalankan, dan perintah itu sekaligus yang memasang Sanctum. Jadi
langkah itu masuk daftar setup, bukan diasumsikan.

**Verifikasi berjenjang** (keputusan saya, karena Android SDK butuh JDK +
unduhan beberapa GB):

1. Backend diuji sungguhan lebih dulu — `migrate`, `db:seed`, lalu setiap
   endpoint dipanggil dan diperiksa responsnya.
2. Sisi Flutter diverifikasi jalan di Chrome (`flutter run -d chrome`)
   karena itu membuktikan integrasi FE–BE sungguh jalan tanpa menunggu
   rantai Android. Butuh CORS diizinkan di Laravel.
3. Android (JDK + cmdline-tools + platform-tools) dipasang setelah itu,
   untuk membuktikan `flutter build apk` dan menjalankannya di tablet.

Tata letaknya tetap dirancang untuk tablet. Chrome hanya alat bukti
integrasi, bukan sasaran produk.

---

## 13. Keputusan lanjutan hasil review (semuanya keputusan saya)

Dokumen ini sudah dibaca satu reviewer yang berperan sebagai tukang yang
disuruh membangun tanpa bisa bertanya. Dari sembilan pertanyaannya, satu
dijawab langsung oleh pemilik proyek (toolchain — lihat §12), sisanya
saya putuskan karena tidak mengubah apa yang dibangun. Semua tercatat di
sini supaya gampang dibantah:

1. **Zona waktu.** `APP_TIMEZONE=Asia/Jakarta` di Laravel; Flutter
   mengirim tanggal sebagai `YYYY-MM-DD` dan server membandingkannya
   dengan tanggal lokal. Tanpa ini Laravel memakai UTC dan setiap
   transaksi setelah jam 17:00 WIB jatuh ke tanggal berikutnya — tepat
   merusak momen tutup kantin yang jadi alasan layar riwayat ada.
2. **Tanggal transaksi contoh relatif terhadap saat seeder dijalankan**
   (hari ini, kemarin, −2, −3), bukan tanggal tetap. Kalau tetap, riwayat
   akan kosong di tampilan default "hari ini" untuk setiap mahasiswa yang
   menjalankan seeder di hari lain — kebalikan dari maksudnya.
3. **Angka stok di §7 adalah stok saat ini**, dan transaksi contoh adalah
   catatan historis yang tidak ikut memotong stok lagi. README menyebut
   ini supaya mahasiswa tidak mencari-cari ketidakcocokan yang bukan bug.
4. **Gambar QR: placeholder yang dibuat sendiri**, dibundel sebagai aset
   Flutter, dan README memuat langkah "ganti berkas ini" kalau nanti mau
   pakai QRIS kantin yang asli. Saya tidak bisa mengarang QRIS sungguhan,
   dan kamu sendiri menyebutnya dummy.
5. **Repo git.** `git init` di `D:\Projects\ecomm`, nama folder `ecomm`
   dipertahankan (nama itu pilihanmu). Yang dikomit: `.env.example`,
   lockfile. Yang diabaikan: `.env`, `vendor/`, `build/`,
   `.superpowers/`. Belum ada remote, jadi README menulis "setup", bukan
   "clone" — kalau nanti mau dipush ke tempat yang bisa diakses
   mahasiswa, bilang saja.
6. **Tanpa foto menu** (lihat §6.2). **Dicabut 28 November 2026:** kartu
   menu sekarang berfoto, mengikuti
   `2026-11-18-kantin-pos-skin-foto-design.md` §5.
7. **Aturan stok gagal di server dan jalan keluar layar pembayaran**
   (lihat §6.4).
8. **Kolom kategori sebagai enum**, bukan tabel terpisah — dua nilai yang
   tidak akan bertambah, dan tabel referensi cuma menambah satu relasi
   untuk dijelaskan tanpa pelajaran tambahan.
