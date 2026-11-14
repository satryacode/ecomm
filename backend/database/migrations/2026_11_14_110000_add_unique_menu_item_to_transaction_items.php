<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('transaction_items', function (Blueprint $table) {
            // One row per menu item per transaction: a writer that forgets to merge duplicate lines fails loudly here instead of under-decrementing stock later.
            $table->unique(['transaction_id', 'menu_item_id']);
        });
    }

    public function down(): void
    {
        Schema::table('transaction_items', function (Blueprint $table) {
            $table->dropUnique(['transaction_id', 'menu_item_id']);
        });
    }
};
