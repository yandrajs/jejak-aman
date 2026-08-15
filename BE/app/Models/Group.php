<?php
namespace App\Models;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
class Group extends Model {
    protected $fillable = ['expedition_id','name','code','member_limit','session_status','session_started_at','session_ended_at'];
    protected $casts = ['session_started_at' => 'datetime', 'session_ended_at' => 'datetime'];
    public function expedition(): BelongsTo { return $this->belongsTo(Expedition::class); }
    public function members(): HasMany { return $this->hasMany(GroupMember::class); }
    public function users(): BelongsToMany { return $this->belongsToMany(User::class, 'group_members')->withPivot('role')->withTimestamps(); }
    public function hikingSessions(): HasMany { return $this->hasMany(HikingSession::class); }
}
