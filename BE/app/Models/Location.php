<?php
namespace App\Models;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
class Location extends Model {
    protected $fillable = ['expedition_id','user_id','latitude','longitude','accuracy','recorded_at'];
    protected $casts = ['latitude'=>'decimal:7','longitude'=>'decimal:7','accuracy'=>'decimal:2','recorded_at'=>'datetime'];
    public function expedition(): BelongsTo { return $this->belongsTo(Expedition::class); }
    public function user(): BelongsTo { return $this->belongsTo(User::class); }
}
