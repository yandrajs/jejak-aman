<?php
namespace App\Models;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
class MountainRoute extends Model {
    protected $table = 'routes';
    protected $fillable = ['mountain_id','name','description','distance_km','estimated_hours','is_active'];
    protected $casts = ['distance_km'=>'decimal:2','is_active'=>'boolean'];
    public function mountain(): BelongsTo { return $this->belongsTo(Mountain::class); }
}
