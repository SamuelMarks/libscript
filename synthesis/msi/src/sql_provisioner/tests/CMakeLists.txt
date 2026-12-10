# ## Overview
# Unit test target configuration for sql_provisioner custom action library.
#
# ## Usage
# ctest --test-dir build --output-on-failure

add_executable(test_sql_provisioner
    test_sql_provisioner.cpp
)

target_link_libraries(test_sql_provisioner PRIVATE
    sql_provisioner
)

if(MSVC)
    target_compile_options(test_sql_provisioner PRIVATE
        /W4
        /WX
        /permissive-
        /external:anglebrackets
        /external:W0
    )
    target_link_options(test_sql_provisioner PRIVATE
        /WX
    )
else()
    target_compile_options(test_sql_provisioner PRIVATE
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

add_test(NAME test_sql_provisioner COMMAND test_sql_provisioner)
