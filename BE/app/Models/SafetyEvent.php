<?php
namespace App\Models;
use Illuminate\Database\Eloquent\Model;
class SafetyEvent extends Model { protected $fillable = ['client_uuid','hiking_session_id','user_id','group_member_id','type','status','latitude','longitude','metadata','occurred_at']; protected $casts = ['metadata'=>'array','occurred_at'=>'datetime']; }
