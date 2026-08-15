<?php
namespace App\Models;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
class MissingAlert extends Model {
    protected $fillable = ['expedition_id','reporter_id','missing_user_id','status','severity','last_latitude','last_longitude','last_detected_at','notes','resolved_at'];
    protected $casts = ['last_latitude'=>'decimal:7','last_longitude'=>'decimal:7','last_detected_at'=>'datetime','resolved_at'=>'datetime'];
    public function expedition(): BelongsTo { return $this->belongsTo(Expedition::class); }
    public function reporter(): BelongsTo { return $this->belongsTo(User::class, 'reporter_id'); }
    public function missingUser(): BelongsTo { return $this->belongsTo(User::class, 'missing_user_id'); }
}
