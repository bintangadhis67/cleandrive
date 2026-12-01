<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Nomor antrean harian: mulai dari 1 setiap hari (berdasarkan tanggal slot), tetap per pesanan.
 * Pembelian Toko tidak diberi nomor (queue_no dan queue_date = NULL).
 * Tabel queue_counters menyimpan nomor terakhir per tanggal, supaya dua pesanan bersamaan tidak mendapat nomor sama.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('queue_counters', function (Blueprint $table) {
            $table->date('queue_date')->primary();
            $table->unsignedInteger('last_no')->default(0);
        });

        Schema::table('bookings', function (Blueprint $table) {
            $table->date('queue_date')->nullable()->after('est_finish');
            $table->unsignedInteger('queue_no')->nullable()->after('queue_date');
        });

        // ---- isi nomor untuk pesanan yang sudah ada (urut tanggal slot, lalu id) ----
        $shop = DB::table('wash_packages')->where('kind', 'shop')->pluck('name')->all();
        $rows = DB::table('bookings')
            ->when($shop, fn ($q) => $q->whereNotIn('package', $shop))
            ->orderBy('slot')
            ->orderBy('id')
            ->get(['id', 'slot']);

        $last = [];
        foreach ($rows as $r) {
            $date = substr((string) $r->slot, 0, 10);
            $last[$date] = ($last[$date] ?? 0) + 1;
            DB::table('bookings')->where('id', $r->id)->update(['queue_date' => $date, 'queue_no' => $last[$date]]);
        }
        foreach ($last as $date => $no) {
            DB::table('queue_counters')->insert(['queue_date' => $date, 'last_no' => $no]);
        }

        // Pengaman: tidak boleh ada nomor kembar pada tanggal yang sama (NULL boleh banyak).
        Schema::table('bookings', function (Blueprint $table) {
            $table->unique(['queue_date', 'queue_no'], 'bookings_queue_unique');
        });
    }

    public function down(): void
    {
        Schema::table('bookings', function (Blueprint $table) {
            $table->dropUnique('bookings_queue_unique');
            $table->dropColumn(['queue_date', 'queue_no']);
        });
        Schema::dropIfExists('queue_counters');
    }
};
