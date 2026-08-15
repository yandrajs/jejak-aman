<?php
namespace App\Models;
use Illuminate\Database\Eloquent\Model;
class EmergencyContact extends Model { protected $fillable = ['user_id','name','phone','relationship','is_primary']; protected $casts = ['is_primary'=>'boolean']; }
