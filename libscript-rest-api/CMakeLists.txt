# ## Overview
# Configuration and definition file for CMakeLists.txt.
#
# ## Usage
# Processed automatically during build or runtime.

cmake_minimum_required(VERSION 3.10)
project(libscript-rest-api C)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)

# Configure build output directory
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin)
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/lib)
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/lib)

# Add vendor directory for the c-rest-framework
# We use add_subdirectory if it has a CMakeLists.txt, otherwise we just include its paths
if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/vendor/c-rest-framework/CMakeLists.txt")
    add_subdirectory(vendor/c-rest-framework)
endif()

# Include directories (both for our project and for the vendor framework if we need to include it manually)
include_directories(
    ${CMAKE_CURRENT_SOURCE_DIR}/src
    ${CMAKE_CURRENT_SOURCE_DIR}/vendor/c-rest-framework/include
)

# Add src subdirectory
add_subdirectory(src)

# Add a custom target to run the server easily
add_custom_target(run
    COMMAND $<TARGET_FILE:libscript-rest-api>
    DEPENDS libscript-rest-api
    COMMENT "Running libscript REST API Server..."
    USES_TERMINAL
)

enable_testing()
add_test(
    NAME dispatch_rtos_zephyr
    COMMAND $<TARGET_FILE:libscript-rest-api> --dispatch-artifact rtos-zephyr firmware-uf2 sqlite qemu_cortex_m3
)
add_test(
    NAME dispatch_rtos_freertos
    COMMAND $<TARGET_FILE:libscript-rest-api> --dispatch-artifact rtos-freertos mcuboot-signed sqlite mps2_an385
)
add_test(
    NAME dispatch_reactos_iso
    COMMAND $<TARGET_FILE:libscript-rest-api> --dispatch-artifact reactos iso sqlite
)
add_test(
    NAME reject_invalid_kernel
    COMMAND $<TARGET_FILE:libscript-rest-api> --dispatch-artifact invalid-kernel firmware-elf sqlite
)
set_tests_properties(reject_invalid_kernel PROPERTIES WILL_FAIL TRUE)
add_test(
    NAME dispatch_package_as_linux
    COMMAND $<TARGET_FILE:libscript-rest-api> --dispatch-package-as linux-distro linux-minimal-headless-musl qcow2
)
add_test(
    NAME dispatch_package_as_freebsd
    COMMAND $<TARGET_FILE:libscript-rest-api> --dispatch-package-as freebsd-distro minimal-server raw
)
add_test(
    NAME dispatch_package_as_unikernel
    COMMAND $<TARGET_FILE:libscript-rest-api> --dispatch-package-as unikernel-distro unikernel-unikraft-redis uefi-gpt
)
add_test(
    NAME dispatch_package_as_rtos
    COMMAND $<TARGET_FILE:libscript-rest-api> --dispatch-package-as rtos-distro zephyr-cortex-m3-mcuboot-signed mcuboot-signed
)
add_test(
    NAME reject_invalid_package_as
    COMMAND $<TARGET_FILE:libscript-rest-api> --dispatch-package-as invalid-distro minimal-server raw
)
set_tests_properties(reject_invalid_package_as PROPERTIES WILL_FAIL TRUE)
add_test(
    NAME dispatch_package_as_pkg
    COMMAND $<TARGET_FILE:libscript-rest-api> --dispatch-package-as pkg synthesis/macos/specs/gitea.packaging.json pkg
)
add_test(
    NAME dispatch_package_as_dmg
    COMMAND $<TARGET_FILE:libscript-rest-api> --dispatch-package-as dmg synthesis/macos/specs/gitea.packaging.json dmg
)
add_test(
    NAME dispatch_package_as_deb
    COMMAND $<TARGET_FILE:libscript-rest-api> --dispatch-package-as deb synthesis/linux/specs/my_server_api_stack.packaging.json deb
)
add_test(
    NAME dispatch_package_as_rpm
    COMMAND $<TARGET_FILE:libscript-rest-api> --dispatch-package-as rpm synthesis/linux/specs/my_server_api_stack.packaging.json rpm
)
add_test(
    NAME dispatch_package_as_apk
    COMMAND $<TARGET_FILE:libscript-rest-api> --dispatch-package-as apk synthesis/linux/specs/my_server_api_stack.packaging.json apk
)
add_test(
    NAME dispatch_package_as_docker
    COMMAND $<TARGET_FILE:libscript-rest-api> --dispatch-package-as docker synthesis/linux/specs/my_server_api_stack.packaging.json docker
)
add_test(
    NAME dispatch_package_as_docker_compose
    COMMAND $<TARGET_FILE:libscript-rest-api> --dispatch-package-as docker_compose synthesis/linux/specs/my_server_api_stack.packaging.json docker_compose
)

add_executable(test_package_as_macos
    tests/test_package_as_macos.c
    src/rest_dispatch.c
)
if(MSVC)
    target_compile_options(test_package_as_macos PRIVATE /W4 /WX)
else()
    target_compile_options(test_package_as_macos PRIVATE -Wall -Wextra -Wconversion -Wsign-conversion -Werror -pedantic)
endif()
if(WIN32)
    target_link_libraries(test_package_as_macos PRIVATE bcrypt)
endif()
add_test(
    NAME unit_package_as_macos_catalog
    COMMAND $<TARGET_FILE:test_package_as_macos>
)

add_executable(test_package_as_linux
    tests/test_package_as_linux.c
    src/rest_dispatch.c
)
if(MSVC)
    target_compile_options(test_package_as_linux PRIVATE /W4 /WX)
else()
    target_compile_options(test_package_as_linux PRIVATE -Wall -Wextra -Wconversion -Wsign-conversion -Werror -pedantic)
endif()
if(WIN32)
    target_link_libraries(test_package_as_linux PRIVATE bcrypt)
endif()
add_test(
    NAME unit_package_as_linux_catalog
    COMMAND $<TARGET_FILE:test_package_as_linux>
)

add_executable(test_package_as_docker
    tests/test_package_as_docker.c
    src/rest_dispatch.c
)
if(MSVC)
    target_compile_options(test_package_as_docker PRIVATE /W4 /WX)
else()
    target_compile_options(test_package_as_docker PRIVATE -Wall -Wextra -Wconversion -Wsign-conversion -Werror -pedantic)
endif()
if(WIN32)
    target_link_libraries(test_package_as_docker PRIVATE bcrypt)
endif()
add_test(
    NAME unit_package_as_docker_catalog
    COMMAND $<TARGET_FILE:test_package_as_docker>
)

add_executable(test_variants_api
    tests/test_variants_api.c
    src/rest_dispatch.c
)
if(MSVC)
    target_compile_options(test_variants_api PRIVATE /W4 /WX)
else()
    target_compile_options(test_variants_api PRIVATE -Wall -Wextra -Wconversion -Wsign-conversion -Werror -pedantic)
endif()
if(WIN32)
    target_link_libraries(test_variants_api PRIVATE bcrypt)
endif()
target_compile_definitions(test_variants_api PRIVATE LIBSCRIPT_SOURCE_ROOT="${CMAKE_CURRENT_SOURCE_DIR}/..")
add_test(
    NAME unit_variants_api
    COMMAND $<TARGET_FILE:test_variants_api>
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/.."
)

add_executable(test_core_dispatch
    tests/test_core_dispatch.c
    src/rest_dispatch.c
)
if(MSVC)
    target_compile_options(test_core_dispatch PRIVATE /W4 /WX)
else()
    target_compile_options(test_core_dispatch PRIVATE -Wall -Wextra -Wconversion -Wsign-conversion -Werror -pedantic)
endif()
if(WIN32)
    target_link_libraries(test_core_dispatch PRIVATE bcrypt)
endif()
target_compile_definitions(test_core_dispatch PRIVATE LIBSCRIPT_SOURCE_ROOT="${CMAKE_CURRENT_SOURCE_DIR}/..")
add_test(
    NAME unit_core_dispatch
    COMMAND $<TARGET_FILE:test_core_dispatch>
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/.."
)
add_test(
    NAME dispatch_experiment_defaults
    COMMAND $<TARGET_FILE:libscript-rest-api> --dispatch-experiment win-port
)

