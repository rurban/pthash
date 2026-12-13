#pragma once

#include <cstddef>
#include <new>
#include <type_traits>
#include <vector>

#define PTHASH_STATIC

// Static vectors: a vector as view of a static array, as dumped with VECTOR(T)(size, array).
// The allocator hands out this array, and does not construct, destroy nor free its elements.
// So a copy of such a vector is a view of the very same array, and nothing is allocated.
template <typename T>
class noAlloc {
public:
    typedef T value_type;
    typedef std::true_type propagate_on_container_copy_assignment;
    typedef std::true_type propagate_on_container_move_assignment;
    typedef std::true_type propagate_on_container_swap;

    noAlloc() noexcept : m_array(nullptr) {}
    noAlloc(const T* array) noexcept : m_array(const_cast<T*>(array)) {}

    template<typename U>
    noAlloc(const noAlloc<U>& other) noexcept : m_array(reinterpret_cast<T*>(other.m_array)) {}

    T* allocate(std::size_t) {
        // read-only: without an array there is nothing to build nor to load into
        if (!m_array) throw std::bad_alloc();
        return m_array;
    }

    void deallocate(T*, std::size_t) noexcept {}

    template<typename U, typename... Args>
    void construct(U*, Args&&...) noexcept {}
    template<typename U>
    void destroy(U*) noexcept {}

    friend bool operator==(const noAlloc& a, const noAlloc& b) { return a.m_array == b.m_array; }
    friend bool operator!=(const noAlloc& a, const noAlloc& b) { return a.m_array != b.m_array; }

private:
    template<typename U> friend class noAlloc;
    T* m_array;
};
#define ALLOCATOR noAlloc
// variadic, as the type may be a template with several arguments
#define VECTOR(...) std::vector<__VA_ARGS__,noAlloc<__VA_ARGS__>>

#include "utils/encoders.hpp"
#include "single_phf.hpp"
#include "partitioned_phf.hpp"
