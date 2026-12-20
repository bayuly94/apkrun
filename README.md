# ApkRun

<p align="center">
  <img src="Assets/AppIcon.png" alt="ApkRun Logo" width="128" />
</p>

Launcher macOS ringan untuk menjalankan file `.apk` langsung dengan **dobel klik** dari Finder menggunakan Google **Android CLI** (`apksim`).

## Fitur

- **Dobel Klik `.apk`**: Membuka file `.apk` langsung dengan `ANDROID_CLI_APKSIM=1 android apksim -- <file.apk>`.
- **Auto-Install Android CLI**: Jika `android` CLI belum terinstal, `ApkRun` menampilkan dialog konfirmasi dan jendela progress bar untuk mengunduh serta menginstalnya via `curl`.
- **File Picker**: Jika `ApkRun.app` dibuka langsung tanpa file, akan muncul dialog untuk memilih file `.apk`.

## Persyaratan

- macOS dengan **Apple Silicon** (`arm64`)
- **Android CLI** (`android` dengan dukungan `apksim`)

## Build & Instalasi

1. Build aplikasi:
   ```zsh
   ./build.sh
   ```
   Hasil build berada di `build/ApkRun.app`.

2. Salin ke folder `/Applications`:
   ```zsh
   cp -R build/ApkRun.app /Applications/ApkRun.app
   ```

3. Jadikan `ApkRun` sebagai aplikasi default untuk semua file `.apk`:
   - Klik kanan salah satu file `.apk` di Finder → **Get Info** (`Cmd + I`)
   - Pada bagian **Open with**, pilih **ApkRun.app**
   - Klik **Change All...**

## Catatan

- `apksim` adalah fitur eksperimental dari Android CLI. Beberapa fitur aplikasi Android (seperti Google Play Services, kamera, atau rendering gambar/WebView tertentu) mungkin belum didukung penuh.
- Jika `apksim` terasa bermasalah, coba perbarui Android CLI melalui Terminal:
  ```zsh
  android update
  ```

## Screenshot

![ApkRun Screenshot](Assets/screenshot.png)
