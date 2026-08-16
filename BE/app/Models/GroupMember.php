<?php
namespace App\Models;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
class GroupMember extends Model {
    protected $fillable = [
        'group_id','user_id','role','status',
        'last_latitude','last_longitude','last_location_at'
    ];
    protected $casts = ['last_latitude'=>'decimal:7','last_longitude'=>'decimal:7','last_location_at'=>'datetime'];
    public function group(): BelongsTo { return $this->belongsTo(Group::class); }
    public function user(): BelongsTo { return $this->belongsTo(User::class); }

    public function scopeActive($q) { return $q->where('status', 'active'); }
}