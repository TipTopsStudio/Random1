#include "gsc.hpp"

#include <chrono>
#include <ctime>
#include <cstdlib>
#include <iostream>
#include <string>

#ifdef _WIN32
#include <windows.h>
#include <psapi.h>
#endif

namespace {

void check(bool condition, const char *message) {
    if (condition) return;
    std::cerr << "FAIL: " << message << '\n';
    std::exit(1);
}

void language() {
    std::string output;
    t6::Runtime vm([&](const std::string &text) { output = text; });
    vm.set_source("Lib/Util.GSC", "Scale(x) { return x * 2; }");
    vm.set_source("main", R"(
        #include lib\util;
        main() {
            total = 0;
            for (i = 0; i < 10; i++) {
                if (i == 1) continue;
                if (i == 5) break;
                total += i;
            }
            while (total < 12) total++;
            if (false && (1 / 0)) return -1;
            if (true || (1 / 0)) total += lib\util::SCALE(3);
            if (isdefined(missing)) return -1;
            level.vector = (1, 2.5, 3) + (2, 1.5, 0) * 2;
            self.value = (abs(-3) << 2) | 1;
            game.label = "score " + total;
            println(game.label);
            return scale(total) + sqrt(16) + level.vector.y + (self.value % 4) + (~0 & 1);
        }
    )");
    check(vm.compile() && vm.link(), "source compile/link");
    check(vm.execute("main", "main") != 0, "entry");
    vm.tick(0);
    check(vm.diagnostics().empty(), "language diagnostics");
    check(vm.outcomes().back().result == t6::Value{47.5}, "arithmetic, fields, vectors, loops and native calls");
    check(output == "score 18", "console and string concatenation");

    vm.set_source("array", R"(
        main() {
            items = [];
            items[0] = 5;
            alias = items;
            alias["extra"] = 8;
            items[0]++;
            alias["self"] = alias;
            items["extra"] = undefined;
            if (!isArray(alias)) return -1;
            ref = ::identity;
            other = lib\util::scale;
            self [[ref]](6);
            return [[other]](4) + alias[0] + items.size + self identity(self.id_result);
        }
        identity(value) {
            self.id_result = value;
            return value;
        }
    )");
    vm.limits.heap_items = 4;
    check(vm.compile() && vm.link(), "arrays compile and link");
    for (int index = 0; index < 3; ++index) {
        vm.execute("array", "main");
        vm.tick(0);
        check(vm.outcomes().back().result == t6::Value{int32_t{22}}, "array collection and local, qualified and entity-bound function pointers");
    }
}

void core_natives() {
    t6::Runtime vm;
    vm.set_source("natives", R"(
        main() {
            if (getTime() != 125) return -1;
            if (randomInt(1) != 0) return -2;
            if (distance((0,0,0), (3,4,0)) != 5) return -3;
            unit = vectorNormalize((0, 0, 3));
            if (unit[2] != 1 || vectorDot(unit, (0,0,2)) != 2) return -4;
            return floor(4.7) + ceil(1.2);
        }
    )");
    check(vm.compile() && vm.link(), "core natives compile and link");
    vm.execute("natives", "MAIN");
    vm.tick(0.125);
    check(vm.outcomes().back().result == t6::Value{6.0}, "time, random, vector and rounding builtins");
}

void mod_support() {
    t6::Runtime vm;
    vm.limits.heap_items = 8;
    check(vm.set_dvar("TEST_SEED", "0.5"), "host sets a dvar");
    check(!vm.set_dvar("", int32_t{5}) && !vm.set_dvar("entity", t6::Entity{1}), "invalid dvar input");
    vm.set_source("support", R"(
        main() {
            assert(getdvar("test_seed") == "0.5");
            assert(getdvar("missing") == "" && getdvarint("missing") == 0);
            setdvar("COUNT", -4);
            assert(getdvarint("count") == -4 && getdvarfloat("TEST_SEED") == 0.5);
            assert(isstring(getdvar("count")) && !isstring(5));
            assert(randomintrange(-3, -2) == -3);
            assert(distancesquared((0,0,0),(2,3,6)) == 49);
            assert(distance2d((0,0,0),(3,4,99)) == 5);
            record = spawnstruct();
            alias = record;
            record.origin = vectorscale((1,2,3), 2);
            alias.values = [];
            alias.values["key"] = "death";
            alias.values[4] = record;
            assert(isinarray(record.values, "death"));
            assert(!isinarray(record.values, "missing") && !isarray(record));
            assert(alias.origin.z == 6 && alias.values[4] == alias);
            /# debug_only(); #/
            return false ? 1 / 0 : true || false ? record.origin.y : 1 / 0;
        }
        fail_assert() { assert(false); }
    )");
    check(vm.compile() && vm.link(), "mod support fixture");
    for (int repeat = 0; repeat < 5; ++repeat) {
        vm.execute("support", "main");
        vm.tick(0);
        check(vm.outcomes().back().result == t6::Value{4.0}, "struct cycles reclaimed and core mod natives execute");
    }
    check(vm.get_dvar("Count") == "-4", "script setting visible to host");
    vm.execute("support", "fail_assert");
    vm.tick(0);
    check(vm.outcomes().back().state == "failed" &&
          vm.diagnostics().back().message.find("Script assertion failed") != std::string::npos, "failed assertion diagnosed");
    vm.set_source("support", "main() {\n /#\n return 1; }");
    check(!vm.compile() && vm.diagnostics().back().line == 2, "unterminated developer block rejected");
}

void selections() {
    t6::Runtime vm;
    vm.set_source("selection", R"(
        main() {
            points = 0;
            for (i = -1; i < 4; i++) {
                switch (i) {
                    case -1: continue;
                    case 0: points += 1;
                    case 1: points += 2; break;
                    default: points += 5;
                    case 2: points += 3;
                }
                points += 10;
            }
            switch (undefined) { case 1: return -1; }
            return points;
        }
    )");
    check(vm.compile() && vm.link(), "switch fixture");
    vm.execute("selection", "main");
    vm.tick(0);
    check(vm.outcomes().back().result == t6::Value{int32_t{56}}, "switch fallthrough, default, break and outer continue");
}

void iteration() {
    t6::Runtime vm;
    vm.set_source("iteration", R"(
        main() {
            items = [];
            items[2] = 4;
            items["skip"] = 9;
            items["last"] = 7;
            total = 0;
            foreach (key, value in items) {
                if (key == "skip") continue;
                total += value;
            }
            foreach (value in items) {
                total += value;
                break;
            }
            empty = [];
            foreach (value in empty) return -1;
            return total;
        }
    )");
    check(vm.compile() && vm.link(), "foreach fixture");
    check(vm.execute("iteration", "main") != 0, "foreach entry");
    vm.tick(0);
    check(vm.outcomes().back().result == t6::Value{int32_t{15}}, "foreach mixed keys, empty arrays and control flow");
}

void events() {
    t6::Runtime vm;
    vm.set_source("main", R"(
        main() { self thread receiver(); }
        receiver() {
            self endon("cancel");
            self waittill("event", amount, ignored);
            if (!isdefined(ignored)) self.amount = amount;
            wait 1;
            self.amount = -1;
        }
    )");
    check(vm.compile() && vm.link(), "event fixture compiles");
    const auto receiver = vm.create_entity();
    vm.execute("main", "main", {}, receiver);
    vm.tick(0);
    vm.tick(0);
    check(vm.active_threads() == 1, "waiting receiver");
    check(vm.notify(receiver, "event", {int32_t{12}}), "host event");
    vm.tick(0);
    check(vm.get_field(receiver, "amount") == t6::Value{int32_t{12}}, "event payload and missing output");
    check(vm.notify(receiver, "cancel"), "cancel notification");
    vm.tick(2);
    check(vm.outcomes().back().state == "cancelled", "endon prevents resumed write");
    check(vm.get_field(receiver, "amount") == t6::Value{int32_t{12}}, "cancelled thread did not write");

    vm.execute("main", "main", {}, receiver);
    vm.tick(0);
    vm.tick(0);
    check(vm.destroy(receiver), "entity destruction");
    vm.tick(0);
    check(vm.active_threads() == 0 && vm.outcomes().back().state == "cancelled", "destroyed entity cancels wait");
}

void diagnostics() {
    t6::Runtime vm;
    vm.set_source("broken", "main() { invalid(1); }");
    check(vm.compile() && !vm.link(), "unsupported call fails linking");
    check(vm.diagnostics()[0].line == 1 && vm.diagnostics()[0].message.find("invalid") != std::string::npos,
          "unresolved call location");
    vm.set_source("good", "main() { return 7; }");
    vm.set_source("dependent", "#include broken; main() { broken::main(); }");
    check(vm.compile() && !vm.link(), "partial library link");
    check(vm.is_linked("good") && !vm.is_linked("dependent"), "invalid transitive dependency is isolated");
    check(vm.execute("good", "main") != 0, "independent script remains executable");
    vm.tick(0);
    check(vm.outcomes().back().result == t6::Value{int32_t{7}}, "partial library execution result");
    vm.set_source("broken", "#include missing; main() {}");
    check(vm.compile() && !vm.link(), "missing import");
    vm.set_source("broken", "main() { return [1]; }");
    check(!vm.compile(), "unimplemented syntax fails explicitly");
    vm.set_source("broken", std::string("\x80\x47\x53\x43\x0d\x0a\x00\x06", 8));
    check(!vm.compile() && vm.diagnostics()[0].message.find("Compiled GSC") != std::string::npos, "compiled input detected");
    vm.set_source("broken", "main() { return helper(); } helper() { return abs(\"wrong\"); }");
    check(vm.compile() && vm.link(), "type failure links");
    vm.execute("broken", "main");
    vm.tick(0);
    check(vm.outcomes().back().state == "failed", "native argument type error");
    check(vm.diagnostics().back().stack.size() == 2 &&
          vm.diagnostics().back().message.find("abs(wrong)") != std::string::npos, "runtime stack and arguments");
}

void bo2_natives() {
    t6::Runtime vm;
    vm.set_source("bo2", R"(
        main() {
            setdvar(#"bot_friends", 4);
            f = getdvarint(#"bot_friends");
            loc = &"MP_HOST";
            d2s = distance2dsquared((0, 0, 5), (3, 4, 9));
            l = length((3, 4, 0));
            ls = lengthsquared((3, 4, 0));
            l2 = length2d((3, 4, 12));
            fwd = anglestoforward((0, 90, 0));
            ang = vectortoangles((0, 1, 0));
            rf = randomfloatrange(1.0, 2.0);
            lo = min(5, 2);
            hi = max(5, 2);
            iv = int("7");
            fv = float("2.5");
            tl = tolower("BO2");
            ok = (f == 4) && (loc == "MP_HOST") && (d2s == 25) && (l == 5) && (ls == 25) && (l2 == 5)
                 && (abs(fwd[1] - 1.0) < 0.001) && (abs(ang[1] - 90.0) < 0.001)
                 && (rf >= 1.0 && rf <= 2.0) && (lo == 2) && (hi == 5) && (iv == 7) && (fv == 2.5)
                 && (tl == "bo2") && isint(iv) && isfloat(fv) && isvec(fwd);
            return ok;
        }
    )");
    check(vm.compile() && vm.link(), "bo2 hashed strings and math natives compile and link");
    const auto id = vm.execute("bo2", "main");
    check(id != 0, "bo2 native test scheduled");
    vm.tick(0);
    check(vm.outcomes().back().state == "completed", "bo2 native test completed");
    check(std::get<int32_t>(vm.outcomes().back().result) == 1, "bo2 native test assertions passed");
}

void bo2_entity_natives() {
    t6::Runtime vm;
    vm.set_source("bo2_ent", R"(
        main() {
            bot = addtestclient();
            ok1 = isplayer(bot) && isai(bot) && isalive(bot) && (bot getentitynumber() > 0);
            bot setorigin((10, 20, 0));
            org = bot getorigin();
            eye = bot geteye();
            bot setplayerangles((0, 90, 0));
            ang = bot getplayerangles();
            bot setstance("crouch");
            st = bot getstance();
            bot addgoal((12, 20, 0), 5, 2, "cover");
            at1 = bot atgoal("cover");
            g = bot getgoal("cover");
            bot cancelgoal("cover");
            at2 = bot atgoal("cover");
            bot allowattack(1);
            bot allowsprint(0);
            bot pressads(1);
            bot setlookat((0, 0, 0));
            bot clearlookat();
            w = bot getcurrentweapon();
            ammo = bot getweaponammoclip(w) + bot getweaponammostock(w);
            return ok1 && (org[0] == 10) && (eye[2] == 60) && (ang[1] == 90) && (st == "crouch")
                   && (at1 == 1) && (at2 == 0) && isvec(g) && (w == "an94_mp") && (ammo == 150);
        }
    )");
    const bool ok_cl = vm.compile() && vm.link();
    if (!ok_cl) {
        for (const auto &d : vm.diagnostics()) std::cerr << "DIAG: " << d.phase << " L" << d.line << ": " << d.message << "\n";
    }
    check(ok_cl, "bo2 entity natives compile and link");
    const auto id = vm.execute("bo2_ent", "main");
    check(id != 0, "bo2 entity test scheduled");
    vm.tick(0);
    check(vm.outcomes().back().state == "completed", "bo2 entity test completed");
    check(std::get<int32_t>(vm.outcomes().back().result) == 1, "bo2 entity test assertions passed");
}

void limits() {
    t6::Runtime vm;
    vm.limits.instructions_per_thread = 40;
    vm.limits.threads = 2;
    vm.set_source("main", "loop() { while (true) {} } finite() { return 1; } recurse() { return recurse(); }");
    check(vm.compile() && vm.link(), "limit fixture");
    check(vm.execute("main", "loop") && vm.execute("main", "finite"), "schedule two threads");
    check(!vm.execute("main", "finite"), "thread cap");
    for (int i = 0; i < 100 && vm.active_threads(); ++i) vm.tick(0, 1);
    check(vm.active_threads() == 0, "infinite loop stopped after instruction budget");
    check(vm.outcomes().front().state == "completed" && vm.outcomes().back().state == "failed", "round-robin fairness");
    vm.limits.frames = 2;
    vm.execute("main", "recurse");
    vm.tick(0);
    check(vm.diagnostics().back().message.find("Call depth limit") != std::string::npos, "call depth cap");
}

void benchmark() {
    using Wall = std::chrono::steady_clock;
    for (const auto count : {100, 500, 1000}) {
        t6::Runtime vm;
        vm.set_source("benchmark", "run() { for (i = 0; i < 120; i++) wait 0; }");
        check(vm.compile() && vm.link(), "benchmark fixture");
        for (int i = 0; i < count; ++i) check(vm.execute("benchmark", "run") != 0, "benchmark thread");
        const auto cpu_start = std::clock();
        const auto start = Wall::now();
        double worst_frame = 0;
        int frames = 0;
        while (vm.active_threads() && frames < 200) {
            const auto frame_start = Wall::now();
            vm.tick(1.0 / 60.0);
            worst_frame = std::max(worst_frame, std::chrono::duration<double, std::milli>(Wall::now() - frame_start).count());
            ++frames;
        }
        const double cpu_ms = 1000.0 * (std::clock() - cpu_start) / CLOCKS_PER_SEC;
        const double wall_ms = std::chrono::duration<double, std::milli>(Wall::now() - start).count();
        check(vm.active_threads() == 0 && vm.outcomes().size() == static_cast<size_t>(count), "benchmark completion");
        std::cout << count << " threads, " << frames << " ticks, wall " << wall_ms << " ms, CPU "
                  << cpu_ms << " ms, max tick " << worst_frame << " ms";
#ifdef _WIN32
        PROCESS_MEMORY_COUNTERS counters{};
        if (GetProcessMemoryInfo(GetCurrentProcess(), &counters, sizeof(counters))) {
            std::cout << ", process peak working set " << counters.PeakWorkingSetSize / 1024 << " KiB";
        }
#endif
        std::cout << '\n';
    }
}

} // namespace

int main(int argc, char **argv) {
    if (argc == 2 && std::string(argv[1]) == "--benchmark") {
        benchmark();
        return 0;
    }
    language();
    core_natives();
    bo2_natives();
    bo2_entity_natives();
    selections();
    mod_support();
    iteration();
    events();
    diagnostics();
    limits();
    std::cout << "PASS native language, events, diagnostics and limits\n";
}
