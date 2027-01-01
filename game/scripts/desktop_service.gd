extends RefCounted
## Helper exit codes form a stable contract with native/MilkyDesk.cpp.
enum Startup { OFF=40, ON, MOVED, FAILED, CONFLICT, UNAVAILABLE }

static func helper_path()->String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://../dist/MilkyDesk.exe").simplify_path()
	return OS.get_executable_path().get_base_dir().path_join("MilkyDesk.exe")

static func startup(helper:String,command:String,production:bool)->int:
	# Never read or change login items from a development build, probe or test profile.
	if not production:
		return Startup.UNAVAILABLE
	if OS.get_name()!="Windows" or DisplayServer.get_name()=="headless":
		return Startup.UNAVAILABLE
	if not FileAccess.file_exists(helper) or OS.get_executable_path().get_file().to_lower()!="milkyfrog.exe":
		return Startup.FAILED
	var result:=OS.execute(helper,["startup",command])
	return result if result in [Startup.ON,Startup.OFF,Startup.MOVED,Startup.CONFLICT] else Startup.FAILED
