import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../core/app_state.dart';
import '../../../data/repository.dart';
import '../../../models/models.dart';

// ---------------------------------------------------------------------------
// FORMAT ANGKA (gaya Indonesia: titik ribuan, koma desimal)
// ---------------------------------------------------------------------------
final _nf = NumberFormat.decimalPattern('id_ID');

String fmtNum(num n) => _nf.format(n);

String fmtPct(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

/// Label sumbu grafik: 15 jt, 250 rb, 0.
String fmtAxis(double v) {
  String t(double x) => x.toStringAsFixed(x == x.roundToDouble() ? 0 : 1).replaceAll('.', ',');
  if (v >= 1e6) return '${t(v / 1e6)} jt';
  if (v >= 1e3) return '${t(v / 1e3)} rb';
  return v.round().toString();
}

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Tanggal yang dipilih di header admin (dipakai "Antrean Hari Ini").
final ValueNotifier<DateTime> adminDate = ValueNotifier<DateTime>(dayOf(DateTime.now()));

// ---------------------------------------------------------------------------
// TREN MINGGUAN: 7 hari terakhir dibanding 7 hari sebelumnya
// ---------------------------------------------------------------------------
class Trend {
  final bool up;
  final String text;
  const Trend(this.up, this.text);
}

Trend? weeklyTrend(Iterable<Booking> list, num Function(Booking) value, {Iterable<AdminMemberTx> member = const []}) {
  final today = dayOf(DateTime.now());
  final startThis = today.subtract(const Duration(days: 6));
  final startPrev = today.subtract(const Duration(days: 13));
  final end = today.add(const Duration(days: 1));
  num now = 0, prev = 0;
  for (final b in list) {
    if (!b.slot.isBefore(startThis) && b.slot.isBefore(end)) {
      now += value(b);
    } else if (!b.slot.isBefore(startPrev) && b.slot.isBefore(startThis)) {
      prev += value(b);
    }
  }
  for (final m in member) {
    final d = m.tx.createdAt;
    final v = m.tx.refund ? -m.tx.amount : m.tx.amount;
    if (!d.isBefore(startThis) && d.isBefore(end)) {
      now += v;
    } else if (!d.isBefore(startPrev) && d.isBefore(startThis)) {
      prev += v;
    }
  }
  if (now == 0 && prev == 0) return null;
  if (prev <= 0) return const Trend(true, 'Baru minggu ini');
  final pct = (now - prev) / prev * 100;
  return Trend(pct >= 0, '${fmtPct(pct.abs())}% dari minggu lalu');
}

// ---------------------------------------------------------------------------
// PENDAPATAN PER BULAN (pesanan selesai dan lunas, sama dengan definisi Ringkasan lama)
// ---------------------------------------------------------------------------
class MonthRevenue {
  final DateTime month;
  final int amount;
  const MonthRevenue(this.month, this.amount);
}

/// Kategori pendapatan: layanan cuci (termasuk Detailing), jasa ganti oli, pembelian Toko, dan Membership.
enum RevenueCat { all, wash, oil, shop, member }

extension RevenueCatLabel on RevenueCat {
  String get label {
    switch (this) {
      case RevenueCat.all:
        return 'Semua';
      case RevenueCat.wash:
        return 'Cuci';
      case RevenueCat.oil:
        return 'Ganti Oli';
      case RevenueCat.shop:
        return 'Toko';
      case RevenueCat.member:
        return 'Membership';
    }
  }
}

/// Kunci bulan 'YYYY-MM', sama dengan format yang dikirim backend untuk pendapatan membership.
String monthKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

/// Apakah pesanan termasuk kategori yang dipilih. Pembelian Toko dikenali dari jenis paketnya, bukan dari nama.
bool inRevenueCat(Booking b, RevenueCat cat) {
  switch (cat) {
    case RevenueCat.all:
      return true;
    case RevenueCat.wash:
      return !b.pack.isOil && !b.pack.isShop;
    case RevenueCat.oil:
      return b.pack.isOil;
    case RevenueCat.shop:
      return b.pack.isShop;
    case RevenueCat.member:
      return false; // membership bukan pesanan, datang dari transaksi membership
  }
}

/// [member] = pendapatan membership bersih per bulan ('YYYY-MM' -> Rp), dari AdminOverview.memberMonths.
List<MonthRevenue> monthlyRevenue(Iterable<Booking> list, int months, {RevenueCat cat = RevenueCat.all, Map<String, int> member = const {}}) {
  final now = DateTime.now();
  final out = <MonthRevenue>[];
  for (var i = months - 1; i >= 0; i--) {
    final m = DateTime(now.year, now.month - i, 1);
    var sum = list
        .where((b) => !b.cancelled && b.status >= 3 && b.paid && inRevenueCat(b, cat) && b.slot.year == m.year && b.slot.month == m.month)
        .fold<int>(0, (s, b) => s + b.total);
    if (cat == RevenueCat.all || cat == RevenueCat.member) sum += member[monthKey(m)] ?? 0;
    out.add(MonthRevenue(m, sum));
  }
  return out;
}

// ---------------------------------------------------------------------------
// PEMUAT DATA ADMIN
// Pesanan memakai app.bookings (sudah ada). Ringkasan, ulasan, dan data lintas pelanggan dimuat di sini
// dan diperbarui otomatis tiap 8 detik selama panel admin terbuka.
// ---------------------------------------------------------------------------
class AdminData extends ChangeNotifier {
  AdminSummary? summary;
  AdminOverview? overview;
  List<Booking> reviews = const [];
  bool loaded = false;
  String? error;

  Timer? _timer;
  int _users = 0;
  bool _busy = false;

  void attach() {
    if (_users++ == 0) {
      load();
      _timer = Timer.periodic(const Duration(seconds: 20), (_) => load());
    }
  }

  void detach() {
    if (--_users <= 0) {
      _users = 0;
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> load() async {
    if (_busy) return;
    _busy = true;
    try {
      await Future.wait([
        app.refreshAll(),
        app.summary().then((v) => summary = v),
        app.repo.adminOverview().then((v) => overview = v),
        app.allReviews().then((v) => reviews = v),
      ]);
      error = null;
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Gagal memuat data. Tarik layar atau tekan Coba Lagi.';
    }
    _busy = false;
    loaded = true;
    notifyListeners();
  }
}

final AdminData adminData = AdminData();
