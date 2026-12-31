// Nuked OPL3 (LGPL-2.1, nukeykt) 를 Godot에 연결
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include "opl3.h"

using namespace godot;

class OPL3Chip : public RefCounted {
	GDCLASS(OPL3Chip, RefCounted)
	opl3_chip chip{};

protected:
	static void _bind_methods() {
		ClassDB::bind_method(D_METHOD("reset", "rate"), &OPL3Chip::reset);
		ClassDB::bind_method(D_METHOD("write", "reg", "value"), &OPL3Chip::write);
		ClassDB::bind_method(D_METHOD("generate", "frames"), &OPL3Chip::generate);
	}

public:
	void reset(int rate) { OPL3_Reset(&chip, rate); }
	void write(int reg, int value) { OPL3_WriteRegBuffered(&chip, reg, value); }
	PackedVector2Array generate(int frames) {
		PackedVector2Array out;
		out.resize(frames);
		Vector2 *p = out.ptrw();
		int16_t s[2];
		for (int i = 0; i < frames; i++) {
			OPL3_GenerateResampled(&chip, s);
			p[i] = Vector2(s[0] / 32768.0f, s[1] / 32768.0f);
		}
		return out;
	}
};

static void init_module(ModuleInitializationLevel level) {
	if (level == MODULE_INITIALIZATION_LEVEL_SCENE) {
		GDREGISTER_CLASS(OPL3Chip);
	}
}

static void term_module(ModuleInitializationLevel level) {}

extern "C" GDExtensionBool GDE_EXPORT opl_init(GDExtensionInterfaceGetProcAddress addr, GDExtensionClassLibraryPtr lib, GDExtensionInitialization *init) {
	GDExtensionBinding::InitObject obj(addr, lib, init);
	obj.register_initializer(init_module);
	obj.register_terminator(term_module);
	obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return obj.init();
}
