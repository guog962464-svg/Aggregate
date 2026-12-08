cmake_minimum_required(VERSION 3.22.1)
project(aggregate_node_probe)

add_library(node SHARED IMPORTED)
if(DEFINED A4_NODE26_INPUT_ROOT AND NOT "${A4_NODE26_INPUT_ROOT}" STREQUAL "")
    set(node26_source_root "${A4_NODE26_INPUT_ROOT}/source/node-v26.14.0")
    set(node_library_dir "${A4_NODE26_INPUT_ROOT}/jniLibs")
    if(NOT EXISTS "${node26_source_root}/src/node.h")
        message(FATAL_ERROR "The Node 26.14.0 headers are missing from the prepared input root")
    endif()
    set(node_include_dirs
        "${node26_source_root}/src"
        "${node26_source_root}/deps/v8/include"
        "${node26_source_root}/deps/uv/include")
elseif(ANDROID_ABI STREQUAL "arm64-v8a")
    set(node_library_dir "${CMAKE_CURRENT_LIST_DIR}/../jniLibs")
    set(node_include_dirs "${CMAKE_CURRENT_LIST_DIR}/../../../vendor/include/node")
else()
    set(node_library_dir "${CMAKE_CURRENT_LIST_DIR}/../../allAbis/jniLibs")
    set(node_include_dirs "${CMAKE_CURRENT_LIST_DIR}/../../../vendor/include/node")
endif()
set_target_properties(node PROPERTIES IMPORTED_LOCATION
    "${node_library_dir}/${ANDROID_ABI}/libnode.so")

add_library(aggregate_node_probe SHARED node_probe.cpp)
target_compile_features(aggregate_node_probe PRIVATE cxx_std_20)
target_include_directories(aggregate_node_probe PRIVATE ${node_include_dirs})
target_link_libraries(aggregate_node_probe node log)
target_link_options(aggregate_node_probe PRIVATE "-Wl,-z,max-page-size=16384")
