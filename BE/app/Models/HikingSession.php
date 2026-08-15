<?php
namespace App\Models;
use Illuminate\Database\Eloquent\Model;
class HikingSession extends Model { protected $fillable = ['client_uuid','user_id','group_id','mode','name','started_at','ended_at','duration','distance','status','last_latitude','last_longitude','battery','gps_status','safety_status']; protected $casts = ['started_at'=>'datetime','ended_at'=>'datetime']; public function user(){ return $this->belongsTo(User::class); } public function points(){ return $this->hasMany(GpsPoint::class); } }
