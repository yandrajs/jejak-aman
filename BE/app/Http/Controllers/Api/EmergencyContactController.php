<?php
namespace App\Http\Controllers\Api;
use App\Http\Controllers\Controller; use App\Models\EmergencyContact; use App\Support\ApiResponse; use Illuminate\Http\Request;
class EmergencyContactController extends Controller {
 private function rules(): array { return ['name'=>['required','string','max:100'],'phone'=>['required','string','max:30'],'relationship'=>['nullable','string','max:50'],'is_primary'=>['sometimes','boolean']]; }
 public function index(Request $request) { return ApiResponse::success('Kontak darurat berhasil diambil.', EmergencyContact::where('user_id',$request->user()->id)->orderByDesc('is_primary')->get()); }
 public function show(Request $request, EmergencyContact $emergencyContact) { abort_unless($emergencyContact->user_id===$request->user()->id,403); return ApiResponse::success('Kontak darurat berhasil diambil.', $emergencyContact); }
 public function store(Request $request) { $data=$request->validate($this->rules()); if (($data['is_primary']??false)) EmergencyContact::where('user_id',$request->user()->id)->update(['is_primary'=>false]); $contact=EmergencyContact::create($data+['user_id'=>$request->user()->id]); return ApiResponse::success('Kontak darurat ditambahkan.', $contact, 201); }
 public function update(Request $request, EmergencyContact $emergencyContact) { abort_unless($emergencyContact->user_id===$request->user()->id,403); $data=$request->validate($this->rules()); if (($data['is_primary']??false)) EmergencyContact::where('user_id',$request->user()->id)->whereKeyNot($emergencyContact->id)->update(['is_primary'=>false]); $emergencyContact->update($data); return ApiResponse::success('Kontak darurat diperbarui.', $emergencyContact->fresh()); }
 public function destroy(Request $request, EmergencyContact $emergencyContact) { abort_unless($emergencyContact->user_id===$request->user()->id,403); $emergencyContact->delete(); return ApiResponse::success('Kontak darurat dihapus.'); }
}
