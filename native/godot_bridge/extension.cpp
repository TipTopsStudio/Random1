#include "gsc.hpp"

#include <godot_cpp/classes/dir_access.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <algorithm>
#include <stdexcept>

void register_sunset_monitor();

namespace {

using namespace godot;

std::string utf8(const String &value) {
    const auto bytes = value.utf8();
    return {bytes.get_data(), static_cast<size_t>(bytes.length())};
}

String gd(const std::string &value) { return String::utf8(value.data(), value.size()); }

Variant godot_value(const t6::Value &value) {
    if (auto integer = std::get_if<int32_t>(&value)) return *integer;
    if (auto real = std::get_if<double>(&value)) return *real;
    if (auto text = std::get_if<std::string>(&value)) return gd(*text);
    if (auto vector = std::get_if<t6::Vector>(&value)) return Vector3(vector->x, vector->y, vector->z);
    if (auto function = std::get_if<t6::FunctionRef>(&value)) {
        Dictionary result;
        result["script"] = gd(function->path);
        result["function"] = gd(function->name);
        return result;
    }
    if (auto array = std::get_if<t6::ArrayRef>(&value)) {
        Dictionary result;
        result["array_id"] = static_cast<int64_t>(array->id);
        return result;
    }
    if (auto object = std::get_if<t6::StructRef>(&value)) {
        Dictionary result;
        result["struct_id"] = static_cast<int64_t>(object->id);
        return result;
    }
    if (auto handle = std::get_if<t6::Entity>(&value)) {
        Dictionary result;
        result["entity_id"] = int64_t{static_cast<int64_t>(handle->id)};
        return result;
    }
    return {};
}

t6::Value script_value(const Variant &value) {
    switch (value.get_type()) {
        case Variant::NIL: return {};
        case Variant::BOOL: return int32_t{static_cast<bool>(value)};
        case Variant::INT: {
            const auto integer = static_cast<int64_t>(value);
            if (integer < INT32_MIN || integer > INT32_MAX) throw std::runtime_error("Integer outside 32-bit GSC range");
            return static_cast<int32_t>(integer);
        }
        case Variant::FLOAT: return static_cast<double>(value);
        case Variant::STRING: return utf8(value);
        case Variant::VECTOR3: {
            const Vector3 vector = value;
            return t6::Vector{vector.x, vector.y, vector.z};
        }
        case Variant::DICTIONARY: {
            Dictionary handle = value;
            if (handle.has("entity_id") && handle["entity_id"].get_type() == Variant::INT) {
                auto id = static_cast<int64_t>(handle["entity_id"]);
                if (id > 0) return t6::Entity{static_cast<uint64_t>(id)};
            }
            break;
        }
        default: break;
    }
    throw std::runtime_error("Unsupported Godot Variant for GSC");
}

class T6Runtime : public RefCounted {
    GDCLASS(T6Runtime, RefCounted)

    t6::Runtime runtime_{[](const std::string &message) { UtilityFunctions::print(gd(message)); }};
    Array import_errors_;
    bool has_import_errors_ = false;
    uint64_t source_bytes_ = 0;
    size_t directories_ = 0;

    static Dictionary diagnostic(const char *phase, const String &path, int line, const String &message) {
        Dictionary result;
        result["phase"] = phase;
        result["path"] = path;
        result["line"] = line;
        result["message"] = message;
        return result;
    }

    void discover(t6::Runtime &library, const String &root, const String &relative, int depth) {
        const auto location = relative.is_empty() ? root : root.path_join(relative);
        if (depth > 48 || ++directories_ > 8192 || library.discovered() >= 8192) {
            import_errors_.push_back(diagnostic("import", location, 0, "Directory or script count limit exceeded"));
            return;
        }
        auto directory = DirAccess::open(location);
        if (directory.is_null()) {
            import_errors_.push_back(diagnostic("import", location, 0, "Could not open directory"));
            return;
        }
        for (const String &file : directory->get_files()) {
            if (file.get_extension().to_lower() != "gsc" || directory->is_link(file)) continue;
            const auto path = location.path_join(file);
            const auto key = utf8(relative.path_join(file));
            if (library.has_source(key)) {
                import_errors_.push_back(diagnostic("import", path, 0, "Duplicate script path " + gd(key)));
                continue;
            }
            if (library.discovered() >= 8192) {
                import_errors_.push_back(diagnostic("import", location, 0, "Script count limit exceeded"));
                return;
            }
            auto stream = FileAccess::open(path, FileAccess::READ);
            if (stream.is_null() || stream->get_length() > 1024 * 1024) {
                import_errors_.push_back(diagnostic("import", path, 0, "Unreadable file or source exceeds 1 MiB"));
                continue;
            }
            if (source_bytes_ + stream->get_length() > 64ULL * 1024 * 1024) {
                import_errors_.push_back(diagnostic("import", path, 0, "Source library exceeds 64 MiB"));
                return;
            }
            const auto data = stream->get_buffer(stream->get_length());
            if (static_cast<uint64_t>(data.size()) != stream->get_length()) {
                import_errors_.push_back(diagnostic("import", path, 0, "Could not read the complete source file"));
                continue;
            }
            source_bytes_ += static_cast<uint64_t>(data.size());
            if (data.size() == 0) library.set_source(key, {});
            else library.set_source(key,
                                    {reinterpret_cast<const char *>(data.ptr()), static_cast<size_t>(data.size())});
        }
        for (const String &child : directory->get_directories()) {
            if (child.begins_with(".") || directory->is_link(child)) continue;
            discover(library, root, relative.path_join(child), depth + 1);
        }
    }

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("initialize", "profile"), &T6Runtime::initialize, DEFVAL("t6"));
        ClassDB::bind_method(D_METHOD("load_directory", "path"), &T6Runtime::load_directory);
        ClassDB::bind_method(D_METHOD("append_directory", "path"), &T6Runtime::append_directory);
        ClassDB::bind_method(D_METHOD("add_source", "path", "source"), &T6Runtime::add_source);
        ClassDB::bind_method(D_METHOD("compile_all"), &T6Runtime::compile_all);
        ClassDB::bind_method(D_METHOD("link_all"), &T6Runtime::link_all);
        ClassDB::bind_method(D_METHOD("execute", "path", "function", "arguments", "entity_id"),
                             &T6Runtime::execute, DEFVAL(Array()), DEFVAL(1));
        ClassDB::bind_method(D_METHOD("tick", "seconds", "budget"), &T6Runtime::tick, DEFVAL(10000));
        ClassDB::bind_method(D_METHOD("stop"), &T6Runtime::stop);
        ClassDB::bind_method(D_METHOD("create_entity"), &T6Runtime::create_entity);
        ClassDB::bind_method(D_METHOD("destroy_entity", "entity_id"), &T6Runtime::destroy_entity);
        ClassDB::bind_method(D_METHOD("set_field", "entity_id", "field", "value"), &T6Runtime::set_field);
        ClassDB::bind_method(D_METHOD("get_field", "entity_id", "field"), &T6Runtime::get_field);
        ClassDB::bind_method(D_METHOD("set_dvar", "name", "value"), &T6Runtime::set_dvar);
        ClassDB::bind_method(D_METHOD("get_dvar", "name"), &T6Runtime::get_dvar);
        ClassDB::bind_method(D_METHOD("notify_entity", "entity_id", "event", "payload"), &T6Runtime::notify_entity, DEFVAL(Array()));
        ClassDB::bind_method(D_METHOD("active_threads"), &T6Runtime::active_threads);
        ClassDB::bind_method(D_METHOD("inspect_threads"), &T6Runtime::inspect_threads);
        ClassDB::bind_method(D_METHOD("set_limits", "options"), &T6Runtime::set_limits);
        ClassDB::bind_method(D_METHOD("report"), &T6Runtime::report);
    }

public:
    bool initialize(const String &profile) {
        if (profile != "t6") return false;
        runtime_ = t6::Runtime([](const std::string &message) { UtilityFunctions::print(gd(message)); });
        import_errors_.clear();
        has_import_errors_ = false;
        source_bytes_ = 0;
        directories_ = 0;
        return true;
    }

    int64_t load_directory(const String &path) {
        initialize("t6");
        return append_directory(path);
    }

    int64_t append_directory(const String &path) {
        const auto errors = import_errors_.size();
        discover(runtime_, path, {}, 0);
        has_import_errors_ = has_import_errors_ || import_errors_.size() != errors;
        return runtime_.discovered();
    }

    void add_source(const String &path, const String &source) { runtime_.set_source(utf8(path), utf8(source)); }
    bool compile_all() { return runtime_.compile() && !has_import_errors_; }
    bool link_all() { return runtime_.link() && !has_import_errors_; }

    int64_t execute(const String &path, const String &function, const Array &arguments, int64_t id) {
        try {
            if (arguments.size() > 256) throw std::runtime_error("Too many arguments");
            t6::Values values;
            for (int64_t index = 0; index < arguments.size(); ++index) values.push_back(script_value(arguments[index]));
            return runtime_.execute(utf8(path), utf8(function), values, {static_cast<uint64_t>(id)});
        } catch (const std::exception &error) {
            import_errors_.push_back(diagnostic("execute", path, 0, gd(error.what())));
            return 0;
        }
    }

    void tick(double seconds, int64_t budget) {
        runtime_.tick(seconds, static_cast<size_t>(std::clamp<int64_t>(budget, 0, 1000000)));
    }

    void stop() { runtime_.stop(); }
    int64_t create_entity() { return runtime_.create_entity().id; }
    bool destroy_entity(int64_t id) { return runtime_.destroy({static_cast<uint64_t>(id)}); }
    int64_t active_threads() const { return runtime_.active_threads(); }

    Array inspect_threads() const {
        Array result;
        for (const auto &thread : runtime_.inspect_threads()) {
            Dictionary entry;
            entry["id"] = static_cast<int64_t>(thread.id);
            entry["state"] = gd(thread.state);
            entry["event"] = gd(thread.event);
            Array frames;
            for (const auto &frame : thread.frames) {
                Dictionary frame_entry;
                frame_entry["path"] = gd(frame.path);
                frame_entry["function"] = gd(frame.function);
                frame_entry["line"] = frame.line;
                frame_entry["entity_id"] = static_cast<int64_t>(frame.receiver.id);
                Dictionary locals;
                for (const auto &[name, value] : frame.locals) locals[gd(name)] = godot_value(value);
                frame_entry["locals"] = locals;
                frames.push_back(frame_entry);
            }
            entry["frames"] = frames;
            result.push_back(entry);
        }
        return result;
    }

    bool notify_entity(int64_t id, const String &event, const Array &payload) {
        try {
            if (payload.size() > 256) throw std::runtime_error("Too many event arguments");
            t6::Values values;
            for (int64_t index = 0; index < payload.size(); ++index) values.push_back(script_value(payload[index]));
            return runtime_.notify({static_cast<uint64_t>(id)}, utf8(event), values);
        } catch (const std::exception &error) {
            import_errors_.push_back(diagnostic("event", event, 0, gd(error.what())));
            return false;
        }
    }

    bool set_field(int64_t id, const String &name, const Variant &value) {
        try {
            return runtime_.set_field({static_cast<uint64_t>(id)}, utf8(name), script_value(value));
        } catch (const std::exception &error) {
            import_errors_.push_back(diagnostic("entity", name, 0, gd(error.what())));
            return false;
        }
    }

    bool set_dvar(const String &name, const Variant &value) {
        try {
            return runtime_.set_dvar(utf8(name), script_value(value));
        } catch (const std::exception &error) {
            import_errors_.push_back(diagnostic("dvar", name, 0, gd(error.what())));
            return false;
        }
    }

    String get_dvar(const String &name) const { return gd(runtime_.get_dvar(utf8(name))); }

    Variant get_field(int64_t id, const String &name) {
        try {
            return godot_value(runtime_.get_field({static_cast<uint64_t>(id)}, utf8(name)));
        } catch (const std::exception &error) {
            import_errors_.push_back(diagnostic("entity", name, 0, gd(error.what())));
            return {};
        }
    }

    bool set_limits(const Dictionary &options) {
        auto limits = runtime_.limits;
        const std::pair<const char *, size_t t6::Limits::*> keys[] = {
            {"threads", &t6::Limits::threads}, {"frames", &t6::Limits::frames},
            {"stack", &t6::Limits::stack}, {"fields", &t6::Limits::fields},
            {"string_bytes", &t6::Limits::string_bytes}, {"heap_items", &t6::Limits::heap_items},
            {"instructions_per_thread", &t6::Limits::instructions_per_thread}
        };
        int matched = 0;
        for (const auto &[name, field] : keys) {
            if (!options.has(name)) continue;
            const Variant value = options[name];
            if (value.get_type() != Variant::INT) return false;
            const auto amount = static_cast<int64_t>(value);
            if (amount < 1 || amount > 10000000) return false;
            limits.*field = static_cast<size_t>(amount);
            ++matched;
        }
        if (matched != options.size()) return false;
        runtime_.limits = limits;
        return true;
    }

    Dictionary report() const {
        Array diagnostics = import_errors_.duplicate();
        for (const auto &item : runtime_.diagnostics()) {
            auto entry = diagnostic(item.phase.c_str(), gd(item.path), item.line, gd(item.message));
            PackedStringArray stack;
            for (const auto &frame : item.stack) stack.push_back(gd(frame));
            entry["stack"] = stack;
            diagnostics.push_back(entry);
        }

        Dictionary scripts;
        for (const auto &[path, module] : runtime_.modules()) {
            PackedStringArray names;
            PackedStringArray imports;
            for (const auto &function : module.functions) names.push_back(gd(function.first));
            for (const auto &import : module.imports) imports.push_back(gd(import));
            Dictionary info;
            info["functions"] = names;
            info["imports"] = imports;
            info["linked"] = runtime_.is_linked(path);
            scripts[gd(path)] = info;
        }

        Array outcomes;
        for (const auto &item : runtime_.outcomes()) {
            Dictionary entry;
            entry["id"] = static_cast<int64_t>(item.id);
            entry["state"] = gd(item.state);
            entry["result"] = godot_value(item.result);
            outcomes.push_back(entry);
        }

        Dictionary result;
        result["diagnostics"] = diagnostics;
        result["scripts"] = scripts;
        result["discovered"] = static_cast<int64_t>(runtime_.discovered());
        result["compiled"] = static_cast<int64_t>(runtime_.modules().size());
        result["linked"] = static_cast<int64_t>(runtime_.linked_scripts());
        result["active_threads"] = static_cast<int64_t>(runtime_.active_threads());
        result["outcomes"] = outcomes;
        return result;
    }
};

void initialize_extension(ModuleInitializationLevel level) {
    if (level == MODULE_INITIALIZATION_LEVEL_SCENE) {
        GDREGISTER_CLASS(T6Runtime);
        register_sunset_monitor();
    }
}
void terminate_extension(ModuleInitializationLevel) {}

} // namespace

extern "C" GDExtensionBool GDE_EXPORT t6_runtime_init(
    GDExtensionInterfaceGetProcAddress address, GDExtensionClassLibraryPtr library,
    GDExtensionInitialization *initialization) {
    godot::GDExtensionBinding::InitObject init(address, library, initialization);
    init.register_initializer(initialize_extension);
    init.register_terminator(terminate_extension);
    init.set_minimum_library_initialization_level(godot::MODULE_INITIALIZATION_LEVEL_SCENE);
    return init.init();
}

