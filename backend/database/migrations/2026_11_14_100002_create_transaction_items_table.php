<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('transaction_items', function (Blueprint $table) {
            $table->id();
            $table->foreignId('transaction_id')->constrained()->cascadeOnDelete();
            // A menu item that has been sold must not be deletable out from under a receipt.
            $table->foreignId('menu_item_id')->constrained()->restrictOnDelete();
            $table->unsignedInteger('quantity');
            // price is copied from the menu at purchase time so old receipts never change when the menu price does.
            $table->unsignedInteger('price');
            $table->unsignedInteger('subtotal');
            $table->timestamps();
            // One row per menu item per transaction: a writer that forgets to merge duplicate lines fails loudly here instead of under-decrementing stock later.
            $table->unique(['transaction_id', 'menu_item_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('transaction_items');
    }
};
