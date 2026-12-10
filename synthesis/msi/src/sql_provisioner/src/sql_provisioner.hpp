/**
 * ## Overview
 * Custom action DLL declarations for in-process SQL database provisioning.
 * Provides entry points invoked during Windows Installer execution to provision
 * and deprovision relational database instances without spawning external shell processes.
 *
 * ## Usage
 * Included in WiX SQL provisioner C++ compilation units.
 */
#ifndef LIBSCRIPT_SQL_PROVISIONER_HPP
#define LIBSCRIPT_SQL_PROVISIONER_HPP

#if defined(_WIN32) || defined(__CYGWIN__)
  #include <windef.h>
  #include <winbase.h>
  #include <winerror.h>
  #include <msi.h>
  #include <msiquery.h>
  #include <cstdint>
  #define LIBSCRIPT_EXPORT __declspec(dllexport)
#else
  #include <cstdint>
  typedef uintptr_t MSIHANDLE;
  typedef uint32_t UINT;
  #define LIBSCRIPT_EXPORT __attribute__((visibility("default")))
  #define __stdcall
  #define ERROR_SUCCESS 0
  #define ERROR_INSTALL_FAILURE 1603
#endif

#ifdef __cplusplus
extern "C" {
#endif

/**
 * @brief Provisions database and credentials during MSI installation.
 *
 * Reads database parameters from MSI properties (e.g. host, port, database name,
 * username, password, and collation) and executes SQL setup in-process.
 *
 * @param hInstall Handle to the active Windows Installer session.
 * @return UINT ERROR_SUCCESS on successful provisioning, ERROR_INSTALL_FAILURE on error.
 */
LIBSCRIPT_EXPORT UINT __stdcall ProvisionDatabase(MSIHANDLE hInstall);

/**
 * @brief Deprovisions database and users during MSI uninstallation or rollback.
 *
 * Inspects uninstallation properties and conditionally removes tenant schema
 * and credentials if purge options are requested.
 *
 * @param hInstall Handle to the active Windows Installer session.
 * @return UINT ERROR_SUCCESS on successful deprovisioning, ERROR_INSTALL_FAILURE on error.
 */
LIBSCRIPT_EXPORT UINT __stdcall DeprovisionDatabase(MSIHANDLE hInstall);

/**
 * @brief Builds in-process SQL statements for tenant database and role creation.
 *
 * @param dbType Database engine (`"mysql"`, `"mariadb"`, `"postgres"`, or `"postgresql"`).
 * @param dbName Target database name.
 * @param dbUser Target database user name.
 * @param dbPass Target database user password.
 * @param charset Character set used for MySQL/MariaDB schemas.
 * @param collation Collation used for MySQL/MariaDB schemas.
 * @param outBuf Destination character buffer receiving the SQL script.
 * @param outBufSize Capacity of outBuf in bytes.
 * @return UINT ERROR_SUCCESS on success, ERROR_INSTALL_FAILURE if parameters or buffer are invalid.
 */
LIBSCRIPT_EXPORT UINT __stdcall BuildProvisionSql(
    const char* dbType,
    const char* dbName,
    const char* dbUser,
    const char* dbPass,
    const char* charset,
    const char* collation,
    char* outBuf,
    uint32_t outBufSize);

/**
 * @brief Builds in-process SQL statements for tenant database and role removal.
 *
 * Writes an empty string when purge is not `"1"` so peer/retained data is preserved.
 *
 * @param dbType Database engine (`"mysql"`, `"mariadb"`, `"postgres"`, or `"postgresql"`).
 * @param dbName Target database name.
 * @param dbUser Target database user name.
 * @param purge Purge flag (`"1"` emits DROP statements; any other value preserves data).
 * @param outBuf Destination character buffer receiving the SQL script.
 * @param outBufSize Capacity of outBuf in bytes.
 * @return UINT ERROR_SUCCESS on success, ERROR_INSTALL_FAILURE if parameters or buffer are invalid.
 */
LIBSCRIPT_EXPORT UINT __stdcall BuildDeprovisionSql(
    const char* dbType,
    const char* dbName,
    const char* dbUser,
    const char* purge,
    char* outBuf,
    uint32_t outBufSize);

#ifdef __cplusplus
}
#endif

#endif // LIBSCRIPT_SQL_PROVISIONER_HPP
