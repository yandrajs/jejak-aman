<?php
namespace App\Models;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
class SafetyEvent extends Model { protected $fillable = ['client_uuid','hiking_session_id','group_id','user_id','group_member_id','type','status','latitude','longitude','metadata','occurred_at']; protected $casts = ['metadata'=>'array','occurred_at'=>'datetime'];
 public function user(): BelongsTo { return $this->belongsTo(User::class); }
}
