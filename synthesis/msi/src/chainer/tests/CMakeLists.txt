# ## Overview
# Unit test target configuration for libscript_msi_chainer custom action library.
#
# ## Usage
# ctest --test-dir build --output-on-failure

add_executable(test_chainer
    test_chainer.cpp
)

target_link_libraries(test_chainer PRIVATE
    libscript_msi_chainer
)

if(MSVC)
    target_compile_options(test_chainer PRIVATE
        /W4
        /WX
        /permissive-
        /external:anglebrackets
        /external:W0
    )
    target_link_options(test_chainer PRIVATE
        /WX
    )
else()
    target_compile_options(test_chainer PRIVATE
        -Wall
        -Wextra
        -Wpedantic
        -Werror
        -Wshadow
        -Wnon-virtual-dtor
        -Wold-style-cast
        -Wcast-align
        -Wunused
        -Woverloaded-virtual
        -Wconversion
        -Wsign-conversion
        -Wnull-dereference
        -Wdouble-promotion
        -Wformat=2
    )
endif()

add_test(NAME test_chainer COMMAND test_chainer)
