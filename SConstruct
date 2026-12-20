env = SConscript("third_party/godot-cpp/SConstruct")
env.Append(LIBS=["dxgi"])
env.Append(CPPPATH=["native"])
env.Append(CXXFLAGS=["-std=c++17"])
target = "build/dll/t6" + env["suffix"] + ".dll"
objects = []
for source in Glob("native/*.cpp") + Glob("native/godot_bridge/*.cpp"):
    object_path = "build/obj/" + env["target"] + "/" + str(source).replace("\\", "/")
    objects += env.SharedObject(target=object_path[:-4] + env["SHOBJSUFFIX"], source=source)
library = env.SharedLibrary(target=target, source=objects)
Default(library)

