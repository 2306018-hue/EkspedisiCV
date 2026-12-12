# 05 — BUKU PANDUAN PENGGUNA (BOS & KRU CV MADI JAYA)

> **Catatan Penting Sebelum Memulai**:
> - Semua transaksi di jalan tetap tersimpan aman di dalam HP walaupun sinyal internet hilang.
> - Perhatikan garis status di **paling atas layar**:
>   - Pastikan tertulis **`HP Utama`**. Jika tertulis **`Mode Lihat`**, tombol simpan/jual sengaja dikunci agar dua HP tidak mencatat nota yang sama secara bersamaan.
>   - Jika butuh layar lebih luas saat melihat daftar stok atau memeriksa nota, tekan ikon sembunyikan menu di baris status paling atas. Untuk memunculkannya kembali, tekan tombol kapsul **`Tampilkan Menu`** di pojok kanan bawah.

---

## BAGIAN 1 — PANDUAN UNTUK BOS (PENGELOLA)

### 1. Masuk ke Aplikasi
1. Buka aplikasi **CV MADI JAYA**.
2. Ketik nama pengguna **`bos`** dan kata sandinya, lalu tekan tombol **`Masuk`**.
3. Jika sinyal terhubung ke kantor saat masuk, daftar produk, gudang, armada, dan toko langsung disinkronkan ke HP Anda.

---

### 2. Mengatur Data Master (Tab `Lainnya` -> `Data Master (Khusus Bos)`)
Lakukan ini di awal atau kapan saja ada barang/mobil/gudang baru:
1. **Gudang Pemasok**: Tambah atau ubah nama pabrik/gudang, alamat, kontak, dan status aktif/nonaktif. Di daftar gudang juga terlihat jika masih ada saldo kewajiban/tunggakan ke gudang tersebut.
2. **Produk Snack**:
   - *(Opsional)* Tekan **`Pilih Foto`** untuk memotret atau memilih gambar kemasan snack (atau **`Hapus Foto`** bila ingin mengosongkan) — foto membantu Kru menawarkan produk langsung ke pemilik warung dan tetap tampil walau sedang tanpa sinyal.
   - Pilih **Gudang Asal** produk.
   - Isi **Isi per Bal** (dan **Isi per Dus** jika produk dijual dalam satuan Dus).
   - Isi **Harga Modal per Pak** dan **Harga Jual per Pak**. Saat mengetik, langsung muncul perkiraan harga `1 Bal`. Jika harga jual lebih rendah dari modal, muncul kotak peringatan kuning agar tidak salah ketik.
3. **Kategori BS**: Atur jenis kerusakan (misal *Remuk / Hancur*, *Kedaluwarsa*, *Kemasan Bocor*), pilih gudang tujuan pengembaliannya, dan isi **Nilai Potongan BS per Pak** (tidak boleh negatif).
4. **Armada Mobil**: Daftarkan mobil konvoi beserta **Tipe Kendaraan** (misal *Blind Van / Box*, *Pick-up L300*, *Carry Box*), kode mobil, dan nomor polisi (sistem menolak kode atau plat ganda).
5. **Harga Khusus Toko**: Buka Tab **`Transaksi` -> `Daftar Toko`**, pilih nama toko, lalu geser ke sub-tab **`Harga Khusus`** untuk menetapkan harga spesial per Pak bagi toko langganan tersebut.

---

### 3. Membuat & Memulai Perjalanan Konvoi (Tab `Beranda`)
1. Di **Beranda**, tekan **`Buat Perjalanan Baru`**.
2. **Pilih Armada yang Berangkat**: Pilih jumlah/daftar mobil yang ikut hari ini (`Membawa X Mobil`). Jika ada mobil yang kemarin masih membawa sisa muatan bagus, lencana **`Sisa X Pak`** akan muncul sebagai pengingat.
3. **Atur Urutan Potong Mobil**: Susun urutan **Prioritas 1, 2, 3**. Saat Kru menjual barang di toko, stok mobil Prioritas 1 akan dipotong lebih dulu sebelum lanjut ke Prioritas 2.
4. *(Opsional)* Isi **Uang Jalan** jika konvoi membawa uang kas awal, lalu simpan. Status berubah menjadi **`Persiapan`**.
   - Sisa stok bagus dari trip sebelumnya otomatis masuk menjadi **Stok Sisa Kemarin** di mobil masing-masing (barang BS tidak pernah ikut masuk).
5. Selama masih **`Persiapan`**, Anda bisa memakai **Checklist Persiapan** di Beranda untuk mengecek sisa stok kemarin, mengubah daftar/prioritas mobil, atau berbelanja di gudang.
6. Sebelum mobil berangkat ke toko, tekan **`Mulai Perjalanan`**. Status berubah menjadi **`Trip Aktif`** dan HP Anda resmi terkunci sebagai **HP Utama Pencatat**.

---

### 4. Mencatat Pembelian Gudang (Manual & Pindai Nota OCR)
Bisa dibuka dari **Checklist Persiapan** di Beranda, tombol **`+ Beli`** di Tab Stok, tombol tengah **`Scan`** (saat masih fase Persiapan), atau Tab **`Lainnya` -> `Pembelian Gudang (Manual / OCR)`**.

#### A. Pengecekan Tunggakan Gudang
Begitu Anda memilih gudang pemasok, jika masih ada tagihan/kewajiban belum selesai di gudang tersebut, layar memunculkan peringatan. Selesaikan dahulu atau isi konfirmasi alasan lanjut sebelum menyimpan pembelian baru.

#### B. Cara Input Manual (Bisa Dipakai Tanpa Sinyal)
1. Masukkan nomor nota & pilih gudang.
2. Tambah daftar barang (jumlah dalam `Bal`/`Dus` + `Pak`, harga beli per Pak, serta pilih **Mobil Tujuan** yang tersedia pada perjalanan ini).
3. *(Opsional)* Jika sekalian menebus BS ke gudang tersebut, aktifkan bagian **Penebusan BS**, isi nilai potongan BS awal vs nilai kredit aktual yang disetujui gudang.
4. Tekan **`Simpan Pembelian Gudang`**. Stok langsung masuk ke mobil tujuan dan modal rata-rata (`HPP`) otomatis dihitung ulang.

#### C. Cara Pindai Nota OCR (Bantuan Foto + Verifikasi Warna)
1. Tekan **`Pindai Nota (OCR)`**, lalu ambil foto nota gudang (atau pilih contoh nota jika sedang uji coba di Chrome).
2. Aplikasi memecah nota menjadi kartu-kartu baris berwarna:
   - **Garis Hijau**: Nama barang cocok tinggi — periksa sebentar lalu lanjut.
   - **Garis Kuning**: Nama barang mirip — periksa dan pastikan pilihan produk sudah tepat.
   - **Garis Merah**: Belum cocok — ketuk kartu untuk memilih produk yang benar secara manual, atau tekan ikon **Hapus Baris** jika baris tersebut bukan barang (misal tulisan *Ongkir* atau *Terima Kasih*).
3. Gunakan bar **`Alokasi Cepat`** bila waktu mepet:
   - **`Semua ke P1`**: Memasukkan seluruh barang ke Mobil Prioritas 1 dalam 1 ketukan.
   - **`Bagi Rata ke Semua Mobil`**: Membagi jumlah tiap baris ke semua mobil aktif secara proporsional.
4. **Aturan Sinyal OCR**:
   - Garis warna pada hasil pindai diringkas di bagian atas (`X Hijau • Y Kuning • Z Merah`) agar langsung terlihat baris mana yang perlu dicek.
   - Jika HP **Online**, tekan **`Finalisasi & Masuk Stok`**, lalu konfirmasi ringkasan nota (foto nota diarsipkan ke server, kamus alias gudang otomatis belajar singkatan yang Anda betulkan).
   - Jika HP sedang **Offline**, tekan **`Simpan sebagai Draf OCR`** agar pekerjaan Anda tidak hilang dan bisa diselesaikan begitu dapat sinyal (atau gunakan Input Manual).
5. Untuk melihat atau merapikan daftar singkatan gudang, buka Tab **`Lainnya` -> `Kamus Alias & Evaluasi OCR`**.

---

### 5. Memvalidasi Transfer Bank (Tab `Transaksi` -> `Transfer`)
1. Masuk ke sub-tab **`Transfer`** untuk melihat pembayaran transfer dari toko yang berstatus *Menunggu*.
2. Cocokkan nominal dengan mutasi rekening bank Anda, lalu pilih **`Setujui`** atau **`Tolak`** (wajib isi alasan jika menolak).
3. **Jika Terjadi Bentrok Pembayaran**: Bila nota yang sama ternyata sudah terlanjur dibayar tunai oleh Kru di jalan sehingga total bayar kelebihan, aplikasi **tidak menghapus uang tunai nyata**, melainkan meminta Anda memilih kelebihan bayar tersebut untuk:
   - Dijadikan **Deposit Toko**, ATAU
   - Dicatat sebagai **Pengembalian Dana Tunai (Refund)** dengan mengisi alasan wajib.

---

### 6. Rekonsiliasi, Hitung Laba, Komisi & Tutup Trip
Saat semua mobil kembali dan penjualan hari ini selesai:
1. Tekan **`Rekonsiliasi & Tutup Trip`** di Beranda atau Tab **`Lainnya`**.
2. Periksa 3 laporan utama:
   - **Kas Wajib Setor**: Uang tunai bersih yang wajib Anda terima dari Kru (`Uang Jalan + Tunai Nota Baru + Pelunasan Tunai Hutang Lama - Biaya Jalan`). Transfer bank dan potongan BS tidak masuk angka kas tunai ini.
   - **Laba & Komisi**: Lihat omzet kotor, total modal/HPP, biaya jalan, selisih penebusan BS gudang, lalu masukkan nominal **Komisi Kru** (komisi ini dibayar Bos di luar uang kas mobil dan otomatis memotong laba bersih).
   - **Rekap BS per Gudang**: Lihat daftar barang BS bawaan pulang yang sudah dikelompokkan berdasarkan gudang asalnya untuk ditebus pada perjalanan berikutnya.
3. *(Opsional)* Isi catatan jika ada selisih fisik kas atau stok.
4. Tekan **`Tutup & Kunci Perjalanan`**. Setelah ditutup, perjalanan terkunci permanen (`Closed`) dan dapat dilihat kembali kapan saja di daftar **Riwayat Trip Tertutup**. *(Jika suatu hari ada toko melunasi nota dari trip lama ini, pelunasannya masuk ke perjalanan yang aktif saat pelunasan diterima tanpa mengubah angka setoran trip lama).*

---

### 7. Ekspor PDF, Ganti HP Utama & Cadangan Data
- **Pusat Ekspor PDF**: Buka lewat tombol ekspor PDF di Tab **`Transaksi`** atau **`Rekonsiliasi`**. Pilih cetak/unduh **Semua Nota Toko**, **Pilih Nota Toko Tertentu**, atau **Rekap Muat Barang Gudang**. Anda juga dapat mengunduh PDF satuan dari layar **Detail Nota** maupun **Detail Nota Gudang**.
- **Ganti HP Utama**: Buka Tab **`Lainnya` -> `Status Kirim & HP Utama`**. Sebelum memindahkan HP Utama ke perangkat lain, tekan **`Kirim Sekarang`** terlebih dahulu agar tidak ada catatan offline yang tertinggal di HP lama.
- **Cadangkan & Pulihkan Data**: Buka Tab **`Lainnya` -> `Cadangkan & Pulihkan Data`** untuk mengekspor salinan lengkap data ke format teks/file cadangan (simpan file cadangan di luar HP tersebut, misal ke Google Drive atau laptop), serta memulihkannya bila ganti perangkat.

---

## BAGIAN 2 — PANDUAN UNTUK KRU (LAPANGAN)

### 1. Masuk & Mengecek Persiapan Pagi Hari
1. Masuk menggunakan akun **`kru`**.
2. Pastikan di baris atas tertulis **`Trip Aktif • X Mobil`** dan status perangkat adalah **`HP Utama`**.
3. Buka Tab **`Stok` -> `Stok Normal`** untuk melihat daftar barang di masing-masing mobil beserta harga jualnya (gunakan pencarian atau filter `Mobil 1`, `Mobil 2`, dst.). Ketuk **foto produk** pada kartu barang untuk membuka pratinjau besar (**Mode Penawaran Toko**) saat menunjukkan produk ke pemilik warung — harga modal tetap aman tersembunyi.

---

### 2. Melayani Toko dengan Tombol Tengah `📷 Scan` (4 Langkah)
Setiap tiba di warung/toko, tekan tombol bulat **`📷 Scan`** di tengah menu bawah (atau tombol **`Layani Toko Ini`** di halaman Detail Toko):

1. **Langkah 1 — Pilih & Cek Kondisi Toko**:
   - Di Android, kamera langsung terbuka untuk memindai **Kartu QR Toko** (tersedia tombol senter dan tombol pilih daftar toko); di Chrome Web Preview, muncul pemilih QR toko.
   - Anda juga bisa mengetuk kotak langkah di bagian atas (`1. Toko`, `2. Barang`, `3. Retur BS`, `4. Bayar`) yang sudah bertanda centang apabila ingin mundur cepat meninjau pilihan sebelumnya.
   - Jika QR rusak/lupa, pilih **Ketik Kode Toko** lalu pilih atau tulis **Alasan** (*Stiker QR Rusak*, *Tidak Ada QR*, dll.).
   - Jika menemukan warung baru di rute, tekan **`+ Toko Baru Cepat`** untuk langsung mendaftarkannya.
   - **Cek Peringatan Tunggakan**: Jika muncul blokir merah bertuliskan toko punya hutang jatuh tempo, nota belanja baru terkunci — arahkan toko untuk membayar hutang dulu atau hubungi Bos.
   - Pilih mode kunjungan:
     - **`Belanja Baru`** (bisa sekaligus potongan BS dan bayar),
     - **`Bayar Piutang Saja`** (toko hanya membayar nota lama), atau
     - **`Retur BS Saja`** (toko hanya mengembalikan barang rusak).

2. **Langkah 2 — Pilih Barang (Keranjang)**:
   - Setiap kartu barang dilengkapi **foto kemasan kecil** di sebelah kiri agar tidak salah memilih varian. Gunakan tombol **`+`** / **`-`** atau ganti satuan **`Bal`** / **`Pak`**.
   - Untuk pembelian partai besar, **ketuk angka jumlah barangnya** agar bisa mengetik angka Bal dan Pak secara langsung.
   - Harga khusus toko (bila ada) otomatis tampil dengan lencana **`Harga Khusus`**. Sistem otomatis mencegah pesanan jika melebihi total stok seluruh mobil konvoi.
   - Tekan **`Lanjut ke Retur BS`**.

3. **Langkah 3 — Catat Barang Rusak / BS *(Jika Ada)***:
   - Jika toko tidak mengembalikan BS, langsung tekan **`Lewati / Tanpa BS`**.
   - Jika ada retur, pilih **Kategori BS** (misal *Remuk* atau *Kedaluwarsa*), jumlah `Pak`, dan gudang/produk asalnya. Potongan BS otomatis mengurangi total belanja (jika nilai retur lebih besar dari belanja, sisanya otomatis disimpan aman untuk nota toko berikutnya).

4. **Langkah 4 — Pembayaran & Nota**:
   - Pilih cara bayar:
     - **`Tunai`**: Pakai tombol cepat **`Uang Pas`**, **`Rp50.000`**, atau **`Rp100.000`**, lalu cek uang kembalian. Jika dibayar sebagian, pilih **Tanggal Jatuh Tempo** untuk sisanya.
     - **`Transfer Bank`**: Pilih jika toko membayar transfer (akan dicek Bos nanti; tidak menambah uang tunai di laci mobil Anda).
     - **`Piutang (Tempo)`**: Pilih jika toko bayar nanti beserta **Tanggal Jatuh Tempo**.
   - Tekan **`Simpan & Terbitkan Nota`**.
   - Di layar Nota Selesai:
     - Tekan **`Cetak Printer Termal`** untuk mencetak struk kertas lewat printer Bluetooth `58 mm` / `80 mm` terpasang di HP Android (atau dialog simulasi di Chrome Web).
     - Jika printer Bluetooth bermasalah/kertas habis, tekan **`Bagikan Nota (WA / Salin Teks)`** untuk mengirim struk rapi ke WhatsApp pemilik toko, atau tekan **`Unduh PDF`**.
     - Mencetak ulang nota dari riwayat **tidak** akan membuat tagihan atau memotong stok kedua kali.

---

### 3. Mengoreksi Nota yang Salah (*Revisi Nota*)
Jika pemilik toko membatalkan atau mengubah jumlah barang tak lama setelah nota terbit (selama perjalanan masih **`Aktif`**):
1. Buka Tab **`Transaksi` -> `Riwayat Nota`**, ketuk nota yang dimaksud.
2. Tekan **`Revisi Nota`**.
3. Ubah jumlah barang sesuai kesepakatan baru, lalu **isi Alasan Revisi** dengan jelas (misal: *Toko mengurangi pesanan* atau *Salah hitung Bal*).
4. Simpan. Stok mobil otomatis dikembalikan/disesuaikan sesuai mobil asalnya.

---

### 4. Menerima Pelunasan Hutang Lama (Tab `Transaksi` -> `Tagihan`)
1. Buka sub-tab **`Tagihan`**. Tagihan yang paling dekat atau sudah lewat jatuh tempo tampil di paling atas dengan lencana kuning/merah.
2. Ketuk **`Bayar`** pada nota toko tersebut (atau dari halaman `Detail Toko -> Hutang`), pilih **`Tunai`** atau **`Transfer Bank`**, tekan **`Bayar Lunas`** atau ketik nominalnya, lalu simpan.

---

### 5. Pindah Barang Antar-Mobil, Biaya Jalan & Barang Rusak di Mobil
Ketiganya bisa dibuka langsung lewat **3 pintasan cepat di Beranda** saat trip aktif:
- **Pindah Mobil** *(juga ada di Tab `Stok` -> `Pindah Mobil`)*: Pilih Mobil Asal -> Mobil Tujuan -> Produk -> isi jumlah (atau tekan tombol cepat **`Pindah Semua`**) -> Simpan. Anda tidak bisa memindahkan lebih dari sisa stok mobil asal.
- **Biaya Jalan** *(juga ada di Tab `Lainnya` -> `Buku Kas & Biaya Jalan`)*: Pilih kategori (**Bensin**, **Tol**, **Makan**, **Parkir**, **Lainnya**), ketik nominal dan catatan, lalu simpan.
- **Rusak di Mobil**: Jika ada barang penyok/pecah/susut di dalam bak mobil selama perjalanan, pilih Mobil -> Produk -> jumlah -> wajib tulis **Alasan**, lalu simpan.

---

### 6. Menghadapi Sinyal Hilang & Pengiriman Data
1. Tetap teruskan melayani toko seperti biasa walaupun di layar atas tertulis **`Menunggu Sinyal`**.
2. Saat sudah sampai di area bersinyal, buka Tab **`Lainnya` -> `Status Kirim & HP Utama`** lalu tekan **`Kirim Sekarang`**. Semua antrean transaksi terkirim rapi ke kantor tanpa risiko nota ganda.
