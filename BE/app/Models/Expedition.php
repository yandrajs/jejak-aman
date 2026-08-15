<?php
namespace App\Models;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
class Expedition extends Model {
    protected $fillable = ['user_id','route_id','mode','status','planned_return_at','started_at','ended_at','notes'];
    protected $casts = ['planned_return_at'=>'datetime','started_at'=>'datetime','ended_at'=>'datetime'];
    public function user(): BelongsTo { return $this->belongsTo(User::class); }
    public function route(): BelongsTo { return $this->belongsTo(MountainRoute::class, 'route_id'); }
    public function group(): HasMany { return $this->hasMany(Group::class); }
    public function locations(): HasMany { return $this->hasMany(Location::class); }
    public function contacts(): HasMany { return $this->hasMany(BluetoothContact::class); }
    public function alerts(): HasMany { return $this->hasMany(MissingAlert::class); }
}
