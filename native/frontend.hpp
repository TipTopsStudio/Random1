#pragma once

#include "gsc.hpp"

#include <stdexcept>

namespace t6 {

struct SourceError : std::runtime_error {
    int line;
    SourceError(int line, const std::string &message) : std::runtime_error(message), line(line) {}
};

Module compile_source(const std::string &source);

} // namespace t6
