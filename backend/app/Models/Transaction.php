<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Transaction extends Model
{
    public const STATUS_PENDING = 'pending';
    public const STATUS_PAID = 'paid';
    public const STATUS_FAILED = 'failed';

    protected $fillable = ['status', 'total', 'paid_at'];

    // The database default is 'pending'; mirrored here so a new model reports it before being reloaded.
    protected $attributes = ['status' => self::STATUS_PENDING];

    protected function casts(): array
    {
        return [
            'total' => 'integer',
            'paid_at' => 'datetime',
        ];
    }

    /**
     * Paid transactions whose paid_at falls on the given local calendar day
     * ($date is "YYYY-MM-DD"). paid_at is stored in app time (Asia/Jakarta), so
     * the day boundary is written out explicitly as local midnight to local
     * 23:59:59. Do not "simplify" this to paid_at <= now(): the seeded rows can
     * be later today than the current time, and going through UTC would move
     * every sale after 17:00 local onto the next day.
     */
    public function scopePaidOn(Builder $query, string $date): void
    {
        $query->where('status', self::STATUS_PAID)
            ->whereBetween('paid_at', [$date.' 00:00:00', $date.' 23:59:59']);
    }

    public function items(): HasMany
    {
        return $this->hasMany(TransactionItem::class);
    }
}
