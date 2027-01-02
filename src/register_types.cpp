#include "register_types.h"
#include "direct_democracy_os.h"
#include "resource_commons.h"
#include "regulatory_engine.hpp"
#include "corruption_detector.h"
#include "alarm_system.h"
#include "amendment.h"
#include "capture_tribunal.h"
#include "farm/farm_bay.h"
#include "farm/farm_shape_builder.h"
#include "farm/farm_skin_generator.h"
#include "general_assembly.h"
#include "governance_health.h"
#include "loan_book.h"
#include "signal_vote.h"
#include "treasury_assembly.h"
#include "citizen_draw.h"
#include "code_adoption.h"
#include "crisis_council.h"
#include "miner_swarm.h"
#include "vital_service_unit.h"
#include "my_class.h"
#include "procedural_art_generator.h"
#include "cur_godot_bridge.h"
#include "cur_compliance_monitor.h"
#include "part_definition.h"
#include "assembly_blueprint.h"
#include "part_assembler.h"

#include <gdextension_interface.h>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>

using namespace godot;

void initialize_aevoria_module(ModuleInitializationLevel p_level) {
    if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE) return;

    ClassDB::register_class<RegulatoryEngine>();
    ClassDB::register_class<DirectDemocracyOS>();
    ClassDB::register_class<ResourceCommons>();
    ClassDB::register_class<CorruptionDetector>();
    ClassDB::register_class<AlarmSystem>();
    ClassDB::register_class<Amendment>();
    ClassDB::register_class<CaptureTribunal>();
    ClassDB::register_class<CitizenDraw>();
    ClassDB::register_class<CodeAdoption>();
    ClassDB::register_class<FarmSkinGenerator>();
    ClassDB::register_class<FarmShapeBuilder>();
    ClassDB::register_class<FarmBay>();
    ClassDB::register_class<GeneralAssembly>();
    ClassDB::register_class<GovernanceHealth>();
    ClassDB::register_class<LoanBook>();
    ClassDB::register_class<SignalVote>();
    ClassDB::register_class<TreasuryAssembly>();
    ClassDB::register_class<CrisisCouncil>();
    ClassDB::register_class<MinerSwarm>();
    ClassDB::register_class<VitalServiceUnit>();
    ClassDB::register_class<MyClass>();
    ClassDB::register_class<ProceduralArtGenerator>();
    ClassDB::register_class<CURGodotBridge>();
    ClassDB::register_class<CURComplianceMonitor>();
    ClassDB::register_class<PartDefinition>();
    ClassDB::register_class<AssemblyBlueprint>();
    ClassDB::register_class<PartAssembler>();
}

void uninitialize_aevoria_module(ModuleInitializationLevel p_level) {
    if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE) return;
}

extern "C" {

GDExtensionBool GDE_EXPORT gdextension_init(
    GDExtensionInterfaceGetProcAddress p_get_proc_address,
    GDExtensionClassLibraryPtr p_library,
    GDExtensionInitialization *r_initialization
) {
    godot::GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);

    init_obj.register_initializer(initialize_aevoria_module);
    init_obj.register_terminator(uninitialize_aevoria_module);
    init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);

    return init_obj.init();
}

}
