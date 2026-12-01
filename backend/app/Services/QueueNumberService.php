<?php

namespace App\Services;

use Carbon\CarbonInterface;
use Illuminate\Support\Facades\DB;

/**
 * Nomor antrean harian. Mulai dari 1 setiap tanggal (tanggal slot), tidak dipakai ulang walau pesanan dibatalkan.
 * Harus dipanggil di dalam DB::transaction: bila transaksi gagal, kenaikan nomor ikut dibatalkan (tidak ada nomor bolong).
 */
class QueueNumberService
{
    public static function next(CarbonInterface $slot): int
    {
        $date = $slot->toDateString();
        $row = fn () => DB::table('queue_counters')->where('queue_date', $date);

        // Kunci baris tanggal ini. Bila belum ada (pesanan pertama hari itu), buat lalu kunci.
        if (! $row()->lockForUpdate()->first()) {
            DB::table('queue_counters')->insertOrIgnore(['queue_date' => $date, 'last_no' => 0]);
            $row()->lockForUpdate()->first();
        }

        $row()->increment('last_no');

        return (int) $row()->value('last_no');
    }
}
