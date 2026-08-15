<?php
namespace App\Models;
use Illuminate\Database\Eloquent\Model;
class GpsPoint extends Model { protected $fillable = ['client_uuid','hiking_session_id','latitude','longitude','accuracy','speed','altitude','recorded_at']; protected $casts = ['recorded_at'=>'datetime']; }
