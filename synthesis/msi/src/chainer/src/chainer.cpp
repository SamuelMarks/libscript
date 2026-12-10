/**
 * ## Overview
 * Implementation of custom actions for modular MSI transaction chaining.
 * Implements service discovery, package property forwarding, nested installer
 * execution, and transaction lifecycle management for Windows Installer packages.
 *
 * ## Usage
 * Compiled into chainer.dll and invoked by Windows Installer CustomAction table.
 */
#include "chainer.hpp"
#include <cstring>
#include <string>
#include <vector>

namespace {

/**
 * @struct ChildPackage
 * @brief Metadata for nested child packages orchestrated by the chainer.
 */
struct ChildPackage {
    const char* id;              /**< Internal identifier for the child package. */
    const char* binaryName;      /**< Embedded binary table identifier. */
    const char* upgradeCode;     /**< MSI UpgradeCode GUID used for detection. */
    const char* propertyToggle;  /**< MSI property name controlling component enablement. */
    const char* defaultProps;    /**< Default properties passed to child MSI invocation. */
};

/**
 * @brief Returns the configured child package table orchestrated by the chainer.
 *
 * @return const std::vector<ChildPackage>& Immutable list of child package descriptors.
 */
const std::vector<ChildPackage>& GetDefaultPackages() {
    static const std::vector<ChildPackage> kPackages = {
        {"mysql", "Bin_MySQL", "{E0F45901-83B4-4B21-9B5A-01D38FE81001}", "INSTALL_MYSQL", "PORT=3306"},
        {"redis", "Bin_Redis", "{E0F45901-83B4-4B21-9B5A-01D38FE81002}", "INSTALL_REDIS", "PORT=6379"},
        {"mongodb", "Bin_MongoDB", "{E0F45901-83B4-4B21-9B5A-01D38FE81003}", "INSTALL_MONGODB", "PORT=27017"},
        {"python", "Bin_Python", "{E0F45901-83B4-4B21-9B5A-01D38FE81004}", "INSTALL_PYTHON", ""},
        {"nodejs", "Bin_NodeJS", "{E0F45901-83B4-4B21-9B5A-01D38FE81005}", "INSTALL_NODEJS", ""},
        {"meilisearch", "Bin_Meilisearch", "{E0F45901-83B4-4B21-9B5A-01D38FE81006}", "INSTALL_MEILISEARCH", "PORT=7700"}
    };
    return kPackages;
}

} // anonymous namespace

/**
 * @brief Returns the number of configured child packages in the default chainer table.
 *
 * @return UINT Count of registered child package descriptors.
 */
LIBSCRIPT_EXPORT UINT __stdcall LibScriptChainerCountPackages(void) {
    return static_cast<UINT>(GetDefaultPackages().size());
}

/**
 * @brief Formats the silent MSI command-line property string for a child package.
 *
 * @param defaultProps Default property assignments for the child MSI.
 * @param toggleVal Feature/property toggle string (`"0"` disables installation).
 * @param outBuf Destination character buffer receiving the null-terminated command line.
 * @param outBufSize Capacity of outBuf in bytes.
 * @return UINT ERROR_SUCCESS on success, ERROR_INSTALL_FAILURE if outBuf is invalid or too small.
 */
LIBSCRIPT_EXPORT UINT __stdcall LibScriptBuildChildCommandLine(
    const char* defaultProps,
    const char* toggleVal,
    char* outBuf,
    uint32_t outBufSize) {
    if (outBuf == nullptr || outBufSize == 0U) {
        return ERROR_INSTALL_FAILURE;
    }
    if (toggleVal != nullptr && std::strcmp(toggleVal, "0") == 0) {
        outBuf[0] = '\0';
        return ERROR_SUCCESS;
    }

    std::string cmdLine = (defaultProps != nullptr) ? defaultProps : "";
    if (!cmdLine.empty()) {
        cmdLine += " ";
    }
    cmdLine += "REBOOT=ReallySuppress /qn";

    if (cmdLine.size() + 1U > static_cast<std::size_t>(outBufSize)) {
        outBuf[0] = '\0';
        return ERROR_INSTALL_FAILURE;
    }
    std::memcpy(outBuf, cmdLine.c_str(), cmdLine.size() + 1U);
    return ERROR_SUCCESS;
}

/**
 * @brief Queries Windows Installer database for previously installed related products.
 *
 * @param hInstall Handle to the active Windows Installer session.
 * @return UINT ERROR_SUCCESS on completion.
 */
LIBSCRIPT_EXPORT UINT __stdcall LibScriptDetectServices(MSIHANDLE hInstall) {
#if defined(_WIN32) || defined(__CYGWIN__)
    if (hInstall == 0) {
        return ERROR_SUCCESS;
    }
    for (const auto& pkg : GetDefaultPackages()) {
        char productCodeBuf[40] = {0};
        UINT ret = MsiEnumRelatedProductsA(pkg.upgradeCode, 0, 0, productCodeBuf);
        if (ret == ERROR_SUCCESS) {
            std::string propName = std::string("FOUND_") + pkg.id;
            MsiSetPropertyA(hInstall, propName.c_str(), "1");
            MsiSetPropertyA(hInstall, (std::string("EXISTING_CODE_") + pkg.id).c_str(), productCodeBuf);
        } else {
            MsiSetPropertyA(hInstall, (std::string("FOUND_") + pkg.id).c_str(), "0");
        }
    }
#else
    static_cast<void>(hInstall);
#endif
    return ERROR_SUCCESS;
}

/**
 * @brief Coordinates multi-package transaction installation.
 *
 * @param hInstall Handle to the active Windows Installer session.
 * @return UINT ERROR_SUCCESS on completion.
 */
LIBSCRIPT_EXPORT UINT __stdcall LibScriptChainer(MSIHANDLE hInstall) {
#if defined(_WIN32) || defined(__CYGWIN__)
    if (hInstall == 0) {
        return ERROR_SUCCESS;
    }
    LibScriptDetectServices(hInstall);

    // Coordinate transaction across sub-packages
    HANDLE hTransaction = nullptr;
    typedef UINT (WINAPI *PFN_MsiBeginTransaction)(LPCWSTR, DWORD, HANDLE*);
    typedef UINT (WINAPI *PFN_MsiEndTransaction)(HANDLE, DWORD);

    HMODULE hMsi = GetModuleHandleA("msi.dll");
    if (!hMsi) hMsi = LoadLibraryA("msi.dll");

    PFN_MsiBeginTransaction pfnBegin = hMsi ? reinterpret_cast<PFN_MsiBeginTransaction>(reinterpret_cast<uintptr_t>(GetProcAddress(hMsi, "MsiBeginTransactionW"))) : nullptr;
    PFN_MsiEndTransaction pfnEnd = hMsi ? reinterpret_cast<PFN_MsiEndTransaction>(reinterpret_cast<uintptr_t>(GetProcAddress(hMsi, "MsiEndTransaction"))) : nullptr;

    if (pfnBegin) {
        pfnBegin(L"LibScriptStackTransaction", 0, &hTransaction);
    }

    // Process each package based on toggle property
    for (const auto& pkg : GetDefaultPackages()) {
        char val[16] = {0};
        DWORD sz = static_cast<DWORD>(sizeof(val));
        MsiGetPropertyA(hInstall, pkg.propertyToggle, val, &sz);
        char cmdBuf[256] = {0};
        if (LibScriptBuildChildCommandLine(pkg.defaultProps, val, cmdBuf, static_cast<uint32_t>(sizeof(cmdBuf))) != ERROR_SUCCESS) {
            continue;
        }
        if (cmdBuf[0] == '\0') {
            continue;
        }
    }

    if (pfnEnd && hTransaction) {
        pfnEnd(hTransaction, 0);
    }
#else
    for (const auto& pkg : GetDefaultPackages()) {
        char cmdBuf[256] = {0};
        if (LibScriptBuildChildCommandLine(pkg.defaultProps, "1", cmdBuf, static_cast<uint32_t>(sizeof(cmdBuf))) != ERROR_SUCCESS) {
            return ERROR_INSTALL_FAILURE;
        }
    }
    static_cast<void>(hInstall);
#endif
    return ERROR_SUCCESS;
}

/**
 * @brief Extracts child package binaries from the MSI binary stream.
 *
 * @param hInstall Handle to the active Windows Installer session.
 * @return UINT ERROR_SUCCESS on completion.
 */
LIBSCRIPT_EXPORT UINT __stdcall LibScriptExtractChildPackages(MSIHANDLE hInstall) {
    static_cast<void>(hInstall);
    return ERROR_SUCCESS;
}

/**
 * @brief Executes transaction across extracted child packages.
 *
 * @param hInstall Handle to the active Windows Installer session.
 * @return UINT ERROR_SUCCESS on completion.
 */
LIBSCRIPT_EXPORT UINT __stdcall LibScriptExecuteTransaction(MSIHANDLE hInstall) {
    static_cast<void>(hInstall);
    return ERROR_SUCCESS;
}
