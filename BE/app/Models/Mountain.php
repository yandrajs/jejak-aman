<?php
namespace App\Models;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
class Mountain extends Model {
    protected $fillable = ['name','slug','description','latitude','longitude','is_active'];
    protected $casts = ['latitude'=>'decimal:7','longitude'=>'decimal:7','is_active'=>'boolean'];
    public function routes(): HasMany { return $this->hasMany(MountainRoute::class); }
}
