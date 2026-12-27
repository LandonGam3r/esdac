// Reads joysticks, throttles and pedals straight from Windows (DirectInput 8), so every axis is seen under its own
// name, sliders included. On other systems it finds nothing and the game falls back to Godot's own joystick support.
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <vector>
#ifdef _WIN32
#define DIRECTINPUT_VERSION 0x0800
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <dinput.h>
#endif
class FlightSticks : public godot::RefCounted {
  GDCLASS(FlightSticks, godot::RefCounted)
#ifdef _WIN32
  struct Dev { IDirectInputDevice8W *d = nullptr; godot::String id, name; std::vector<int> off; godot::PackedStringArray names; int buttons = 0; DIJOYSTATE2 s{}; bool ok = false; };
  IDirectInput8W *di = nullptr; std::vector<Dev> dv; HWND wnd = nullptr; int sliders = 0;
  static godot::String str(const wchar_t *w) { return godot::String::utf16(reinterpret_cast<const char16_t *>(w)); }
  static BOOL CALLBACK obj(LPCDIDEVICEOBJECTINSTANCEW o, LPVOID p) {
    Dev &v = *static_cast<Dev *>(p); int off = -1; const char *n = ""; const GUID &g = o->guidType;
    if (IsEqualGUID(g, GUID_XAxis)) off = offsetof(DIJOYSTATE2, lX), n = "X"; else if (IsEqualGUID(g, GUID_YAxis)) off = offsetof(DIJOYSTATE2, lY), n = "Y"; else if (IsEqualGUID(g, GUID_ZAxis)) off = offsetof(DIJOYSTATE2, lZ), n = "Z";
    else if (IsEqualGUID(g, GUID_RxAxis)) off = offsetof(DIJOYSTATE2, lRx), n = "Rx"; else if (IsEqualGUID(g, GUID_RyAxis)) off = offsetof(DIJOYSTATE2, lRy), n = "Ry"; else if (IsEqualGUID(g, GUID_RzAxis)) off = offsetof(DIJOYSTATE2, lRz), n = "Rz";
    else if (IsEqualGUID(g, GUID_Slider)) { int k = 0; for (int i = 0; i < v.names.size(); i++) if (v.names[i].begins_with("Slider")) k++; if (k > 1) return DIENUM_CONTINUE; off = offsetof(DIJOYSTATE2, rglSlider) + k * int(sizeof(LONG)); n = k ? "Slider 2" : "Slider"; }
    if (off < 0) return DIENUM_CONTINUE; for (int q : v.off) if (q == off) return DIENUM_CONTINUE;
    v.off.push_back(off); v.names.push_back(n); return DIENUM_CONTINUE; }
  static BOOL CALLBACK found(LPCDIDEVICEINSTANCEW i, LPVOID p) {
    auto *t = static_cast<FlightSticks *>(p); wchar_t g[64] = {}; StringFromGUID2(i->guidInstance, g, 64); const godot::String id = str(g); for (Dev &v : t->dv) if (v.id == id) { v.ok = true; return DIENUM_CONTINUE; }
    Dev v; v.id = id; v.name = str(i->tszProductName).strip_edges(); if (FAILED(t->di->CreateDevice(i->guidInstance, &v.d, nullptr))) return DIENUM_CONTINUE;
    if (FAILED(v.d->SetDataFormat(&c_dfDIJoystick2)) || FAILED(v.d->SetCooperativeLevel(t->wnd, DISCL_BACKGROUND | DISCL_NONEXCLUSIVE))) { v.d->Release(); return DIENUM_CONTINUE; }
    DIPROPRANGE r{}; r.diph.dwSize = sizeof r; r.diph.dwHeaderSize = sizeof(DIPROPHEADER); r.diph.dwHow = DIPH_DEVICE; r.lMin = -32767; r.lMax = 32767; v.d->SetProperty(DIPROP_RANGE, &r.diph); DIPROPDWORD z{}; z.diph.dwSize = sizeof z; z.diph.dwHeaderSize = sizeof(DIPROPHEADER); z.diph.dwHow = DIPH_DEVICE; z.dwData = 0; v.d->SetProperty(DIPROP_DEADZONE, &z.diph);
    DIDEVCAPS c{}; c.dwSize = sizeof c; if (SUCCEEDED(v.d->GetCapabilities(&c))) v.buttons = c.dwButtons > 128 ? 128 : int(c.dwButtons); v.d->EnumObjects(obj, &v, DIDFT_ABSAXIS); for (auto &q : v.s.rgdwPOV) q = 0xFFFFFFFF; v.d->Acquire(); v.ok = true; t->dv.push_back(v); return DIENUM_CONTINUE; }
#endif
protected:
  static void _bind_methods() { using namespace godot; ClassDB::bind_method(D_METHOD("scan", "window"), &FlightSticks::scan); ClassDB::bind_method(D_METHOD("poll"), &FlightSticks::poll); }
public:
#ifdef _WIN32
  ~FlightSticks() { for (Dev &v : dv) if (v.d) { v.d->Unacquire(); v.d->Release(); } if (di) di->Release(); }
  // look for devices that were added or removed; returns how many are present
  int scan(int64_t window) {
    wnd = reinterpret_cast<HWND>(window); if (!di && FAILED(DirectInput8Create(GetModuleHandleW(nullptr), DIRECTINPUT_VERSION, IID_IDirectInput8W, reinterpret_cast<void **>(&di), nullptr))) { di = nullptr; return 0; }
    for (Dev &v : dv) v.ok = false; di->EnumDevices(DI8DEVCLASS_GAMECTRL, found, this, DIEDFL_ATTACHEDONLY); for (size_t i = dv.size(); i-- > 0;) if (!dv[i].ok) { dv[i].d->Unacquire(); dv[i].d->Release(); dv.erase(dv.begin() + long(i)); } return int(dv.size()); }
  // [{id, name, axes (names), values (-1..1), buttons (0/1), hat (x right, y up)}]
  godot::Array poll() {
    godot::Array o; for (Dev &v : dv) { v.d->Poll(); DIJOYSTATE2 s; HRESULT h = v.d->GetDeviceState(sizeof s, &s); if (FAILED(h)) { v.d->Acquire(); v.d->Poll(); h = v.d->GetDeviceState(sizeof s, &s); } if (SUCCEEDED(h)) v.s = s;
      godot::PackedFloat32Array a; for (int q : v.off) a.push_back(float(*reinterpret_cast<const LONG *>(reinterpret_cast<const char *>(&v.s) + q)) / 32767.f); godot::PackedByteArray b; b.resize(v.buttons); for (int i = 0; i < v.buttons; i++) b.set(i, v.s.rgbButtons[i] & 0x80 ? 1 : 0);
      godot::Vector2 hat; const DWORD p = v.s.rgdwPOV[0]; if (LOWORD(p) != 0xFFFF) { const double r = p / 100.0 * 0.017453292519943295; hat = godot::Vector2(float(std::sin(r)), float(std::cos(r))); }
      godot::Dictionary d; d["id"] = v.id; d["name"] = v.name; d["axes"] = v.names; d["values"] = a; d["buttons"] = b; d["hat"] = hat; o.push_back(d); } return o; }
#else
  int scan(int64_t) { return 0; }
  godot::Array poll() { return godot::Array(); }
#endif
};
