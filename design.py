"""BlackReach Native Advanced original control assignments.

Names below are functional Star Citizen interface identifiers. No upstream
community control profile/assignment is used. Physical positions use the SCG Premium standard control numbering; local firmware may differ.
"""
from dataclasses import dataclass

VERSION = "0.3.0-preview"
ROLES = ("Pilot", "Navigation", "Mining", "Salvage", "Tractor", "Turret")
# Hardware facts: standard VKB SCG Premium DirectInput positions; runtime
# verification is still required for custom firmware or a different axis map.
# A3, A4, C1 use N/E/S/W/press IDs, not overlapping adjacent hats.
BUTTONS = {"trigger":1,"trigger2":2,"top":3,"side":4,"shift":5,
           "a1":6,"a2":7,"a3":8,"a4":9,"a5":10,
           "b1":11,"b2":12,"b3":13,"b4":14,"b5":15,
           "c1":16,"c2":17,"c3":18,"c4":19,"c5":20,
           "aux1":21,"aux2":22,"wheel1":23,"wheel2":24,
           "wheel3":25,"wheel4":26,"base1":27,"base2":28,"base3":29}
PHYSICAL_LABELS = {"trigger":"Main trigger stage 1","trigger2":"Main trigger stage 2",
    "top":"A2","side":"B1","shift":"D1 pinky","aux1":"Rapid trigger up","aux2":"Rapid trigger down",
    "wheel1":"EN1 up","wheel2":"EN1 down","wheel3":"SW1 up","wheel4":"SW1 down",
    "base1":"F1 (base)","base2":"F2 (base)","base3":"F3 (base)"}
for prefix,control in (("a","A3"),("b","A4"),("c","C1")):
    PHYSICAL_LABELS.update({prefix+str(i):control+" "+label for i,label in enumerate(("up","right","down","left","press"),1)})
# Physical Rz is Gremlin axis 6. Physical Z/axis 3 is NOT the twist.
# The virtual stick deliberately exposes twist on virtual Z/axis 3.
AXES = {"x":1,"y":2,"twist":6}
# Thumb hat centre on left, pinky control on right, held across all layers.
PTT = {("L","a5"):("Discord PTT","F13"),("R","shift"):("Wingman AI PTT","vJoy 2 button 127")}
WINGMAN_PTT_BUTTON = 127
SELECTORS = dict(zip((("L","base1"),("L","base2"),("L","base3"),("R","base1"),("R","base2"),("R","base3")),ROLES))
M = "spaceship_movement"
W = "spaceship_weapons"
T = "spaceship_targeting"
TA = "spaceship_targeting_advanced"
D = "spaceship_defensive"
P = "spaceship_power"
V = "spaceship_view"
N = "spaceship_scanning"
MI = "spaceship_mining"
S = "spaceship_salvage"
TB = "tractor_beam"
TM = "turret_movement"
TU = "turret_advanced"
H = "spaceship_hud"
@dataclass(frozen=True)
class Command:
    label: str
    group: str
    action: str
    critical: bool = False

def c(label, group, action, critical=False):
    return Command(label,group,action,critical)

# These remain accessible in every layer, including shift.
COMMON = {
 ("L","trigger"):c("Boost / afterburner",M,"v_afterburner",True),
 ("L","side"):c("Space brake",M,"v_space_brake",True),
 ("L","wheel1"):c("Speed limiter +",M,"v_ifcs_speed_limiter_increment"),
 ("L","wheel2"):c("Speed limiter −",M,"v_ifcs_speed_limiter_decrement"),
 ("L","wheel3"):c("Acceleration limit +",M,"v_accel_range_increment"),
 ("L","wheel4"):c("Acceleration limit −",M,"v_accel_range_decrement"),
 ("L","top"):c("Coupled / decoupled",M,"v_ifcs_vector_decoupling_toggle"),
 ("L","b5"):c("Landing gear",M,"v_toggle_landing_system"),
}
# Right hand operates the active tool/weapon, left hand changes resource or
# system parameters. Hardware map can explicitly override factory IDs.
LAYERS = {
"Pilot": {
 ("R","a5"):c("Radar ping","spaceship_radar","v_invoke_ping"),
 ("R","c5"):c("Master mode cycle",M,"v_master_mode_cycle"),
 ("R","aux1"):c("Request landing / departure",M,"v_atc_request"),
 ("L","c5"):c("VTOL toggle",M,"v_vtol_toggle"),
 ("R","trigger"):c("Fire weapon group 1",W,"v_weapon_preset_fire_guns0",True),
 ("R","trigger2"):c("Fire weapon group 2",W,"v_weapon_preset_fire_guns1"),
 ("R","top"):c("Select target under reticle",TA,"v_target_under_reticle"),
 ("R","side"):c("Lock selected target",T,"v_target_lock_selected"),
 ("R","b5"):c("Clear target",T,"v_target_unlock"),
 ("R","a1"):c("Next hostile",TA,"v_target_cycle_hostile_fwd"),
 ("R","a2"):c("Previous hostile",TA,"v_target_cycle_hostile_back"),
 ("R","a3"):c("Next attacker",TA,"v_target_cycle_attacker_fwd"),
 ("R","a4"):c("Next subsystem",TA,"v_target_cycle_subitem_fwd"),
 ("R","b1"):c("Weapon preset next",W,"v_weapon_preset_next"),
 ("R","b2"):c("Weapon preset previous",W,"v_weapon_preset_prev"),
 ("R","b3"):c("Gimbal state",W,"v_weapon_gimbals_state_toggle"),
 ("R","b4"):c("Stagger fire toggle",W,"v_weapon_staggered_fire_toggle"),
 ("R","c1"):c("Decoy",D,"v_weapon_countermeasure_decoy_launch"),
 ("R","c3"):c("Noise",D,"v_weapon_countermeasure_noise_launch"),
 ("R","c2"):c("Decoy burst +",D,"v_weapon_countermeasure_decoy_burst_increase"),
 ("R","c4"):c("Decoy burst −",D,"v_weapon_countermeasure_decoy_burst_decrease"),
 ("L","a1"):c("Engine power +",P,"v_engineering_assignment_engine_increase"),
 ("L","a3"):c("Engine power −",P,"v_engineering_assignment_engine_decrease"),
 ("L","a2"):c("Shield power +",P,"v_engineering_assignment_shields_increase"),
 ("L","a4"):c("Shield power −",P,"v_engineering_assignment_shields_decrease"),
 ("L","b1"):c("Weapon power +",P,"v_engineering_assignment_weapons_increase"),
 ("L","b3"):c("Weapon power −",P,"v_engineering_assignment_weapons_decrease"),
 ("L","b2"):c("Reset power allocation",P,"v_engineering_assignment_reset"),
 ("L","b4"):c("Reset shields",D,"v_shield_reset_level"),
 ("L","c1"):c("Raise forward shield",D,"v_shield_raise_level_forward"),
 ("L","c2"):c("Raise aft shield",D,"v_shield_raise_level_back"),
 ("L","c3"):c("Raise left shield",D,"v_shield_raise_level_left"),
 ("L","c4"):c("Raise right shield",D,"v_shield_raise_level_right"),
 ("L","aux1"):c("Raise upper shield",D,"v_shield_raise_level_up"),
 ("L","aux2"):c("Raise lower shield",D,"v_shield_raise_level_down"),
},
"Pilot Shift": {
 ("R","trigger"):c("Fire weapon group 1",W,"v_weapon_preset_fire_guns0",True),
 ("R","trigger2"):c("Fire weapon group 2",W,"v_weapon_preset_fire_guns1"),
 ("R","aux2"):c("Launch missile", "spaceship_missiles","v_weapon_launch_missile",True),
 ("R","top"):c("Next missile","spaceship_missiles","v_weapon_cycle_missile_fwd"),
 ("R","side"):c("Previous missile","spaceship_missiles","v_weapon_cycle_missile_back"),
 ("R","b5"):c("Missile mode","spaceship_missiles","v_weapon_toggle_launch_missile"),
 ("R","a1"):c("Pin selected target",T,"v_target_pin_selected"),
 ("R","a2"):c("Unpin selected target",T,"v_target_unpin_selected"),
 ("R","a3"):c("Next pinned target",TA,"v_target_cycle_pinned_fwd"),
 ("R","a4"):c("Previous pinned target",TA,"v_target_cycle_pinned_back"),
 ("R","b1"):c("Weapon convergence +",W,"v_weapon_convergence_distance_rel_increase"),
 ("R","b2"):c("Weapon convergence −",W,"v_weapon_convergence_distance_rel_decrease"),
 ("R","b3"):c("Reset weapon convergence",W,"v_weapon_convergence_distance_set_default"),
 ("R","c1"):c("ESP toggle",M,"v_ifcs_toggle_esp"),
 ("R","c2"):c("G-safe toggle",M,"v_ifcs_toggle_gforce_safety"),
 ("L","a1"):c("Engine power max",P,"v_engineering_assignment_engine_max"),
 ("L","a3"):c("Engine power min",P,"v_engineering_assignment_engine_min"),
 ("L","a2"):c("Shield power max",P,"v_engineering_assignment_shields_max"),
 ("L","a4"):c("Shield power min",P,"v_engineering_assignment_shields_min"),
 ("L","b1"):c("Weapon power max",P,"v_engineering_assignment_weapons_max"),
 ("L","b3"):c("Weapon power min",P,"v_engineering_assignment_weapons_min"),
},
"Navigation": {
 ("R","trigger"):c("Scan",N,"v_scanning_trigger_scan"),
 ("R","top"):c("Radar ping","spaceship_radar","v_invoke_ping"),
 ("R","side"):c("Quantum drive engage","spaceship_quantum","v_toggle_qdrive_engagement"),
 ("R","b5"):c("Master mode cycle",M,"v_master_mode_cycle"),
 ("R","a1"):c("Scan focus +",N,"v_inc_scan_focus_level"),
 ("R","a2"):c("Scan focus −",N,"v_dec_scan_focus_level"),
 ("R","a3"):c("Next contact",N,"v_ui_next_contact"),
 ("R","a4"):c("Previous contact",N,"v_ui_prev_contact"),
 ("R","b1"):c("Starmap",H,"v_starmap"),
 ("R","b2"):c("Hail target","spaceship_target_hailing","v_target_hail"),
 ("R","b3"):c("Request landing / departure",M,"v_atc_request"),
 ("R","b4"):c("Autoland",M,"v_autoland"),
 ("L","a1"):c("Set NAV",M,"v_master_mode_set_nav"),
 ("L","a2"):c("Set SCM",M,"v_master_mode_set_scm"),
 ("L","a3"):c("VTOL toggle",M,"v_vtol_toggle"),
 ("L","a4"):c("Transform cycle",M,"v_transform_cycle"),
 ("L","b1"):c("Docking mode","spaceship_docking","v_toggle_docking_mode"),
 ("L","b2"):c("Invoke docking","spaceship_docking","v_invoke_docking"),
 ("L","b3"):c("Docking view","spaceship_docking","v_dock_toggle_view"),
 ("L","b4"):c("Request jump",M,"v_toggle_jump_request"),
},
"Navigation Shift": {
 ("R","top"):c("Cycle external/internal view",V,"v_view_cycle_fwd"),
 ("R","side"):c("Freelook mode",V,"v_view_freelook_mode"),
 ("R","a1"):c("Look up",V,"v_view_pitch_up"),
 ("R","a2"):c("Look down",V,"v_view_pitch_down"),
 ("R","a3"):c("Look left",V,"v_view_yaw_left"),
 ("R","a4"):c("Look right",V,"v_view_yaw_right"),
 ("R","b1"):c("Zoom in",V,"v_view_zoom_in"),
 ("R","b2"):c("Zoom out",V,"v_view_zoom_out"),
 ("R","b3"):c("AR mode",H,"toggle_ar_mode"),
 ("R","b4"):c("MobiGlas",H,"mobiglas"),
 ("L","a1"):c("Flight ready","spaceship_general","v_flightready"),
 ("L","a2"):c("Auto precision mode",M,"v_auto_precision_mode_toggle"),
 ("L","a3"):c("Gravity compensation",M,"v_ifcs_gravity_compensation_toggle"),
 ("L","a4"):c("Wind compensation",M,"v_ifcs_wind_compensation_toggle"),
 ("L","b1"):c("Next scan page",N,"v_ui_next_scan_page"),
 ("L","b2"):c("Previous scan page",N,"v_ui_prev_scan_page"),
 ("L","b3"):c("Next scan tab",N,"v_ui_next_scan_tab"),
 ("L","b4"):c("Previous scan tab",N,"v_ui_prev_scan_tab"),
},
"Mining": {
 ("R","trigger"):c("Mining laser toggle",MI,"v_toggle_mining_laser_fire",True),
 ("R","top"):c("Fracture / extraction mode",MI,"v_toggle_mining_laser_type"),
 ("R","side"):c("Scan",N,"v_scanning_trigger_scan"),
 ("R","b5"):c("Radar ping","spaceship_radar","v_invoke_ping"),
 ("L","a1"):c("Mining power +",MI,"v_increase_mining_throttle"),
 ("L","a2"):c("Mining power −",MI,"v_decrease_mining_throttle"),
 ("L","a3"):c("Scan focus +",N,"v_inc_scan_focus_level"),
 ("L","a4"):c("Scan focus −",N,"v_dec_scan_focus_level"),
 ("R","b1"):c("Consumable 1",MI,"v_mining_use_consumable1"),
 ("R","b2"):c("Consumable 2",MI,"v_mining_use_consumable2"),
 ("R","b3"):c("Consumable 3",MI,"v_mining_use_consumable3"),
 ("R","b4"):c("Permanent modifier",MI,"v_mining_use_permanent_modifier"),
},
"Mining Shift": {
 ("L","a1"):c("Mining power +",MI,"v_increase_mining_throttle"),
 ("L","a2"):c("Mining power −",MI,"v_decrease_mining_throttle"),
 ("R","top"):c("Scan",N,"v_scanning_trigger_scan"),
 ("R","a1"):c("Next scan contact",N,"v_ui_next_contact"),
 ("R","a2"):c("Previous scan contact",N,"v_ui_prev_contact"),
 ("R","a3"):c("Next scan page",N,"v_ui_next_scan_page"),
 ("R","a4"):c("Previous scan page",N,"v_ui_prev_scan_page"),
},
"Salvage": {
 ("R","trigger"):c("Focused salvage head fire toggle",S,"v_salvage_toggle_fire_focused",True),
 ("R","top"):c("Cycle focused scraper modifier",S,"v_salvage_cycle_modifiers_focused"),
 ("R","side"):c("Gimbal toggle",S,"v_salvage_toggle_gimbal_mode"),
 ("R","b5"):c("Reset gimbal",S,"v_salvage_reset_gimbal"),
 ("L","a1"):c("Beam spacing +",S,"v_salvage_increase_beam_spacing"),
 ("L","a2"):c("Beam spacing −",S,"v_salvage_decrease_beam_spacing"),
 ("L","a3"):c("Focus left head",S,"v_salvage_focus_left"),
 ("L","a4"):c("Focus right head",S,"v_salvage_focus_right"),
 ("L","b1"):c("Focus all heads",S,"v_salvage_focus_all_heads"),
 ("L","b2"):c("Focus fracture",S,"v_salvage_focus_fracture"),
 ("L","b3"):c("Focus disintegrate",S,"v_salvage_focus_disintegrate"),
 ("L","b4"):c("Cycle structural modifier",S,"v_salvage_cycle_modifiers_structural"),
 ("R","a1"):c("Fire left head toggle",S,"v_salvage_toggle_fire_left"),
 ("R","a2"):c("Fire right head toggle",S,"v_salvage_toggle_fire_right"),
 ("R","a3"):c("Fracture fire toggle",S,"v_salvage_toggle_fire_fracture"),
 ("R","a4"):c("Disintegrate fire toggle",S,"v_salvage_toggle_fire_disintegrate"),
 ("R","b1"):c("Cycle left scraper",S,"v_salvage_cycle_modifiers_left"),
 ("R","b2"):c("Cycle right scraper",S,"v_salvage_cycle_modifiers_right"),
},
"Salvage Shift": {
 ("L","a1"):c("Nudge left scraper up",S,"v_salvage_nudge_up__left"),
 ("L","a2"):c("Nudge left scraper down",S,"v_salvage_nudge_down__left"),
 ("L","a3"):c("Nudge left scraper left",S,"v_salvage_nudge_left__left"),
 ("L","a4"):c("Nudge left scraper right",S,"v_salvage_nudge_right__left"),
 ("R","a1"):c("Nudge right scraper up",S,"v_salvage_nudge_up__right"),
 ("R","a2"):c("Nudge right scraper down",S,"v_salvage_nudge_down__right"),
 ("R","a3"):c("Nudge right scraper left",S,"v_salvage_nudge_left__right"),
 ("R","a4"):c("Nudge right scraper right",S,"v_salvage_nudge_right__right"),
 ("R","side"):c("Gimbal toggle",S,"v_salvage_toggle_gimbal_mode"),
 ("R","b5"):c("Reset gimbal",S,"v_salvage_reset_gimbal"),
},
"Tractor": {
 # Vehicle tractor beam's fire input is context-specific; no unsupported
 # generic trigger is invented. Select ship's tool in game, use known actions.
 ("R","top"):c("Vehicle beam distance +",S,"tractor_beam_vehicle_increase_distance"),
 ("R","side"):c("Vehicle beam distance −",S,"tractor_beam_vehicle_decrease_distance"),
 ("R","b5"):c("Reset held object rotation",TB,"tractor_beam_reset_rotation"),
 ("L","a1"):c("Tractor distance +",TB,"tractor_beam_increase_distance"),
 ("L","a2"):c("Tractor distance −",TB,"tractor_beam_decrease_distance"),
 ("R","a1"):c("Rotate hold",TB,"tractor_beam_rotate"),
 ("R","a2"):c("Rotate Z up",TB,"tractor_beam_rotate_z_up"),
 ("R","a3"):c("Rotate Z down",TB,"tractor_beam_rotate_z_down"),
 ("R","b1"):c("Detach object",TB,"tractor_beam_detach"),
},
"Tractor Shift": {
 ("R","a1"):c("Rotate hold",TB,"tractor_beam_rotate"),
 ("R","a2"):c("Rotate Z up",TB,"tractor_beam_rotate_z_up"),
 ("R","a3"):c("Rotate Z down",TB,"tractor_beam_rotate_z_down"),
 ("R","b5"):c("Reset held object rotation",TB,"tractor_beam_reset_rotation"),
},
"Turret": {
 ("R","trigger"):c("Fire selected weapon preset",W,"v_weapon_preset_attack",True),
 ("R","top"):c("Turret recenter",TU,"turret_recenter"),
 ("R","side"):c("Turret gyro mode",TM,"turret_gyromode"),
 ("R","b5"):c("Turret ESP toggle",TU,"turret_esp_toggle"),
 ("L","a1"):c("Turret limiter +",TU,"turret_limiter_rel_increase"),
 ("L","a2"):c("Turret limiter −",TU,"turret_limiter_rel_decrease"),
 ("L","a3"):c("Turret limiter toggle",TU,"turret_limiter_toggle"),
 ("L","a4"):c("Change turret position",TU,"turret_change_position"),
 ("R","a1"):c("Select target under reticle",TA,"v_target_under_reticle"),
 ("R","a2"):c("Next hostile",TA,"v_target_cycle_hostile_fwd"),
 ("R","a3"):c("Next attacker",TA,"v_target_cycle_attacker_fwd"),
 ("R","a4"):c("Clear target",T,"v_target_unlock"),
 ("R","b1"):c("Next remote turret",TM,"turret_remote_cycle_next"),
 ("R","b2"):c("Previous remote turret",TM,"turret_remote_cycle_prev"),
},
"Turret Shift": {
 ("R","top"):c("Turret recenter",TU,"turret_recenter"),
 ("R","side"):c("Turret gyro mode",TM,"turret_gyromode"),
 ("R","b5"):c("Turret ESP toggle",TU,"turret_esp_toggle"),
 ("R","b1"):c("Next remote turret",TM,"turret_remote_cycle_next"),
 ("R","b2"):c("Previous remote turret",TM,"turret_remote_cycle_prev"),
 ("R","b3"):c("Exit remote turret",TM,"turret_remote_exit"),
},
}
# Six-degree movement keeps identical controls across layers.
AXIS_COMMANDS = {
 ("L","x"):(c("Strafe lateral",M,"v_strafe_lateral",True),),
 ("L","y"):(c("Strafe forward / reverse",M,"v_strafe_longitudinal",True),),
 ("L","twist"):(c("Strafe vertical",M,"v_strafe_vertical",True),),
 ("R","x"):(c("Yaw",M,"v_yaw",True), c("Turret yaw",TM,"turret_yaw")),
 ("R","y"):(c("Pitch",M,"v_pitch",True), c("Turret pitch",TM,"turret_pitch")),
 ("R","twist"):(c("Roll",M,"v_roll",True),),
}
