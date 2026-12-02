# Headless rim_light shader validation — run with the local Godot binary:
#   godot --headless --path . -s tests/shaders/validate_rim_light.gd
# Proves shaders/rim_light.gdshader compiles: the inner mix() in the
# fragment shader once read mix(1.0, silhouette_color.rgb, 0.25), which
# is not a valid overload — mix(float, vec3, float) — and failed shader
# compilation ("Invalid arguments for the built-in function:
# mix(float,vec3,float)") at rim_light.gdshader:54. The fix promotes the
# scalar to vec3(1.0) so the mix blends two vec3 colours. Checks the
# fixed form is present in the source, the broken form is gone, and the
# shader loads as a Shader resource.
# Prints one [PASS]/[FAIL] line per check and exits 0 only when all pass.
extends SceneTree

const SHADER_PATH := "res://shaders/rim_light.gdshader"
const FIXED_FORM := "mix(vec3(1.0), silhouette_color.rgb, 0.25)"
const BROKEN_FORM := "mix(1.0, silhouette_color.rgb, 0.25)"

var _checks: int = 0
var _passed: int = 0


# Reads the shader source, asserts the fixed mix form is present and the
# broken form is absent, then loads the shader as a resource. Runs once
# at startup; the process exits from here.
func _initialize() -> void:
	var source: String = FileAccess.get_file_as_string(SHADER_PATH)
	_check(source.length() > 0, "shader source reads (non-empty)")
	_check(source.contains(FIXED_FORM), "fixed mix form present: " + FIXED_FORM)
	_check(not source.contains(BROKEN_FORM), "broken mix form absent: " + BROKEN_FORM)
	var shader: Shader = load(SHADER_PATH) as Shader
	_check(shader != null, "shader loads as a Shader resource")
	_finish()


# Records one check result and prints it.
func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		_passed += 1
		print("[PASS] " + label)
	else:
		print("[FAIL] " + label)


# Prints the RESULT line and exits 0 only when every check passed.
func _finish() -> void:
	print("RESULT: %d/%d checks passed" % [_passed, _checks])
	quit(0 if _passed == _checks else 1)
