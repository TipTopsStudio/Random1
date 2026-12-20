#pragma once

#include <cstdint>
#include <functional>
#include <list>
#include <map>
#include <random>
#include <set>
#include <string>
#include <variant>
#include <vector>

namespace t6 {

struct Entity {
    uint64_t id;
    bool operator==(const Entity &other) const { return id == other.id; }
};

struct Vector {
    double x;
    double y;
    double z;
    bool operator==(const Vector &other) const { return x == other.x && y == other.y && z == other.z; }
};

struct ArrayRef {
    uint64_t id;
    bool operator==(const ArrayRef &other) const { return id == other.id; }
};

struct StructRef {
    uint64_t id;
    bool operator==(const StructRef &other) const { return id == other.id; }
};

struct FunctionRef {
    std::string path;
    std::string name;
    bool operator==(const FunctionRef &other) const { return path == other.path && name == other.name; }
};

using Value = std::variant<std::monostate, int32_t, double, std::string, Entity, Vector, ArrayRef, StructRef, FunctionRef>;
using Values = std::vector<Value>;
std::string describe(const Value &value);
std::string symbol_name(std::string name);
std::string script_path(std::string path);

struct Diagnostic {
    std::string phase;
    std::string path;
    int line;
    std::string message;
    std::vector<std::string> stack;
};

enum class Op {
    constant, load, store, field, set_field, index, set_index, make_array, discard, duplicate, unary, binary, vector,
    jump, branch, array_keys, function_ref, call, spawn, wait, waittill, notify, endon, ret
};

struct Instruction {
    Op op;
    int line;
    int count = 0;
    std::string name;
    Value value;
    std::vector<std::string> names;
};

struct Function {
    std::vector<std::string> parameters;
    std::vector<Instruction> code;
};

struct Module {
    std::vector<std::string> imports;
    std::map<std::string, Function> functions;
};

struct Limits {
    size_t threads = 1024;
    size_t frames = 64;
    size_t stack = 1024;
    size_t fields = 4096;
    size_t heap_items = 8192;
    size_t string_bytes = 16384;
    size_t instructions_per_thread = 65536;
};

struct Outcome {
    uint64_t id;
    std::string state;
    Value result;
};

struct FrameInfo {
    std::string path;
    std::string function;
    int line;
    Entity receiver;
    std::map<std::string, Value> locals;
};

struct ThreadInfo {
    uint64_t id;
    std::string state;
    std::string event;
    std::vector<FrameInfo> frames;
};

class Runtime {
public:
    using Native = std::function<Value(Runtime &, const Values &)>;
    using Output = std::function<void(const std::string &)>;
    explicit Runtime(Output output = {});
    void set_source(std::string path, std::string source);
    bool compile();
    bool link();
    uint64_t execute(const std::string &path, const std::string &name,
                     const Values &args = {}, Entity receiver = {1});
    void tick(double seconds, size_t budget = 10000);
    void stop();
    Entity create_entity();
    Entity current_receiver() const { return current_receiver_; }
    bool destroy(Entity entity);
    bool set_field(Entity entity, const std::string &name, Value value);
    Value get_field(Entity entity, const std::string &name) const;
    bool set_dvar(const std::string &name, const Value &value);
    std::string get_dvar(const std::string &name) const;
    bool notify(Entity entity, const std::string &event, const Values &payload = {});
    void register_native(std::string name, Native native);
    const std::map<std::string, Module> &modules() const { return modules_; }
    const std::vector<Diagnostic> &diagnostics() const { return diagnostics_; }
    const std::list<Outcome> &outcomes() const { return outcomes_; }
    size_t active_threads() const { return threads_.size(); }
    std::vector<ThreadInfo> inspect_threads() const;
    size_t discovered() const { return sources_.size(); }
    bool has_source(const std::string &path) const { return sources_.count(script_path(path)) != 0; }
    size_t linked_scripts() const { return linked_.size(); }
    bool is_linked(const std::string &path) const { return linked_.count(path) != 0; }
    Limits limits;

private:
    struct Frame {
        std::string path;
        std::string name;
        const Function *function;
        size_t ip = 0;
        size_t base = 0;
        Entity receiver;
        std::map<std::string, Value> locals;
    };
    struct Event {
        Entity entity;
        std::string name;
        bool operator==(const Event &other) const { return entity == other.entity && name == other.name; }
    };
    struct Thread {
        uint64_t id;
        std::vector<Frame> frames;
        Values stack;
        std::vector<Event> cancellations;
        Event subscription{{0}, {}};
        std::vector<std::string> event_outputs;
        Values event_payload;
        bool event_ready = false;
        double wake = 0;
        uint64_t after_tick = 0;
        size_t instructions = 0;
        bool cancelled = false;
        bool completed = false;
        Value result;
    };
    struct Target {
        std::string path;
        std::string name;
        const Function *function = nullptr;
        const Native *native = nullptr;
    };

    Target resolve(const std::string &path, const std::string &name) const;
    uint64_t start(const Target &target, const Values &args, Entity entity);
    Frame make_frame(const Target &target, const Values &args, Entity entity, size_t base);
    bool step(Thread &thread);
    void finish(Thread &thread, std::string state);
    void validate(const Value &value) const;
    ArrayRef make_array();
    using ArrayKey = std::variant<int32_t, std::string>;
    using HeapFields = std::map<ArrayKey, Value>;
    void set_heap_field(HeapFields &items, ArrayKey key, Value value);
    void collect_arrays();

    std::map<std::string, std::string> sources_;
    std::map<std::string, Module> modules_;
    std::map<std::string, Native> natives_;
    std::set<std::string> native_methods_;
    std::map<uint64_t, std::map<std::string, Value>> entities_;
    std::map<uint64_t, HeapFields> arrays_;
    std::map<std::string, std::string> dvars_;
    uint64_t next_array_ = 1;
    size_t heap_items_ = 0;
    std::list<Thread> threads_;
    std::list<Outcome> outcomes_;
    std::vector<Diagnostic> diagnostics_;
    uint64_t next_thread_ = 1;
    uint64_t next_entity_ = 3;
    Entity current_receiver_{1};
    uint64_t ticks_ = 0;
    double clock_ = 0;
    std::mt19937 random_;
    bool compiled_ = false;
    std::set<std::string> linked_;
};

} // namespace t6
