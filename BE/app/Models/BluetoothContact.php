<?php
namespace App\Models;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
class BluetoothContact extends Model {
    protected $fillable = ['expedition_id','user_id','device_id','detected_at','rssi'];
    protected $casts = ['detected_at'=>'datetime'];
    public function expedition(): BelongsTo { return $this->belongsTo(Expedition::class); }
    public function user(): BelongsTo { return $this->belongsTo(User::class); }
}
