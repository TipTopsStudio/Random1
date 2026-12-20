#include "frontend.hpp"

#include <algorithm>
#include <charconv>
#include <cmath>
#include <locale>
#include <sstream>
#include <utility>

namespace t6 {
namespace {

enum class TokenKind { word, number, string, symbol, end };

struct Token {
    TokenKind kind;
    std::string text;
    int line;
};

bool digit(char ch) { return ch >= '0' && ch <= '9'; }
bool letter(char ch) { return (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') || ch == '_'; }

std::vector<Token> lex(const std::string &source) {
    std::vector<Token> tokens;
    size_t pos = source.compare(0, 3, "\xef\xbb\xbf") == 0 ? 3 : 0;
    int line = 1;
    while (pos < source.size()) {
        char ch = source[pos];
        if (ch == '\n') { ++line; ++pos; continue; }
        if (ch == ' ' || ch == '\r' || ch == '\t') { ++pos; continue; }
        if (source.compare(pos, 2, "//") == 0) {
            while (pos < source.size() && source[pos] != '\n') ++pos;
            continue;
        }
        if (source.compare(pos, 2, "/*") == 0) {
            size_t end = source.find("*/", pos + 2);
            if (end == std::string::npos) throw SourceError(line, "Unterminated comment");
            line += static_cast<int>(std::count(source.begin() + pos, source.begin() + end, '\n'));
            pos = end + 2;
            continue;
        }
        if (source.compare(pos, 2, "/#") == 0) {
            const size_t end = source.find("#/", pos + 2);
            if (end == std::string::npos) throw SourceError(line, "Unterminated developer block");
            line += static_cast<int>(std::count(source.begin() + pos, source.begin() + end, '\n'));
            pos = end + 2;
            continue;
        }

        size_t start = pos++;
        if (letter(ch)) {
            while (pos < source.size() && (letter(source[pos]) || digit(source[pos]))) ++pos;
            tokens.push_back({TokenKind::word, symbol_name(source.substr(start, pos - start)), line});
        } else if (digit(ch) || (ch == '.' && pos < source.size() && digit(source[pos]))) {
            while (pos < source.size() && digit(source[pos])) ++pos;
            if (ch != '.' && pos < source.size() && source[pos] == '.') {
                ++pos;
                while (pos < source.size() && digit(source[pos])) ++pos;
            }
            tokens.push_back({TokenKind::number, source.substr(start, pos - start), line});
        } else if (ch == '"' || ((ch == '#' || ch == '&') && pos < source.size() && source[pos] == '"')) {
            if (ch != '"') ++pos;
            std::string value;
            while (pos < source.size() && source[pos] != '"' && source[pos] != '\n') {
                ch = source[pos++];
                if (ch == '\\') {
                    if (pos == source.size()) break;
                    ch = source[pos++];
                    switch (ch) {
                        case 'n': ch = '\n'; break;
                        case 'r': ch = '\r'; break;
                        case 't': ch = '\t'; break;
                        case '\\': case '"': break;
                        default: throw SourceError(line, "Unsupported string escape");
                    }
                }
                value += ch;
            }
            if (pos == source.size() || source[pos] != '"') throw SourceError(line, "Unterminated string");
            ++pos;
            tokens.push_back({TokenKind::string, std::move(value), line});
        } else {
            std::string symbol(1, ch);
            const std::string pair = source.substr(start, 2);
            const std::string triples = source.substr(start, 3);
            if (triples == "<<=" || triples == ">>=") {
                symbol = triples;
                pos += 2;
            } else if (pair.size() == 2 && (pair == "::" || pair == "[[" || pair == "==" || pair == "!=" ||
                       pair == "<=" || pair == ">=" || pair == "&&" || pair == "||" ||
                       pair == "<<" || pair == ">>" || pair == "++" || pair == "--" ||
                       (pair[1] == '=' && std::string("+-*/%&|^").find(ch) != std::string::npos))) {
                symbol = pair;
                ++pos;
            } else if (std::string("#?:;,.{}()[]\\+-*/%<>!=&|^~").find(ch) == std::string::npos) {
                throw SourceError(line, "Unsupported character: " + symbol);
            }
            tokens.push_back({TokenKind::symbol, std::move(symbol), line});
        }
        if (tokens.size() > 200000) throw SourceError(line, "Source token limit exceeded");
    }
    tokens.push_back({TokenKind::end, {}, line});
    return tokens;
}

enum class Kind {
    block, literal, name, field, index, array, unary, binary, select_expression, vector, function_ref, call, spawn, assignment,
    expression, conditional, selection, selection_case, selection_default, loop, for_loop, foreach_loop,
    break_loop, continue_loop, wait,
    waittill, notify, endon, ret
};

struct Node {
    Kind kind;
    int line;
    std::string name;
    Value value;
    std::vector<Node> children;

    Node(Kind kind, int line, std::string name = {}, Value value = {}, std::vector<Node> children = {})
        : kind(kind), line(line), name(std::move(name)), value(std::move(value)), children(std::move(children)) {}
};

struct FunctionSyntax {
    std::vector<std::string> parameters;
    Node body;
};

struct ScriptSyntax {
    std::vector<std::string> imports;
    std::map<std::string, FunctionSyntax> functions;
};

int precedence(const std::string &op) {
    if (op == "||") return 1;
    if (op == "&&") return 2;
    if (op == "|") return 3;
    if (op == "^") return 4;
    if (op == "&") return 5;
    if (op == "==" || op == "!=") return 6;
    if (op == "<" || op == ">" || op == "<=" || op == ">=") return 7;
    if (op == "<<" || op == ">>") return 8;
    if (op == "+" || op == "-") return 9;
    if (op == "*" || op == "/" || op == "%") return 10;
    return 0;
}

class Parser {
public:
    explicit Parser(const std::string &source) : tokens_(lex(source)) {}
    ScriptSyntax parse() {
        ScriptSyntax script;
        while (token().kind != TokenKind::end) {
            if (take("#")) {
                expect("include");
                std::string path = word().text;
                while (take("\\")) path += "/" + word().text;
                expect(";");
                script.imports.push_back(std::move(path));
                continue;
            }
            Token name = word();
            expect("(");
            std::vector<std::string> parameters;
            if (!at(")")) {
                do {
                    Token parameter = word();
                    if (reserved(parameter.text) || std::find(parameters.begin(), parameters.end(), parameter.text) != parameters.end()) {
                        throw SourceError(parameter.line, "Invalid or duplicate parameter " + parameter.text);
                    }
                    parameters.push_back(parameter.text);
                } while (take(","));
            }
            expect(")");
            auto body = block();
            if (!script.functions.emplace(name.text, FunctionSyntax{std::move(parameters), std::move(body)}).second) {
                throw SourceError(name.line, "Duplicate function " + name.text);
            }
        }
        return script;
    }

private:
    struct Depth {
        int &depth;
        Depth(int &depth, int line) : depth(depth) {
            if (++depth > 128) throw SourceError(line, "Source nesting limit exceeded");
        }
        ~Depth() { --depth; }
    };

    const Token &token() const { return tokens_[pos_]; }
    bool at(const char *value) const {
        return (token().kind == TokenKind::word || token().kind == TokenKind::symbol) && token().text == value;
    }
    bool take(const char *value) {
        if (!at(value)) return false;
        ++pos_;
        return true;
    }
    bool method_starts() const {
        if (at("[[")) return true;
        if (token().kind != TokenKind::word || at("thread") ||
            at("notify") || at("waittill") || at("endon")) return false;
        const auto &next = tokens_[pos_ + 1];
        return next.kind == TokenKind::symbol &&
            (next.text == "(" || next.text == "\\" || next.text == "::");
    }
    void expect(const char *value) {
        if (!take(value)) throw SourceError(token().line, "Expected '" + std::string(value) + "', got '" + token().text + "'");
    }
    Token word() {
        if (token().kind != TokenKind::word) throw SourceError(token().line, "Expected identifier");
        return tokens_[pos_++];
    }
    static bool reserved(const std::string &name) {
        return name == "self" || name == "level" || name == "game" ||
               name == "undefined" || name == "true" || name == "false";
    }
    Node block() {
        Node result{Kind::block, token().line};
        expect("{");
        while (!take("}")) result.children.push_back(statement());
        return result;
    }
    Node statement() {
        Depth guard(depth_, token().line);
        const int line = token().line;
        if (at("{")) return block();
        if (take(";")) return {Kind::block, line};
        if (take("return")) {
            Node result{Kind::ret, line};
            if (!at(";")) result.children.push_back(expression());
            expect(";");
            return result;
        }
        if (take("break")) { expect(";"); return {Kind::break_loop, line}; }
        if (take("continue")) { expect(";"); return {Kind::continue_loop, line}; }
        if (take("wait")) {
            auto duration = expression();
            expect(";");
            return {Kind::wait, line, {}, {}, {std::move(duration)}};
        }
        if (take("if")) {
            expect("(");
            auto condition = expression();
            expect(")");
            Node result{Kind::conditional, line, {}, {}, {std::move(condition), statement()}};
            if (take("else")) result.children.push_back(statement());
            return result;
        }
        if (take("while")) {
            expect("(");
            auto condition = expression();
            expect(")");
            return {Kind::loop, line, {}, {}, {std::move(condition), statement()}};
        }
        if (take("switch")) return selection(line);
        if (take("foreach")) {
            expect("(");
            auto first = word();
            std::string key;
            auto value = first;
            if (take(",")) {
                key = std::move(first.text);
                value = word();
            }
            if (reserved(value.text) || reserved(key) || value.text == key) {
                throw SourceError(line, "Invalid foreach binding");
            }
            expect("in");
            auto array = expression();
            expect(")");
            Node loop{Kind::foreach_loop, line, std::move(value.text), std::move(key)};
            loop.children.push_back(std::move(array));
            loop.children.push_back(statement());
            return loop;
        }
        if (take("for")) {
            expect("(");
            auto init = at(";") ? Node{Kind::block, line} : simple();
            expect(";");
            auto condition = at(";") ? Node{Kind::literal, line, {}, int32_t{1}} : expression();
            expect(";");
            auto update = at(")") ? Node{Kind::block, line} : simple();
            expect(")");
            return {Kind::for_loop, line, {}, {}, {std::move(init), std::move(condition), std::move(update), statement()}};
        }
        auto result = simple();
        expect(";");
        return result;
    }

    Node selection(int line) {
        expect("(");
        Node selection{Kind::selection, line};
        selection.children.push_back(expression());
        expect(")");
        expect("{");
        bool has_default = false;
        while (!take("}")) {
            const int case_line = token().line;
            Node entry{Kind::selection_case, case_line};
            if (take("case")) {
                auto value = expression();
                if (value.kind != Kind::literal &&
                    !(value.kind == Kind::unary && value.name == "-" &&
                      std::holds_alternative<int32_t>(value.children[0].value))) {
                    throw SourceError(case_line, "Expected literal case label");
                }
                entry.children.push_back(std::move(value));
            } else {
                expect("default");
                if (has_default) throw SourceError(case_line, "Duplicate default label");
                entry.kind = Kind::selection_default;
                has_default = true;
            }
            expect(":");
            while (!at("}") && !at("case") && !at("default")) entry.children.push_back(statement());
            selection.children.push_back(std::move(entry));
        }
        return selection;
    }

    Node simple() {
        if (take("thread")) {
            auto call = primary();
            if (call.kind != Kind::call) throw SourceError(call.line, "Expected function after thread");
            call.kind = Kind::spawn;
            return call;
        }
        auto lhs = expression();
        const int line = lhs.line;
        if (token().kind == TokenKind::word) {
            if (take("thread")) {
                auto call = primary();
                if (call.kind != Kind::call) throw SourceError(call.line, "Expected function after thread");
                call.kind = Kind::spawn;
                call.value = int32_t{1};
                call.children.insert(call.children.begin(), std::move(lhs));
                return call;
            }
            Token method = word();
            expect("(");
            auto args = arguments();
            args.insert(args.begin(), std::move(lhs));
            if (method.text == "notify") return {Kind::notify, line, method.text, {}, std::move(args)};
            if (method.text == "waittill") return {Kind::waittill, line, method.text, {}, std::move(args)};
            if (method.text == "endon") return {Kind::endon, line, method.text, {}, std::move(args)};
            return {Kind::expression, line, {}, {}, {{Kind::call, line, method.text, int32_t{1}, std::move(args)}}};
        }
        std::string op = token().text;
        if (token().kind == TokenKind::symbol && (op == "=" || op == "++" || op == "--" ||
                (op.size() >= 2 && op.back() == '=' && precedence(op.substr(0, op.size() - 1)) >= 3 &&
                op != "==" && op != "!=" && op != "<=" && op != ">="))) {
            ++pos_;
            if ((lhs.kind != Kind::name && lhs.kind != Kind::field && lhs.kind != Kind::index) ||
                (lhs.kind == Kind::name && reserved(lhs.name))) {
                throw SourceError(line, "Invalid assignment target");
            }
            if (op == "++" || op == "--") {
                return {Kind::assignment, line, op == "++" ? "+=" : "-=", {},
                        {std::move(lhs), {Kind::literal, line, {}, int32_t{1}}}};
            }
            return {Kind::assignment, line, op, {}, {std::move(lhs), expression()}};
        }
        return {Kind::expression, line, {}, {}, {std::move(lhs)}};
    }

    std::vector<Node> arguments() {
        std::vector<Node> values;
        if (!at(")")) {
            do { values.push_back(expression()); } while (take(","));
        }
        expect(")");
        return values;
    }

    Node expression(int minimum = 1) {
        Depth guard(depth_, token().line);
        auto lhs = primary();
        size_t operators = 0;
        while (token().kind == TokenKind::symbol && precedence(token().text) >= minimum) {
            Token op = tokens_[pos_++];
            auto rhs = expression(precedence(op.text) + 1);
            lhs = {Kind::binary, op.line, op.text, {}, {std::move(lhs), std::move(rhs)}};
            if (++operators > 128) throw SourceError(op.line, "Expression is too long");
        }
        if (minimum == 1 && at("?")) {
            const int line = token().line;
            expect("?");
            auto selected = expression();
            expect(":");
            auto alternative = expression();
            return {Kind::select_expression, line, {}, {},
                    {std::move(lhs), std::move(selected), std::move(alternative)}};
        }
        return lhs;
    }

    Node primary() {
        Depth guard(depth_, token().line);
        Token start = token();
        if (take("!") || take("-") || take("+") || take("~")) {
            return {Kind::unary, start.line, start.text, {}, {primary()}};
        }
        auto result = atom();
        size_t fields = 0;
        while (at(".") || at("[") || method_starts()) {
            const int line = token().line;
            if (take(".")) {
                auto field = word();
                result = {Kind::field, line, field.text, {}, {std::move(result)}};
            } else if (take("[")) {
                auto index = expression();
                expect("]");
                result = {Kind::index, line, {}, {}, {std::move(result), std::move(index)}};
            } else {
                auto call = atom();
                if (call.kind != Kind::call) throw SourceError(line, "Expected a method call");
                call.value = int32_t{1};
                call.children.insert(call.children.begin(), std::move(result));
                result = std::move(call);
            }
            if (++fields > 128) throw SourceError(line, "Postfix expression is too long");
        }
        return result;
    }

    Node atom() {
        Token start = token();
        if (take("(")) {
            auto result = expression();
            if (take(",")) {
                auto y = expression();
                expect(",");
                auto z = expression();
                expect(")");
                return {Kind::vector, start.line, {}, {}, {std::move(result), std::move(y), std::move(z)}};
            }
            expect(")");
            return result;
        }
        if (take("[")) {
            expect("]");
            return {Kind::array, start.line};
        }
        if (start.kind == TokenKind::string) {
            ++pos_;
            return {Kind::literal, start.line, {}, start.text};
        }
        if (start.kind == TokenKind::number) {
            ++pos_;
            if (start.text.find('.') != std::string::npos) {
                std::istringstream input(start.text);
                input.imbue(std::locale::classic());
                double value;
                if (!(input >> value) || !std::isfinite(value)) throw SourceError(start.line, "Invalid float");
                return {Kind::literal, start.line, {}, value};
            }
            int32_t value;
            const auto end = start.text.data() + start.text.size();
            if (std::from_chars(start.text.data(), end, value).ec != std::errc{}) {
                throw SourceError(start.line, "Integer literal outside 32-bit range");
            }
            return {Kind::literal, start.line, {}, value};
        }
        if (take("true")) return {Kind::literal, start.line, {}, int32_t{1}};
        if (take("false")) return {Kind::literal, start.line, {}, int32_t{0}};
        if (take("undefined")) return {Kind::literal, start.line};

        if (take("[[")) {
            auto target = expression();
            expect("]");
            expect("]");
            expect("(");
            auto values = arguments();
            values.insert(values.begin(), std::move(target));
            return {Kind::call, start.line, {}, {}, std::move(values)};
        }
        if (take("::")) return {Kind::function_ref, start.line, word().text};
        std::string name = word().text;
        bool qualified = false;
        while (take("\\")) {
            qualified = true;
            name += "/" + word().text;
        }
        if (take("::")) {
            qualified = false;
            name += "::" + word().text;
            if (!at("(")) return {Kind::function_ref, start.line, std::move(name)};
        }
        if (qualified) throw SourceError(start.line, "Expected :: after script path");
        if (take("(")) return {Kind::call, start.line, std::move(name), {}, arguments()};
        return {Kind::name, start.line, std::move(name)};
    }

    std::vector<Token> tokens_;
    size_t pos_ = 0;
    int depth_ = 0;
};

class Compiler {
public:
    Function compile(FunctionSyntax syntax) {
        statement(syntax.body);
        emit(Op::constant, syntax.body.line);
        emit(Op::ret, syntax.body.line);
        return {std::move(syntax.parameters), std::move(code_)};
    }

private:
    struct Loop {
        std::vector<size_t> breaks;
        std::vector<size_t> continues;
        bool selection = false;
    };

    size_t emit(Op op, int line, int count = 0, std::string name = {}, Value value = {}) {
        code_.push_back({op, line, count, std::move(name), std::move(value), {}});
        return code_.size() - 1;
    }
    void patch(size_t index, size_t destination) { code_[index].count = static_cast<int>(destination); }
    void patch_here(size_t index) { patch(index, code_.size()); }

    void statement(const Node &node) {
        const auto &children = node.children;
        const auto line = node.line;
        switch (node.kind) {
            case Kind::block:
                for (const auto &child : children) statement(child);
                break;
            case Kind::ret:
                if (children.empty()) emit(Op::constant, line);
                else expression(children[0]);
                emit(Op::ret, line);
                break;
            case Kind::expression:
                expression(children[0]);
                emit(Op::discard, line);
                break;
            case Kind::assignment: {
                const auto &target = children[0];
                const bool compound = node.name != "=";
                Op store = Op::store;
                switch (target.kind) {
                    case Kind::field:
                        expression(target.children[0]);
                        if (compound) emit(Op::field, line, 1, target.name);
                        store = Op::set_field;
                        break;
                    case Kind::index:
                        expression(target.children[0]);
                        expression(target.children[1]);
                        if (compound) emit(Op::index, line, 1);
                        store = Op::set_index;
                        break;
                    default:
                        if (compound) expression(target);
                        break;
                }
                expression(children[1]);
                if (compound) emit(Op::binary, line, 0, node.name.substr(0, node.name.size() - 1));
                emit(store, line, 0, target.name);
                break;
            }
            case Kind::conditional: {
                expression(children[0]);
                auto otherwise = emit(Op::branch, line);
                statement(children[1]);
                if (children.size() == 2) {
                    patch_here(otherwise);
                    break;
                }
                auto done = emit(Op::jump, line);
                patch_here(otherwise);
                statement(children[2]);
                patch_here(done);
                break;
            }
            case Kind::loop:
            case Kind::for_loop: {
                const bool for_loop = node.kind == Kind::for_loop;
                if (for_loop) statement(children[0]);
                const auto start = code_.size();
                expression(children[for_loop ? 1 : 0]);
                const auto done = emit(Op::branch, line);
                loops_.emplace_back();
                statement(children.back());
                for (auto address : loops_.back().continues) patch_here(address);
                if (for_loop) statement(children[2]);
                patch(emit(Op::jump, line), start);
                patch_here(done);
                for (auto address : loops_.back().breaks) patch_here(address);
                loops_.pop_back();
                break;
            }
            case Kind::selection:
                compile_selection(node);
                break;
            case Kind::foreach_loop:
                compile_foreach(node);
                break;
            case Kind::break_loop:
            case Kind::continue_loop: {
                const bool is_break = node.kind == Kind::break_loop;
                auto context = std::find_if(loops_.rbegin(), loops_.rend(),
                    [&](const Loop &loop) { return is_break || !loop.selection; });
                if (context == loops_.rend()) throw SourceError(line, "Loop or switch control outside a matching statement");
                auto &jumps = is_break ? context->breaks : context->continues;
                jumps.push_back(emit(Op::jump, line));
                break;
            }
            case Kind::wait:
                expression(children[0]);
                emit(Op::wait, line);
                break;
            case Kind::spawn:
                call(node, Op::spawn);
                break;
            case Kind::waittill:
            case Kind::notify:
            case Kind::endon:
                if (children.size() < 2 || (node.kind == Kind::endon && children.size() != 2)) {
                    throw SourceError(line, "Invalid argument count for " + node.name);
                }
                expression(children[0]);
                expression(children[1]);
                if (node.kind == Kind::waittill) {
                    std::vector<std::string> outputs;
                    for (size_t index = 2; index < children.size(); ++index) {
                        const auto &output = children[index];
                        if (output.kind != Kind::name || output.name == "self" || output.name == "level" || output.name == "game") {
                            throw SourceError(output.line, "Expected waittill output variable");
                        }
                        outputs.push_back(output.name);
                    }
                    code_[emit(Op::waittill, line)].names = std::move(outputs);
                } else {
                    for (size_t index = 2; index < children.size(); ++index) expression(children[index]);
                    emit(node.kind == Kind::notify ? Op::notify : Op::endon, line, static_cast<int>(children.size() - 2));
                }
                break;
            default:
                throw SourceError(line, "Unsupported statement");
        }
    }

    void compile_foreach(const Node &node) {
        const auto line = node.line;
        const auto suffix = std::to_string(foreach_index_++);
        const auto array = "@array" + suffix;
        const auto keys = "@keys" + suffix;
        const auto offset = "@offset" + suffix;
        const auto &binding = std::get<std::string>(node.value);
        expression(node.children[0]);
        emit(Op::duplicate, line);
        emit(Op::store, line, 0, array);
        emit(Op::array_keys, line);
        emit(Op::store, line, 0, keys);
        emit(Op::constant, line, 0, {}, int32_t{0});
        emit(Op::store, line, 0, offset);

        const auto start = code_.size();
        emit(Op::load, line, 0, offset);
        emit(Op::load, line, 0, keys);
        emit(Op::field, line, 0, "size");
        emit(Op::binary, line, 0, "<");
        const auto done = emit(Op::branch, line);
        emit(Op::load, line, 0, array);
        emit(Op::load, line, 0, keys);
        emit(Op::load, line, 0, offset);
        emit(Op::index, line);
        if (!binding.empty()) {
            emit(Op::duplicate, line);
            emit(Op::store, line, 0, binding);
        }
        emit(Op::index, line);
        emit(Op::store, line, 0, node.name);

        loops_.emplace_back();
        statement(node.children[1]);
        for (auto address : loops_.back().continues) patch_here(address);
        emit(Op::load, line, 0, offset);
        emit(Op::constant, line, 0, {}, int32_t{1});
        emit(Op::binary, line, 0, "+");
        emit(Op::store, line, 0, offset);
        patch(emit(Op::jump, line), start);
        patch_here(done);
        for (auto address : loops_.back().breaks) patch_here(address);
        loops_.pop_back();
        for (const auto &local : {array, keys, offset}) {
            emit(Op::constant, line);
            emit(Op::store, line, 0, local);
        }
    }

    void compile_selection(const Node &node) {
        const auto &children = node.children;
        expression(children[0]);
        std::map<size_t, size_t> cases;
        for (size_t index = 1; index < children.size(); ++index) {
            const auto &entry = children[index];
            if (entry.kind == Kind::selection_default) continue;
            emit(Op::duplicate, entry.line);
            expression(entry.children[0]);
            emit(Op::binary, entry.line, 0, "==");
            const auto next = emit(Op::branch, entry.line);
            emit(Op::discard, entry.line);
            cases.emplace(index, emit(Op::jump, entry.line));
            patch_here(next);
        }
        emit(Op::discard, node.line);
        const auto fallback = emit(Op::jump, node.line);
        bool has_default = false;
        loops_.push_back({{}, {}, true});
        for (size_t index = 1; index < children.size(); ++index) {
            const auto &entry = children[index];
            const bool is_case = entry.kind == Kind::selection_case;
            patch_here(is_case ? cases.at(index) : fallback);
            if (!is_case) has_default = true;
            for (size_t body = is_case ? 1 : 0; body < entry.children.size(); ++body) statement(entry.children[body]);
        }
        if (!has_default) patch_here(fallback);
        for (const auto address : loops_.back().breaks) patch_here(address);
        loops_.pop_back();
    }

    void call(const Node &node, Op op) {
        for (const auto &child : node.children) expression(child);
        emit(op, node.line, static_cast<int>(node.children.size()), node.name, node.value);
    }

    void expression(const Node &node) {
        const auto &children = node.children;
        const auto line = node.line;
        switch (node.kind) {
            case Kind::literal: emit(Op::constant, line, 0, {}, node.value); break;
            case Kind::name: emit(Op::load, line, 0, node.name); break;
            case Kind::field:
                expression(children[0]);
                emit(Op::field, line, 0, node.name);
                break;
            case Kind::index:
                expression(children[0]);
                expression(children[1]);
                emit(Op::index, line);
                break;
            case Kind::array: emit(Op::make_array, line); break;
            case Kind::unary:
                expression(children[0]);
                emit(Op::unary, line, 0, node.name);
                break;
            case Kind::binary:
                expression(children[0]);
                if (node.name == "&&" || node.name == "||") {
                    const bool is_or = node.name == "||";
                    if (is_or) emit(Op::unary, line, 0, "!");
                    auto shortcut = emit(Op::branch, line);
                    expression(children[1]);
                    emit(Op::unary, line, 0, "bool");
                    auto done = emit(Op::jump, line);
                    patch_here(shortcut);
                    emit(Op::constant, line, 0, {}, int32_t{is_or});
                    patch_here(done);
                } else {
                    expression(children[1]);
                    emit(Op::binary, line, 0, node.name);
                }
                break;
            case Kind::vector:
                for (const auto &child : children) expression(child);
                emit(Op::vector, line);
                break;
            case Kind::select_expression: {
                expression(children[0]);
                const auto alternative = emit(Op::branch, line);
                expression(children[1]);
                const auto done = emit(Op::jump, line);
                patch_here(alternative);
                expression(children[2]);
                patch_here(done);
                break;
            }
            case Kind::function_ref: emit(Op::function_ref, line, 0, node.name); break;
            case Kind::call: call(node, Op::call); break;
            default: throw SourceError(line, "Unsupported expression");
        }
    }

    std::vector<Instruction> code_;
    std::vector<Loop> loops_;
    size_t foreach_index_ = 0;
};

} // namespace

Module compile_source(const std::string &source) {
    if (source.compare(0, 8, "\x80\x47\x53\x43\x0d\x0a\x00\x06", 8) == 0) {
        throw SourceError(1, "Compiled GSC object detected; source input is required");
    }
    if (source.find('\0') != std::string::npos) throw SourceError(1, "Binary input is unsupported");
    if (source.size() > 1024 * 1024) throw SourceError(1, "Source file exceeds 1 MiB");
    auto syntax = Parser(source).parse();
    Module module;
    module.imports = std::move(syntax.imports);
    for (auto &entry : syntax.functions) {
        module.functions.emplace(entry.first, Compiler().compile(std::move(entry.second)));
    }
    return module;
}

} // namespace t6
