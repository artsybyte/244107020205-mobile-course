/// Potong nilai sensitif (token, kunci, ID sesi) sebelum masuk log atau UI.
///
/// Menyisakan [keep] karakter awal supaya log masih bisa dipakai membedakan
/// satu token dengan yang lain, tanpa membocorkan nilai yang bisa dipakai ulang.
/// Nilai utuh tidak pernah dikembalikan, sekalipun panjangnya di bawah [keep].
String redactSecret(String? value, {int keep = 12}) {
  if (value == null || value.isEmpty) return 'belum tersedia';
  if (value.length <= keep) return '*' * value.length;
  return '${value.substring(0, keep)}… (${value.length} karakter)';
}
