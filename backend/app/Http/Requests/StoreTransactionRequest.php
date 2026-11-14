<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class StoreTransactionRequest extends FormRequest
{
    public function authorize(): bool
    {
        // Being logged in is enough; the auth:sanctum middleware on the route already checked that.
        return true;
    }

    /**
     * Shape only: is the cart well formed? Whether there is enough stock is
     * checked in TransactionController, because it needs the merged quantities.
     */
    public function rules(): array
    {
        return [
            'items' => ['required', 'array', 'min:1'],
            'items.*.menu_item_id' => ['required', 'integer', 'exists:menu_items,id'],
            'items.*.quantity' => ['required', 'integer', 'min:1'],
        ];
    }

    public function messages(): array
    {
        return [
            'items.required' => 'Keranjang tidak boleh kosong.',
            'items.array' => 'Keranjang harus berupa daftar item.',
            'items.min' => 'Keranjang tidak boleh kosong.',
            'items.*.menu_item_id.required' => 'Menu wajib dipilih.',
            'items.*.menu_item_id.integer' => 'Menu tidak valid.',
            'items.*.menu_item_id.exists' => 'Menu tidak ditemukan.',
            'items.*.quantity.required' => 'Jumlah wajib diisi.',
            'items.*.quantity.integer' => 'Jumlah harus berupa angka bulat.',
            'items.*.quantity.min' => 'Jumlah minimal 1.',
        ];
    }
}
