#include "frontend.hpp"

#include <algorithm>
#include <cmath>
#include <limits>
#include <locale>
#include <set>
#include <sstream>
#include <utility>

namespace t6 {
namespace {

using Error = std::runtime_error;

int32_t integer(const Value &value) {
    if (auto number = std::get_if<int32_t>(&value)) return *number;
    throw Error("Expected integer, got " + describe(value));
}

double numeric(const Value &value) {
    if (auto number = std::get_if<double>(&value)) return *number;
    return integer(value);
}

bool number(const Value &value) {
    return std::holds_alternative<int32_t>(value) || std::holds_alternative<double>(value);
}

Entity entity(const Value &value) {
    if (auto handle = std::get_if<Entity>(&value)) return *handle;
    throw Error("Expected entity, got " + describe(value));
}

const std::string &string_value(const Value &value) {
    if (const auto *text = std::get_if<std::string>(&value)) return *text;
    throw Error("Expected string, got " + describe(value));
}

double dvar_number(const std::string &value) {
    std::istringstream stream(value);
    stream.imbue(std::locale::classic());
    double result = 0;
    if (!(stream >> result) || !std::isfinite(result)) return 0;
    return result;
}

Vector vector_value(const Value &value) {
    if (auto vector = std::get_if<Vector>(&value)) return *vector;
    throw Error("Expected vector, got " + describe(value));
}

bool truth(const Value &value) {
    if (std::holds_alternative<std::monostate>(value)) return false;
    if (number(value)) return numeric(value) != 0;
    throw Error("Expected a numeric condition, got " + describe(value));
}

int32_t signed_bits(uint32_t value) {
    const int64_t wide = value;
    return static_cast<int32_t>(wide > INT32_MAX ? wide - (int64_t{1} << 32) : wide);
}

Value unary(const std::string &op, const Value &value) {
    if (op == "!") return int32_t{!truth(value)};
    if (op == "bool") return int32_t{truth(value)};
    if (op == "~") return signed_bits(~static_cast<uint32_t>(integer(value)));
    numeric(value);
    if (op == "+") return value;
    if (auto whole = std::get_if<int32_t>(&value)) return signed_bits(0u - static_cast<uint32_t>(*whole));
    return -numeric(value);
}

Value binary(const std::string &op, const Value &left, const Value &right) {
    if (op == "==" || op == "!=") {
        const bool equal = number(left) && number(right) ? numeric(left) == numeric(right) : left == right;
        return int32_t{op == "==" ? equal : !equal};
    }
    if (op == "+" && (std::holds_alternative<std::string>(left) || std::holds_alternative<std::string>(right))) {
        return describe(left) + describe(right);
    }
    if (op == "&" || op == "|" || op == "^" || op == "<<" || op == ">>" || op == "%") {
        const auto a = integer(left);
        const auto b = integer(right);
        if (op == "&") return signed_bits(static_cast<uint32_t>(a) & static_cast<uint32_t>(b));
        if (op == "|") return signed_bits(static_cast<uint32_t>(a) | static_cast<uint32_t>(b));
        if (op == "^") return signed_bits(static_cast<uint32_t>(a) ^ static_cast<uint32_t>(b));
        if (op == "%") {
            if (b == 0) throw Error("Modulo by zero");
            return static_cast<int32_t>(static_cast<int64_t>(a) % b);
        }
        if (b < 0 || b >= 32) throw Error("Shift count outside 0..31");
        if (op == "<<") return signed_bits(static_cast<uint32_t>(a) << b);
        const uint32_t bits = a < 0 ? ~(~static_cast<uint32_t>(a) >> b) : static_cast<uint32_t>(a) >> b;
        return signed_bits(bits);
    }

    if (auto v = std::get_if<Vector>(&left)) {
        if (auto w = std::get_if<Vector>(&right)) {
            if (op == "+") return Vector{v->x + w->x, v->y + w->y, v->z + w->z};
            if (op == "-") return Vector{v->x - w->x, v->y - w->y, v->z - w->z};
        }
        if (op == "*" && number(right)) {
            const double scale = numeric(right);
            return Vector{v->x * scale, v->y * scale, v->z * scale};
        }
    }
    const double a = numeric(left);
    const double b = numeric(right);
    if (op == "<") return int32_t{a < b};
    if (op == ">") return int32_t{a > b};
    if (op == "<=") return int32_t{a <= b};
    if (op == ">=") return int32_t{a >= b};
    if (op == "/" && b == 0) throw Error("Division by zero");
    if (std::holds_alternative<int32_t>(left) && std::holds_alternative<int32_t>(right)) {
        const int64_t x = integer(left);
        const int64_t y = integer(right);
        if (op == "+") return signed_bits(static_cast<uint32_t>(x + y));
        if (op == "-") return signed_bits(static_cast<uint32_t>(x - y));
        if (op == "*") return signed_bits(static_cast<uint32_t>(x * y));
        return signed_bits(static_cast<uint32_t>(x / y));
    }
    if (op == "+") return a + b;
    if (op == "-") return a - b;
    if (op == "*") return a * b;
    return a / b;
}

void arity(const Values &args, size_t count) {
    if (args.size() != count) throw Error("Expected " + std::to_string(count) + " arguments");
}

std::string arguments(const Values &args) {
    std::string result;
    for (const auto &arg : args) {
        if (!result.empty()) result += ", ";
        result += describe(arg).substr(0, 128);
    }
    return result;
}

} // namespace

std::string describe(const Value &value) {
    if (auto whole = std::get_if<int32_t>(&value)) return std::to_string(*whole);
    if (auto real = std::get_if<double>(&value)) return std::to_string(*real);
    if (auto text = std::get_if<std::string>(&value)) return *text;
    if (auto handle = std::get_if<Entity>(&value)) return "entity " + std::to_string(handle->id);
    if (auto function = std::get_if<FunctionRef>(&value)) return function->path + "::" + function->name;
    if (auto array = std::get_if<ArrayRef>(&value)) return "array " + std::to_string(array->id);
    if (auto object = std::get_if<StructRef>(&value)) return "struct " + std::to_string(object->id);
    if (auto vector = std::get_if<Vector>(&value)) {
        return "(" + std::to_string(vector->x) + ", " + std::to_string(vector->y) + ", " + std::to_string(vector->z) + ")";
    }
    return "undefined";
}

std::string symbol_name(std::string name) {
    for (auto &ch : name) {
        if (ch >= 'A' && ch <= 'Z') ch = static_cast<char>(ch + ('a' - 'A'));
    }
    return name;
}

std::string script_path(std::string path) {
    path = symbol_name(std::move(path));
    std::replace(path.begin(), path.end(), '\\', '/');
    if (path.size() > 4 && path.compare(path.size() - 4, 4, ".gsc") == 0) path.resize(path.size() - 4);
    return path;
}

Runtime::Runtime(Output output) {
    entities_.try_emplace(1);
    entities_.try_emplace(2);
    register_native("isdefined", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        return int32_t{!std::holds_alternative<std::monostate>(args[0])};
    });
    register_native("abs", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        if (auto whole = std::get_if<int32_t>(&args[0])) {
            if (*whole == INT32_MIN) throw Error("Integer absolute value overflow");
            return static_cast<int32_t>(std::abs(*whole));
        }
        return std::abs(numeric(args[0]));
    });
    register_native("sqrt", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        if (numeric(args[0]) < 0) throw Error("Square root of negative number");
        return std::sqrt(numeric(args[0]));
    });
    register_native("isarray", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        return int32_t{std::holds_alternative<ArrayRef>(args[0])};
    });
    register_native("isstring", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        return int32_t{std::holds_alternative<std::string>(args[0])};
    });
    register_native("spawnstruct", [](Runtime &runtime, const Values &args) -> Value {
        arity(args, 0);
        return StructRef{runtime.make_array().id};
    });
    register_native("setdvar", [](Runtime &runtime, const Values &args) -> Value {
        arity(args, 2);
        if (!runtime.set_dvar(string_value(args[0]), args[1])) throw Error("Invalid dvar name, value or capacity");
        return {};
    });
    register_native("getdvar", [](Runtime &runtime, const Values &args) -> Value {
        arity(args, 1);
        return runtime.get_dvar(string_value(args[0]));
    });
    register_native("getdvarint", [](Runtime &runtime, const Values &args) -> Value {
        arity(args, 1);
        const auto value = dvar_number(runtime.get_dvar(string_value(args[0])));
        if (value >= static_cast<double>(INT32_MAX) + 1.0 || value <= static_cast<double>(INT32_MIN) - 1.0) return int32_t{0};
        return static_cast<int32_t>(value);
    });
    register_native("getdvarfloat", [](Runtime &runtime, const Values &args) -> Value {
        arity(args, 1);
        return dvar_number(runtime.get_dvar(string_value(args[0])));
    });
    register_native("distancesquared", [](Runtime &, const Values &args) -> Value {
        arity(args, 2);
        const Vector a = vector_value(args[0]);
        const Vector b = vector_value(args[1]);
        const double x = a.x - b.x, y = a.y - b.y, z = a.z - b.z;
        return x * x + y * y + z * z;
    });
    register_native("distance2d", [](Runtime &, const Values &args) -> Value {
        arity(args, 2);
        const Vector a = vector_value(args[0]);
        const Vector b = vector_value(args[1]);
        return std::hypot(a.x - b.x, a.y - b.y);
    });
    register_native("distance2dsquared", [](Runtime &, const Values &args) -> Value {
        arity(args, 2);
        const Vector a = vector_value(args[0]);
        const Vector b = vector_value(args[1]);
        const double x = a.x - b.x, y = a.y - b.y;
        return x * x + y * y;
    });
    register_native("length", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        const Vector v = vector_value(args[0]);
        return std::hypot(v.x, v.y, v.z);
    });
    register_native("lengthsquared", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        const Vector v = vector_value(args[0]);
        return v.x * v.x + v.y * v.y + v.z * v.z;
    });
    register_native("length2d", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        const Vector v = vector_value(args[0]);
        return std::hypot(v.x, v.y);
    });
    register_native("anglestoforward", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        const Vector a = vector_value(args[0]);
        constexpr double deg2rad = 3.14159265358979323846 / 180.0;
        const double sp = std::sin(a.x * deg2rad), cp = std::cos(a.x * deg2rad);
        const double sy = std::sin(a.y * deg2rad), cy = std::cos(a.y * deg2rad);
        return Vector{cp * cy, cp * sy, -sp};
    });
    register_native("anglestoright", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        const Vector a = vector_value(args[0]);
        constexpr double deg2rad = 3.14159265358979323846 / 180.0;
        const double sp = std::sin(a.x * deg2rad), cp = std::cos(a.x * deg2rad);
        const double sy = std::sin(a.y * deg2rad), cy = std::cos(a.y * deg2rad);
        const double sr = std::sin(a.z * deg2rad), cr = std::cos(a.z * deg2rad);
        return Vector{-sr * sp * cy + cr * sy, -sr * sp * sy - cr * cy, -sr * cp};
    });
    register_native("anglestoup", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        const Vector a = vector_value(args[0]);
        constexpr double deg2rad = 3.14159265358979323846 / 180.0;
        const double sp = std::sin(a.x * deg2rad), cp = std::cos(a.x * deg2rad);
        const double sy = std::sin(a.y * deg2rad), cy = std::cos(a.y * deg2rad);
        const double sr = std::sin(a.z * deg2rad), cr = std::cos(a.z * deg2rad);
        return Vector{cr * sp * cy + sr * sy, cr * sp * sy - sr * cy, cr * cp};
    });
    register_native("vectortoangles", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        const Vector v = vector_value(args[0]);
        constexpr double rad2deg = 180.0 / 3.14159265358979323846;
        if (v.x == 0.0 && v.y == 0.0) {
            return Vector{v.z > 0.0 ? 270.0 : (v.z < 0.0 ? 90.0 : 0.0), 0.0, 0.0};
        }
        double yaw = std::atan2(v.y, v.x) * rad2deg;
        if (yaw < 0.0) yaw += 360.0;
        double pitch = -std::atan2(v.z, std::hypot(v.x, v.y)) * rad2deg;
        if (pitch < 0.0) pitch += 360.0;
        return Vector{pitch, yaw, 0.0};
    });
    register_native("randomfloat", [](Runtime &runtime, const Values &args) -> Value {
        arity(args, 1);
        const double maximum = numeric(args[0]);
        if (maximum <= 0.0) return 0.0;
        return std::uniform_real_distribution<double>{0.0, maximum}(runtime.random_);
    });
    register_native("randomfloatrange", [](Runtime &runtime, const Values &args) -> Value {
        arity(args, 2);
        const double lo = numeric(args[0]);
        const double hi = numeric(args[1]);
        if (hi <= lo) return lo;
        return std::uniform_real_distribution<double>{lo, hi}(runtime.random_);
    });
    register_native("min", [](Runtime &, const Values &args) -> Value {
        arity(args, 2);
        return std::min(numeric(args[0]), numeric(args[1]));
    });
    register_native("max", [](Runtime &, const Values &args) -> Value {
        arity(args, 2);
        return std::max(numeric(args[0]), numeric(args[1]));
    });
    register_native("int", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        if (const auto *s = std::get_if<std::string>(&args[0])) return static_cast<int32_t>(dvar_number(*s));
        return static_cast<int32_t>(numeric(args[0]));
    });
    register_native("float", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        if (const auto *s = std::get_if<std::string>(&args[0])) return dvar_number(*s);
        return numeric(args[0]);
    });
    register_native("tolower", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        return symbol_name(string_value(args[0]));
    });
    register_native("isint", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        return int32_t{std::holds_alternative<int32_t>(args[0])};
    });
    register_native("isfloat", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        return int32_t{std::holds_alternative<double>(args[0])};
    });
    register_native("isvec", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        return int32_t{std::holds_alternative<Vector>(args[0])};
    });
    // BO2 entity / bot host built-ins (backed by entity fields readable/writable by the host scene)
    auto register_method = [&](const std::string &name, Native fn) {
        const auto key = symbol_name(name);
        native_methods_.insert(key);
        register_native(key, std::move(fn));
    };
    auto receiver_or_arg = [](Runtime &rt, const Values &args) -> Entity {
        if (!args.empty()) {
            if (const auto *e = std::get_if<Entity>(&args[0])) return *e;
            return Entity{0};
        }
        return rt.current_receiver();
    };
    register_native("addtestclient", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 0);
        const Entity bot = rt.create_entity();
        rt.set_field(bot, "_is_player", int32_t{1});
        rt.set_field(bot, "_is_ai", int32_t{1});
        rt.set_field(bot, "_is_alive", int32_t{1});
        rt.set_field(bot, "origin", Vector{});
        rt.set_field(bot, "angles", Vector{});
        rt.set_field(bot, "_weapon", std::string("an94_mp"));
        rt.set_field(bot, "_ammo_clip", int32_t{30});
        rt.set_field(bot, "_ammo_stock", int32_t{120});
        return bot;
    });
    register_method("isplayer", [receiver_or_arg](Runtime &rt, const Values &args) -> Value {
        const Entity e = receiver_or_arg(rt, args);
        if (!e.id) return int32_t{0};
        return int32_t{truth(rt.get_field(e, "_is_player"))};
    });
    register_method("isai", [receiver_or_arg](Runtime &rt, const Values &args) -> Value {
        const Entity e = receiver_or_arg(rt, args);
        if (!e.id) return int32_t{0};
        return int32_t{truth(rt.get_field(e, "_is_ai"))};
    });
    register_method("isalive", [receiver_or_arg](Runtime &rt, const Values &args) -> Value {
        const Entity e = receiver_or_arg(rt, args);
        if (!e.id) return int32_t{0};
        const auto v = rt.get_field(e, "_is_alive");
        return int32_t{std::holds_alternative<std::monostate>(v) ? 0 : truth(v)};
    });
    register_method("getentitynumber", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 0);
        return static_cast<int32_t>(rt.current_receiver().id);
    });
    register_method("getorigin", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 0);
        const auto v = rt.get_field(rt.current_receiver(), "origin");
        return std::holds_alternative<Vector>(v) ? v : Value{Vector{}};
    });
    register_method("setorigin", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 1);
        rt.set_field(rt.current_receiver(), "origin", vector_value(args[0]));
        return {};
    });
    register_method("getplayerangles", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 0);
        const auto v = rt.get_field(rt.current_receiver(), "angles");
        return std::holds_alternative<Vector>(v) ? v : Value{Vector{}};
    });
    register_method("setplayerangles", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 1);
        rt.set_field(rt.current_receiver(), "angles", vector_value(args[0]));
        return {};
    });
    register_method("geteye", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 0);
        const auto eye = rt.get_field(rt.current_receiver(), "_eye");
        if (std::holds_alternative<Vector>(eye)) return eye;
        const auto org = rt.get_field(rt.current_receiver(), "origin");
        Vector p = std::holds_alternative<Vector>(org) ? std::get<Vector>(org) : Vector{};
        p.z += 60.0;
        return p;
    });
    register_method("getvelocity", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 0);
        const auto v = rt.get_field(rt.current_receiver(), "_velocity");
        return std::holds_alternative<Vector>(v) ? v : Value{Vector{}};
    });
    register_method("getstance", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 0);
        const auto v = rt.get_field(rt.current_receiver(), "_stance");
        return std::holds_alternative<std::string>(v) ? v : Value{std::string("stand")};
    });
    register_method("setstance", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 1);
        rt.set_field(rt.current_receiver(), "_stance", string_value(args[0]));
        return {};
    });
    register_method("isonground", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 0);
        const auto v = rt.get_field(rt.current_receiver(), "_on_ground");
        return int32_t{std::holds_alternative<std::monostate>(v) ? 1 : truth(v)};
    });
    register_method("issprinting", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 0);
        return int32_t{truth(rt.get_field(rt.current_receiver(), "_sprinting"))};
    });
    register_method("isreloading", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 0);
        return int32_t{truth(rt.get_field(rt.current_receiver(), "_reloading"))};
    });
    register_method("allowattack", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 1);
        rt.set_field(rt.current_receiver(), "_bot_allow_attack", int32_t{truth(args[0])});
        return {};
    });
    register_method("allowsprint", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 1);
        rt.set_field(rt.current_receiver(), "_bot_allow_sprint", int32_t{truth(args[0])});
        return {};
    });
    register_method("pressads", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 1);
        rt.set_field(rt.current_receiver(), "_bot_ads", int32_t{truth(args[0])});
        return {};
    });
    register_method("setlookat", [](Runtime &rt, const Values &args) -> Value {
        if (args.empty()) throw Error("setlookat requires a target vector");
        rt.set_field(rt.current_receiver(), "_bot_lookat", vector_value(args[0]));
        return {};
    });
    register_method("clearlookat", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 0);
        rt.set_field(rt.current_receiver(), "_bot_lookat", Value{});
        return {};
    });
    register_method("addgoal", [](Runtime &rt, const Values &args) -> Value {
        if (args.empty()) throw Error("addgoal requires a target position");
        const Entity self = rt.current_receiver();
        rt.set_field(self, "_bot_goal", vector_value(args[0]));
        rt.set_field(self, "_bot_goal_radius", args.size() > 1 ? numeric(args[1]) : 32.0);
        rt.set_field(self, "_bot_goal_priority", args.size() > 2 ? integer(args[2]) : int32_t{1});
        rt.set_field(self, "_bot_goal_name", args.size() > 3 ? string_value(args[3]) : std::string{});
        rt.set_field(self, "_bot_has_goal", int32_t{1});
        return {};
    });
    register_method("getgoal", [](Runtime &rt, const Values &args) -> Value {
        const auto v = rt.get_field(rt.current_receiver(), "_bot_goal");
        if (!args.empty()) {
            const auto name = rt.get_field(rt.current_receiver(), "_bot_goal_name");
            if (!std::holds_alternative<std::string>(name) || std::get<std::string>(name) != string_value(args[0])) {
                return Value{};
            }
        }
        return v;
    });
    register_method("cancelgoal", [](Runtime &rt, const Values &args) -> Value {
        const Entity self = rt.current_receiver();
        if (!args.empty()) {
            const auto name = rt.get_field(self, "_bot_goal_name");
            if (!std::holds_alternative<std::string>(name) || std::get<std::string>(name) != string_value(args[0])) {
                return {};
            }
        }
        rt.set_field(self, "_bot_has_goal", int32_t{0});
        rt.set_field(self, "_bot_goal", Value{});
        rt.set_field(self, "_bot_goal_name", Value{});
        return {};
    });
    register_method("atgoal", [](Runtime &rt, const Values &args) -> Value {
        const Entity self = rt.current_receiver();
        if (!truth(rt.get_field(self, "_bot_has_goal"))) return int32_t{0};
        if (!args.empty()) {
            const auto name = rt.get_field(self, "_bot_goal_name");
            if (!std::holds_alternative<std::string>(name) || std::get<std::string>(name) != string_value(args[0])) {
                return int32_t{0};
            }
        }
        const auto goal = rt.get_field(self, "_bot_goal");
        const auto org = rt.get_field(self, "origin");
        if (!std::holds_alternative<Vector>(goal) || !std::holds_alternative<Vector>(org)) return int32_t{0};
        const Vector a = std::get<Vector>(org), b = std::get<Vector>(goal);
        const auto rad_val = rt.get_field(self, "_bot_goal_radius");
        const double radius = number(rad_val) ? numeric(rad_val) : 32.0;
        return int32_t{std::hypot(a.x - b.x, a.y - b.y, a.z - b.z) <= radius};
    });
    register_method("getcurrentweapon", [](Runtime &rt, const Values &args) -> Value {
        arity(args, 0);
        const auto v = rt.get_field(rt.current_receiver(), "_weapon");
        return std::holds_alternative<std::string>(v) ? v : Value{std::string("none")};
    });
    register_method("getweaponammoclip", [](Runtime &rt, const Values &args) -> Value {
        (void)args;
        const auto v = rt.get_field(rt.current_receiver(), "_ammo_clip");
        return number(v) ? Value{static_cast<int32_t>(numeric(v))} : Value{int32_t{0}};
    });
    register_method("getweaponammostock", [](Runtime &rt, const Values &args) -> Value {
        (void)args;
        const auto v = rt.get_field(rt.current_receiver(), "_ammo_stock");
        return number(v) ? Value{static_cast<int32_t>(numeric(v))} : Value{int32_t{0}};
    });
    register_native("vectorscale", [](Runtime &, const Values &args) -> Value {
        arity(args, 2);
        const Vector vector = vector_value(args[0]);
        const double scale = numeric(args[1]);
        return Vector{vector.x * scale, vector.y * scale, vector.z * scale};
    });
    register_native("randomintrange", [](Runtime &runtime, const Values &args) -> Value {
        arity(args, 2);
        const auto minimum = integer(args[0]);
        const auto maximum = integer(args[1]);
        if (maximum <= minimum) throw Error("Expected an increasing random range");
        return std::uniform_int_distribution<int32_t>{minimum, maximum - 1}(runtime.random_);
    });
    register_native("assert", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        if (!truth(args[0])) throw Error("Script assertion failed");
        return {};
    });
    register_native("isinarray", [](Runtime &runtime, const Values &args) -> Value {
        arity(args, 2);
        const auto *array = std::get_if<ArrayRef>(&args[0]);
        if (!array) throw Error("Expected an array");
        const auto &items = runtime.arrays_.at(array->id);
        return int32_t{std::any_of(items.begin(), items.end(), [&](const auto &entry) {
            return truth(binary("==", entry.second, args[1]));
        })};
    });
    register_native("floor", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        return std::floor(numeric(args[0]));
    });
    register_native("ceil", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        return std::ceil(numeric(args[0]));
    });
    register_native("distance", [](Runtime &, const Values &args) -> Value {
        arity(args, 2);
        const auto a = vector_value(args[0]);
        const auto b = vector_value(args[1]);
        return std::hypot(a.x - b.x, a.y - b.y, a.z - b.z);
    });
    register_native("vectordot", [](Runtime &, const Values &args) -> Value {
        arity(args, 2);
        const auto a = vector_value(args[0]);
        const auto b = vector_value(args[1]);
        return a.x * b.x + a.y * b.y + a.z * b.z;
    });
    register_native("vectornormalize", [](Runtime &, const Values &args) -> Value {
        arity(args, 1);
        const auto v = vector_value(args[0]);
        const double length = std::hypot(v.x, v.y, v.z);
        if (length == 0) return Vector{};
        return Vector{v.x / length, v.y / length, v.z / length};
    });
    register_native("gettime", [](Runtime &runtime, const Values &args) -> Value {
        arity(args, 0);
        const double milliseconds = std::fmod(runtime.clock_, 4294967.296) * 1000;
        const auto wrapped = static_cast<uint64_t>(milliseconds);
        return signed_bits(static_cast<uint32_t>(wrapped));
    });
    register_native("randomint", [](Runtime &runtime, const Values &args) -> Value {
        arity(args, 1);
        const auto maximum = integer(args[0]);
        if (maximum < 1) throw Error("Expected a positive random bound");
        return std::uniform_int_distribution<int32_t>{0, maximum - 1}(runtime.random_);
    });
    if (output) {
        register_native("println", [output = std::move(output)](Runtime &, const Values &args) -> Value {
            output(arguments(args));
            return {};
        });
    }
}

bool Runtime::set_dvar(const std::string &name, const Value &value) {
    if (name.empty() || name.size() > limits.string_bytes) return false;
    if (!number(value) && !std::holds_alternative<std::string>(value)) return false;
    validate(value);
    auto key = symbol_name(name);
    if (dvars_.size() >= limits.fields && !dvars_.count(key)) return false;
    dvars_.insert_or_assign(std::move(key), describe(value));
    return true;
}

std::string Runtime::get_dvar(const std::string &name) const {
    const auto value = dvars_.find(symbol_name(name));
    return value == dvars_.end() ? std::string{} : value->second;
}

void Runtime::set_source(std::string path, std::string source) {
    sources_.insert_or_assign(script_path(std::move(path)), std::move(source));
    compiled_ = false;
    linked_.clear();
}

bool Runtime::compile() {
    stop();
    diagnostics_.clear();
    modules_.clear();
    compiled_ = false;
    linked_.clear();
    for (const auto &[path, source] : sources_) {
        try {
            modules_.emplace(path, compile_source(source));
        } catch (const SourceError &error) {
            diagnostics_.push_back({"compile", path, error.line, error.what(), {}});
        }
    }
    compiled_ = true;
    return diagnostics_.empty();
}

bool Runtime::link() {
    linked_.clear();
    if (!compiled_) return false;
    diagnostics_.erase(std::remove_if(diagnostics_.begin(), diagnostics_.end(), [](const Diagnostic &diagnostic) {
        return diagnostic.phase != "compile";
    }), diagnostics_.end());

    std::map<std::string, std::set<std::string>> consumers;
    std::vector<std::string> invalid;
    for (const auto &[path, module] : modules_) {
        linked_.insert(path);
        const size_t before = diagnostics_.size();
        for (const auto &import : module.imports) {
            if (!modules_.count(import)) diagnostics_.push_back({"link", path, 0, "Missing include " + import, {}});
            else consumers[import].insert(path);
        }
        for (const auto &[name, function] : module.functions) {
            for (const auto &instruction : function.code) {
                if ((instruction.op != Op::call && instruction.op != Op::spawn &&
                     instruction.op != Op::function_ref) || instruction.name.empty()) continue;
                try {
                    const auto target = resolve(path, instruction.name);
                    if (target.function && path != target.path) consumers[target.path].insert(path);
                    if ((instruction.op == Op::spawn || instruction.op == Op::function_ref) && !target.function) {
                        throw Error("Expected script function " + instruction.name);
                    }
                    if (target.native && std::holds_alternative<int32_t>(instruction.value) &&
                        !native_methods_.count(target.name)) {
                        throw Error("Unsupported native method " + instruction.name);
                    }
                } catch (const Error &error) {
                    diagnostics_.push_back({"link", path, instruction.line, error.what(), {path + "::" + name}});
                }
            }
        }
        if (diagnostics_.size() != before) invalid.push_back(path);
    }
    for (size_t index = 0; index < invalid.size(); ++index) {
        const auto dependency = invalid[index];
        linked_.erase(dependency);
        auto callers = consumers.find(dependency);
        if (callers == consumers.end()) continue;
        for (const auto &caller : callers->second) {
            if (linked_.erase(caller)) {
                diagnostics_.push_back({"link", caller, 0, "Dependency failed to link: " + dependency, {}});
                invalid.push_back(caller);
            }
        }
    }
    return diagnostics_.empty();
}

void Runtime::register_native(std::string name, Native native) {
    if (!native) throw Error("Native callback is empty");
    natives_.insert_or_assign(symbol_name(std::move(name)), std::move(native));
    linked_.clear();
}

Runtime::Target Runtime::resolve(const std::string &path, const std::string &name) const {
    auto lookup = [&](const std::string &script, const std::string &symbol) -> Target {
        auto module = modules_.find(script);
        if (module == modules_.end()) return {};
        auto function = module->second.functions.find(symbol);
        if (function == module->second.functions.end()) return {};
        return {script, symbol, &function->second, nullptr};
    };
    auto separator = name.find("::");
    if (separator != std::string::npos) {
        const auto target = lookup(name.substr(0, separator), name.substr(separator + 2));
        if (target.function) return target;
        throw Error("Missing script function " + name);
    }
    if (auto target = lookup(path, name); target.function) return target;
    Target imported;
    for (const auto &dependency : modules_.at(path).imports) {
        auto candidate = lookup(dependency, name);
        if (!candidate.function) continue;
        if (imported.function && imported.function != candidate.function) throw Error("Ambiguous imported function " + name);
        imported = candidate;
    }
    if (imported.function) return imported;
    auto native = natives_.find(name);
    if (native != natives_.end()) return {path, name, nullptr, &native->second};
    throw Error("Unresolved function or unsupported native " + name);
}

Runtime::Frame Runtime::make_frame(const Target &target, const Values &args, Entity receiver, size_t base) {
    if (!entities_.count(receiver.id)) throw Error("Invalid receiver entity");
    const auto &parameters = target.function->parameters;
    if (args.size() > parameters.size()) throw Error("Too many arguments for " + target.name);
    Frame frame{target.path, target.name, target.function, 0, base, receiver, {}};
    for (size_t index = 0; index < parameters.size(); ++index) {
        Value value = index < args.size() ? args[index] : Value{};
        validate(value);
        frame.locals.emplace(parameters[index], std::move(value));
    }
    return frame;
}

uint64_t Runtime::start(const Target &target, const Values &args, Entity receiver) {
    if (threads_.size() >= limits.threads) throw Error("Thread limit exceeded");
    Thread thread{};
    thread.id = next_thread_++;
    thread.frames.push_back(make_frame(target, args, receiver, 0));
    const auto id = thread.id;
    threads_.push_back(std::move(thread));
    return id;
}

uint64_t Runtime::execute(const std::string &input, const std::string &name, const Values &args, Entity receiver) {
    const auto path = script_path(input);
    try {
        if (!is_linked(path)) throw Error("Script is not linked: " + path);
        const auto module = modules_.find(path);
        if (module == modules_.end()) throw Error("Unknown script " + path);
        const auto symbol = symbol_name(name);
        const auto function = module->second.functions.find(symbol);
        if (function == module->second.functions.end()) throw Error("No exported entry function " + name);
        return start({path, symbol, &function->second, nullptr}, args, receiver);
    } catch (const Error &error) {
        diagnostics_.push_back({"execute", path, 0, error.what(), {path + "::" + name}});
        return 0;
    }
}

void Runtime::validate(const Value &value) const {
    if (auto text = std::get_if<std::string>(&value); text && text->size() > limits.string_bytes) {
        throw Error("String length limit exceeded");
    }
    if (auto array = std::get_if<ArrayRef>(&value); array && !arrays_.count(array->id)) throw Error("Invalid array reference");
    if (auto object = std::get_if<StructRef>(&value); object && !arrays_.count(object->id)) throw Error("Invalid struct reference");
    if (auto real = std::get_if<double>(&value); real && !std::isfinite(*real)) throw Error("Non-finite numeric result");
    if (auto vector = std::get_if<Vector>(&value); vector &&
            !(std::isfinite(vector->x) && std::isfinite(vector->y) && std::isfinite(vector->z))) {
        throw Error("Non-finite vector component");
    }
    if (auto handle = std::get_if<Entity>(&value); handle && !entities_.count(handle->id)) throw Error("Invalid entity reference");
}

bool Runtime::step(Thread &thread) {
    auto &frame = thread.frames.back();
    const auto &instruction = frame.function->code.at(frame.ip++);
    auto pop = [&]() {
        Value value = std::move(thread.stack.back());
        thread.stack.pop_back();
        return value;
    };
    auto push = [&](Value value) {
        validate(value);
        if (thread.stack.size() >= limits.stack) throw Error("Operand stack limit exceeded");
        thread.stack.push_back(std::move(value));
    };

    auto array_key = [](const Value &value) -> ArrayKey {
        if (auto key = std::get_if<int32_t>(&value)) return *key;
        if (auto key = std::get_if<std::string>(&value)) return *key;
        throw Error("Expected integer or string array key");
    };
    auto array_items = [&](const Value &value) -> std::map<ArrayKey, Value> & {
        const auto *array = std::get_if<ArrayRef>(&value);
        if (!array || !arrays_.count(array->id)) throw Error("Expected array");
        return arrays_.at(array->id);
    };

    switch (instruction.op) {
        case Op::constant: push(instruction.value); break;
        case Op::load: {
            const auto &name = instruction.name;
            if (name == "self") push(frame.receiver);
            else if (name == "level") push(Entity{1});
            else if (name == "game") push(Entity{2});
            else {
                const auto local = frame.locals.find(name);
                push(local == frame.locals.end() ? Value{} : local->second);
            }
            break;
        }
        case Op::store:
            if (!frame.locals.count(instruction.name) && frame.locals.size() >= limits.fields) throw Error("Local limit exceeded");
            frame.locals.insert_or_assign(instruction.name, pop());
            break;
        case Op::field: {
            auto receiver = instruction.count ? thread.stack.back() : pop();
            if (std::holds_alternative<ArrayRef>(receiver)) {
                if (instruction.name != "size") throw Error("Unknown array field " + instruction.name);
                push(static_cast<int32_t>(array_items(receiver).size()));
            } else if (const auto *object = std::get_if<StructRef>(&receiver)) {
                const auto &fields = arrays_.at(object->id);
                const auto found = fields.find(instruction.name);
                push(found == fields.end() ? Value{} : found->second);
            } else if (const auto *vector = std::get_if<Vector>(&receiver)) {
                if (instruction.name == "x") push(vector->x);
                else if (instruction.name == "y") push(vector->y);
                else if (instruction.name == "z") push(vector->z);
                else throw Error("Unknown vector field " + instruction.name);
            } else {
                push(get_field(entity(receiver), instruction.name));
            }
            break;
        }
        case Op::make_array: push(make_array()); break;
        case Op::array_keys: {
            const auto &source = array_items(pop());
            if (heap_items_ >= limits.heap_items || source.size() >= limits.heap_items - heap_items_) {
                throw Error("Array heap limit exceeded while collecting foreach keys");
            }
            const auto keys = make_array();
            auto &items = arrays_.at(keys.id);
            int32_t offset = 0;
            for (const auto &entry : source) {
                items.emplace(offset++, std::visit([](const auto &key) -> Value { return key; }, entry.first));
                ++heap_items_;
            }
            push(keys);
            break;
        }
        case Op::index: {
            auto key = instruction.count ? thread.stack.back() : pop();
            auto receiver = instruction.count ? thread.stack[thread.stack.size() - 2] : pop();
            if (const auto *vector = std::get_if<Vector>(&receiver)) {
                const auto component = integer(key);
                if (component < 0 || component > 2) throw Error("Vector index outside 0..2");
                const double coordinates[] = {vector->x, vector->y, vector->z};
                push(coordinates[component]);
                break;
            }
            const auto &items = array_items(receiver);
            const auto found = items.find(array_key(key));
            push(found != items.end() ? found->second : Value{});
            break;
        }
        case Op::set_index: {
            auto value = pop();
            auto key = array_key(pop());
            auto &items = array_items(pop());
            set_heap_field(items, std::move(key), std::move(value));
            break;
        }
        case Op::vector: {
            const auto z = numeric(pop());
            const auto y = numeric(pop());
            push(Vector{numeric(pop()), y, z});
            break;
        }
        case Op::set_field: {
            auto value = pop();
            auto receiver = pop();
            if (const auto *object = std::get_if<StructRef>(&receiver)) {
                set_heap_field(arrays_.at(object->id), instruction.name, std::move(value));
            } else if (!set_field(entity(receiver), instruction.name, std::move(value))) {
                throw Error("Invalid entity or field limit exceeded");
            }
            break;
        }
        case Op::discard: pop(); break;
        case Op::duplicate: push(thread.stack.back()); break;
        case Op::unary: push(unary(instruction.name, pop())); break;
        case Op::binary: {
            auto rhs = pop();
            push(binary(instruction.name, pop(), rhs));
            break;
        }
        case Op::jump: frame.ip = instruction.count; break;
        case Op::branch: if (!truth(pop())) frame.ip = instruction.count; break;
        case Op::function_ref: {
            const auto target = resolve(frame.path, instruction.name);
            push(FunctionRef{target.path, target.name});
            break;
        }
        case Op::call:
        case Op::spawn: {
            Values args(instruction.count);
            for (auto it = args.rbegin(); it != args.rend(); ++it) *it = pop();
            Entity receiver = frame.receiver;
            if (std::holds_alternative<int32_t>(instruction.value)) {
                receiver = entity(args.front());
                args.erase(args.begin());
            }
            auto name = instruction.name;
            if (name.empty()) {
                const auto *reference = std::get_if<FunctionRef>(&args.front());
                if (!reference) throw Error("Expected a script function reference");
                name = reference->path + "::" + reference->name;
                args.erase(args.begin());
            }
            const auto target = resolve(frame.path, name);
            try {
                if (instruction.op == Op::spawn) {
                    if (!target.function) throw Error("Expected script function");
                    start(target, args, receiver);
                } else if (target.native) {
                    const Entity prev_receiver = current_receiver_;
                    current_receiver_ = receiver;
                    Value native_result;
                    try {
                        native_result = (*target.native)(*this, args);
                    } catch (...) {
                        current_receiver_ = prev_receiver;
                        throw;
                    }
                    current_receiver_ = prev_receiver;
                    push(std::move(native_result));
                } else {
                    if (thread.frames.size() >= limits.frames) throw Error("Call depth limit exceeded");
                    thread.frames.push_back(make_frame(target, args, receiver, thread.stack.size()));
                }
            } catch (const std::exception &error) {
                throw Error(name + "(" + arguments(args) + "): " + error.what());
            }
            break;
        }
        case Op::wait: {
            const auto seconds = numeric(pop());
            if (seconds < 0 || !std::isfinite(clock_ + seconds)) throw Error("Invalid wait duration");
            thread.wake = clock_ + seconds;
            thread.after_tick = ticks_ + 1;
            return false;
        }
        case Op::waittill:
        case Op::notify:
        case Op::endon: {
            Values payload(instruction.count);
            for (auto it = payload.rbegin(); it != payload.rend(); ++it) *it = pop();
            auto value = pop();
            const auto *event_name = std::get_if<std::string>(&value);
            if (!event_name) throw Error("Expected string event name");
            Event event{entity(pop()), *event_name};
            if (!entities_.count(event.entity.id)) throw Error("Invalid event entity");
            if (instruction.op == Op::waittill) {
                thread.subscription = std::move(event);
                thread.event_outputs = instruction.names;
                return false;
            }
            if (instruction.op == Op::notify) {
                notify(event.entity, event.name, payload);
            } else if (std::find(thread.cancellations.begin(), thread.cancellations.end(), event) == thread.cancellations.end()) {
                if (thread.cancellations.size() >= limits.fields) throw Error("Event subscription limit exceeded");
                thread.cancellations.push_back(std::move(event));
            }
            break;
        }
        case Op::ret: {
            auto value = pop();
            thread.stack.resize(frame.base);
            thread.frames.pop_back();
            if (thread.frames.empty()) {
                thread.completed = true;
                thread.result = std::move(value);
                return false;
            }
            push(std::move(value));
            break;
        }
    }
    return !thread.cancelled;
}

ArrayRef Runtime::make_array() {
    if (heap_items_ >= limits.heap_items) throw Error("Array heap limit exceeded");
    const auto id = next_array_++;
    arrays_.try_emplace(id);
    ++heap_items_;
    return {id};
}

void Runtime::finish(Thread &thread, std::string state) {
    outcomes_.push_back({thread.id, std::move(state), std::move(thread.result)});
    if (outcomes_.size() > 2048) outcomes_.pop_front();
}

void Runtime::tick(double seconds, size_t budget) {
    if (seconds < 0 || !std::isfinite(clock_ + seconds)) return;
    clock_ += seconds;
    ++ticks_;
    const size_t scheduled = threads_.size();
    for (size_t index = 0; index < scheduled && budget && !threads_.empty(); ++index) {
        auto current = threads_.begin();
        auto &thread = *current;
        if (thread.cancelled) {
            finish(thread, "cancelled");
            threads_.erase(current);
            continue;
        }
        const bool runnable = thread.wake <= clock_ && thread.after_tick <= ticks_ && !thread.subscription.entity.id;
        try {
            if (runnable) {
                if (thread.event_ready) {
                    auto &locals = thread.frames.back().locals;
                    for (size_t output = 0; output < thread.event_outputs.size(); ++output) {
                        const auto &name = thread.event_outputs[output];
                        if (!locals.count(name) && locals.size() >= limits.fields) throw Error("Local limit exceeded");
                        Value value = output < thread.event_payload.size() ? std::move(thread.event_payload[output]) : Value{};
                        locals.insert_or_assign(name, std::move(value));
                    }
                    thread.event_ready = false;
                    thread.event_outputs.clear();
                    thread.event_payload.clear();
                }
                const auto quantum = std::min<size_t>(256, budget);
                for (size_t step_index = 0; step_index < quantum; ++step_index) {
                    --budget;
                    if (thread.instructions >= limits.instructions_per_thread) throw Error("Thread instruction limit exceeded");
                    ++thread.instructions;
                    if (!step(thread)) break;
                }
            }
        } catch (const std::exception &error) {
            const auto &frame = thread.frames.back();
            std::vector<std::string> stack;
            for (auto it = thread.frames.rbegin(); it != thread.frames.rend(); ++it) {
                const auto line = it->ip ? it->function->code.at(it->ip - 1).line : 0;
                stack.push_back(it->path + "::" + it->name + ":" + std::to_string(line));
            }
            if (diagnostics_.size() < 2048) diagnostics_.push_back({"runtime", frame.path,
                frame.ip ? frame.function->code.at(frame.ip - 1).line : 0, error.what(), std::move(stack)});
            finish(thread, "failed");
            threads_.erase(current);
            continue;
        }
        if (thread.completed || thread.cancelled) {
            finish(thread, thread.completed ? "completed" : "cancelled");
            threads_.erase(current);
        } else {
            threads_.splice(threads_.end(), threads_, current);
        }
    }
    collect_arrays();
}

void Runtime::set_heap_field(HeapFields &items, ArrayKey key, Value value) {
    auto existing = items.find(key);
    if (std::holds_alternative<std::monostate>(value)) {
        if (existing == items.end()) return;
        items.erase(existing);
        --heap_items_;
    } else if (existing != items.end()) {
        existing->second = std::move(value);
    } else {
        if (heap_items_ >= limits.heap_items) throw Error("Script heap limit exceeded");
        items.emplace(std::move(key), std::move(value));
        ++heap_items_;
    }
}

void Runtime::collect_arrays() {
    if (arrays_.empty()) return;
    std::set<uint64_t> marked;
    std::vector<uint64_t> pending;
    auto mark = [&](const Value &value) {
        uint64_t id = 0;
        if (const auto *array = std::get_if<ArrayRef>(&value)) id = array->id;
        if (const auto *object = std::get_if<StructRef>(&value)) id = object->id;
        if (id && marked.insert(id).second) pending.push_back(id);
    };
    for (const auto &entity_entry : entities_) {
        for (const auto &field : entity_entry.second) mark(field.second);
    }
    for (const auto &thread : threads_) {
        for (const auto &value : thread.stack) mark(value);
        for (const auto &value : thread.event_payload) mark(value);
        for (const auto &frame : thread.frames) {
            for (const auto &local : frame.locals) mark(local.second);
        }
    }
    for (const auto &outcome : outcomes_) mark(outcome.result);
    for (size_t index = 0; index < pending.size(); ++index) {
        const auto found = arrays_.find(pending[index]);
        if (found == arrays_.end()) continue;
        for (const auto &entry : found->second) mark(entry.second);
    }
    for (auto it = arrays_.begin(); it != arrays_.end();) {
        if (marked.count(it->first)) {
            ++it;
        } else {
            heap_items_ -= 1 + it->second.size();
            it = arrays_.erase(it);
        }
    }
}

void Runtime::stop() {
    for (auto &thread : threads_) finish(thread, "cancelled");
    threads_.clear();
    collect_arrays();
}

std::vector<ThreadInfo> Runtime::inspect_threads() const {
    std::vector<ThreadInfo> result;
    result.reserve(threads_.size());
    for (const auto &thread : threads_) {
        std::string state = "ready";
        if (thread.cancelled) state = "cancelled";
        else if (thread.subscription.entity.id) state = "waiting_for_event";
        else if (thread.wake > clock_ || thread.after_tick > ticks_) state = "sleeping";
        ThreadInfo info{thread.id, std::move(state), thread.subscription.name, {}};
        for (auto it = thread.frames.rbegin(); it != thread.frames.rend(); ++it) {
            const auto index = std::min(it->ip, it->function->code.size() - 1);
            info.frames.push_back({it->path, it->name, it->function->code[index].line, it->receiver, it->locals});
        }
        result.push_back(std::move(info));
    }
    return result;
}

Entity Runtime::create_entity() {
    if (entities_.size() >= limits.fields) return {0};
    const Entity result{next_entity_++};
    entities_.try_emplace(result.id);
    return result;
}

bool Runtime::destroy(Entity receiver) {
    if (receiver.id <= 2 || !entities_.erase(receiver.id)) return false;
    for (auto &[id, fields] : entities_) {
        for (auto &[name, value] : fields) {
            if (auto ref = std::get_if<Entity>(&value); ref && *ref == receiver) value = {};
        }
    }
    for (auto &thread : threads_) {
        if (thread.subscription.entity == receiver ||
            std::any_of(thread.frames.begin(), thread.frames.end(), [&](const Frame &frame) { return frame.receiver == receiver; })) {
            thread.cancelled = true;
        }
        auto stale = [&](const Event &event) { return event.entity == receiver; };
        thread.cancellations.erase(std::remove_if(thread.cancellations.begin(), thread.cancellations.end(), stale), thread.cancellations.end());
    }
    return true;
}

bool Runtime::set_field(Entity receiver, const std::string &name, Value value) {
    validate(value);
    auto found = entities_.find(receiver.id);
    if (found == entities_.end() || name.size() > limits.string_bytes) return false;
    auto &fields = found->second;
    auto key = symbol_name(name);
    if (fields.size() >= limits.fields && !fields.count(key)) return false;
    fields.insert_or_assign(std::move(key), std::move(value));
    return true;
}

Value Runtime::get_field(Entity receiver, const std::string &name) const {
    const auto found = entities_.find(receiver.id);
    if (found == entities_.end()) throw Error("Invalid entity reference");
    const auto field = found->second.find(symbol_name(name));
    return field == found->second.end() ? Value{} : field->second;
}

bool Runtime::notify(Entity receiver, const std::string &name, const Values &payload) {
    if (!entities_.count(receiver.id) || name.size() > limits.string_bytes || payload.size() > limits.stack) return false;
    for (const auto &value : payload) validate(value);
    const Event event{receiver, name};
    for (auto &thread : threads_) {
        if (std::find(thread.cancellations.begin(), thread.cancellations.end(), event) != thread.cancellations.end()) {
            thread.cancelled = true;
        }
        if (thread.subscription == event) {
            thread.subscription = Event{{0}, {}};
            thread.event_ready = true;
            thread.event_payload.assign(payload.begin(), payload.begin() + std::min(payload.size(), thread.event_outputs.size()));
            thread.after_tick = ticks_ + 1;
        }
    }
    return true;
}

} // namespace t6
